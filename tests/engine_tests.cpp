// Runs the real engine through its pipes, as another application does.
// elite-pen-engine-tests.exe <engine> <fixtures> [--write]
#include <windows.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <optional>
#include <string>
#include <thread>
#include <vector>

namespace {
namespace fs = std::filesystem;
int checks = 0, failures = 0;
void check(bool condition, const std::string &message) {
    ++checks;
    if (condition) return;
    ++failures;
    std::cout << "FAIL: " << message << '\n';
}
bool has(const std::string &text, std::string_view part) { return text.find(part) != std::string::npos; }

class Engine {
  public:
    Engine(const fs::path &program, const std::wstring &arguments) {
        SECURITY_ATTRIBUTES inherit{sizeof(inherit), nullptr, TRUE};
        HANDLE input{}, output{};
        CreatePipe(&input, &write_, &inherit, 1 << 20);
        CreatePipe(&read_, &output, &inherit, 1 << 20);
        SetHandleInformation(write_, HANDLE_FLAG_INHERIT, 0);
        SetHandleInformation(read_, HANDLE_FLAG_INHERIT, 0);
        STARTUPINFOW startup{};
        startup.cb = sizeof(startup);
        startup.dwFlags = STARTF_USESTDHANDLES;
        startup.hStdInput = input;
        startup.hStdOutput = output;
        std::wstring command = L'"' + program.wstring() + L"\" " + arguments;
        PROCESS_INFORMATION process{};
        started = CreateProcessW(nullptr, command.data(), nullptr, nullptr, TRUE, CREATE_NO_WINDOW, nullptr, nullptr,
                                 &startup, &process) != FALSE;
        process_ = process.hProcess;
        id = process.dwProcessId;
        if (process.hThread) CloseHandle(process.hThread);
        CloseHandle(input);
        CloseHandle(output);
    }
    ~Engine() {
        close();
        if (exit_code(0) == STILL_ACTIVE) TerminateProcess(process_, 99);
        CloseHandle(read_);
        CloseHandle(process_);
    }
    Engine(const Engine &) = delete;
    Engine &operator=(const Engine &) = delete;

    void send(const std::string &text) {
        DWORD count{};
        for (std::size_t at = 0; at < text.size(); at += count)
            if (!WriteFile(write_, text.data() + at, static_cast<DWORD>(text.size() - at), &count, nullptr)) return;
    }
    // One line, or nothing when it does not arrive in time.
    std::optional<std::string> line(int seconds = 10) {
        const auto limit = std::chrono::steady_clock::now() + std::chrono::seconds(seconds);
        for (;;) {
            if (const auto end = buffer_.find('\n'); end != std::string::npos) {
                auto result = buffer_.substr(0, end);
                buffer_.erase(0, end + 1);
                return result;
            }
            DWORD ready{};
            if (!PeekNamedPipe(read_, nullptr, 0, nullptr, &ready, nullptr)) return std::nullopt;
            if (ready) {
                std::string piece(ready, '\0');
                DWORD count{};
                if (!ReadFile(read_, piece.data(), ready, &count, nullptr)) return std::nullopt;
                buffer_.append(piece, 0, count);
            } else if (std::chrono::steady_clock::now() > limit)
                return std::nullopt;
            else
                Sleep(limit - std::chrono::steady_clock::now() > std::chrono::seconds(seconds) - std::chrono::milliseconds(50) ? 0 : 1);
        }
    }
    std::string ask(const std::string &request, int seconds = 10) {
        send(request + '\n');
        return line(seconds).value_or("(sin respuesta)");
    }
    void close() {
        if (write_) CloseHandle(write_);
        write_ = nullptr;
    }
    DWORD exit_code(DWORD wait) {
        WaitForSingleObject(process_, wait);
        DWORD code{};
        GetExitCodeProcess(process_, &code);
        return code;
    }
    bool started{};
    DWORD id{};

  private:
    HANDLE write_{}, read_{}, process_{};
    std::string buffer_;
};

// Equal text, with numbers a hundredth apart at most: the mathematics of Windows may
// round the last digit differently in another edition.
bool same(const std::string &a, const std::string &b) {
    const auto starts = [](char c) { return (c >= '0' && c <= '9') || c == '-'; };
    std::size_t i = 0, j = 0;
    while (i < a.size() && j < b.size()) {
        if (starts(a[i]) && starts(b[j])) {
            char *end_a{}, *end_b{};
            const double x = std::strtod(a.c_str() + i, &end_a), y = std::strtod(b.c_str() + j, &end_b);
            const auto next_i = static_cast<std::size_t>(end_a - a.c_str());
            const auto next_j = static_cast<std::size_t>(end_b - b.c_str());
            if (next_i > i && next_j > j) {
                if (std::abs(x - y) > .0101) return false;
                i = next_i;
                j = next_j;
                continue;
            }
        }
        if (a[i++] != b[j++]) return false;
    }
    return i == a.size() && j == b.size();
}

std::string read(const fs::path &path) {
    std::ifstream input(path, std::ios::binary);
    return {std::istreambuf_iterator<char>(input), {}};
}
void write(const fs::path &path, const std::string &content) {
    std::ofstream(path, std::ios::binary) << content;
}

// Requests and their answers, one after another: contract 1 as other programs know it.
void fixtures(const fs::path &program, const fs::path &path, bool rewrite) {
    std::istringstream lines(read(path));
    std::string request, expected, output;
    Engine engine(program, L"--contract 1");
    if (!engine.started || !engine.line()) return check(false, "the engine starts: " + program.string());
    int count = 0;
    while (std::getline(lines, request)) {
        if (!request.empty() && request.back() == '\r') request.pop_back();
        std::getline(lines, expected);
        if (!expected.empty() && expected.back() == '\r') expected.pop_back();
        const auto got = engine.ask(request);
        output += request + '\n' + got + '\n';
        ++count;
        if (!rewrite) check(same(got, expected), "fixture changed: " + request + "\n  expected " + expected + "\n  received " + got);
    }
    check(count >= 20, "the fixtures of contract 1 are present");
    if (rewrite) write(path, output);
}

// The text between the quotes of a field, when the answer has it.
std::string field(const std::string &answer, const std::string &name) {
    const auto start = answer.find('"' + name + "\":\"");
    if (start == std::string::npos) return {};
    const auto from = start + name.size() + 4;
    return answer.substr(from, answer.find('"', from) - from);
}

// Handwritten numbers and what they say. Only the Spanish recogniser is known to read them all.
void numbers(const fs::path &program, const fs::path &path) {
    Engine engine(program, L"--contract 1");
    engine.line();
    const std::string letters = "\"op\":\"recognize\",\"strokes\":[[10,10,10,60],[40,10,40,60],[10,35,40,35],[60,10,60,60],[90,10,90,60,120,60]]";
    const auto usual = engine.ask("{\"id\":1," + letters + '}', 60);
    if (!has(usual, "\"ok\":true")) return check(has(usual, "\"unavailable\""), "handwriting is not available: " + usual);
    check(has(usual, "{\"id\":1,\"ok\":true,\"text\":\"" + field(usual, "text") + "\",\"recognizer\":\""), "keeps the answer of contract 1.0: " + usual);
    check(has(usual, ",\"alternates\":[\"" + field(usual, "text") + '"'), "the first reading is the text: " + usual);
    const auto list = usual.substr(usual.find("\"alternates\":") + 13);
    check(std::count(list.begin(), list.end(), '"') <= 12, "gives six readings at most: " + usual);
    check(engine.ask("{\"id\":1,\"op\":\"recognize\",\"strokes\":[],\"expect\":\"number\"}").ends_with("\"text\":\"\",\"recognizer\":\"" + field(usual, "recognizer") + "\",\"alternates\":[]}"), "nothing written has no readings");
    for (const char *other : {"\"fecha\"", "7", "null", "[\"number\"]"})
        check(engine.ask("{\"id\":1,\"expect\":" + std::string(other) + ',' + letters + '}') == usual, std::string("reads as usual when it expects ") + other);

    const bool spanish = has(field(usual, "recognizer"), "español");
    std::istringstream lines(read(path));
    std::string request, expected;
    int count = 0;
    while (std::getline(lines, request) && std::getline(lines, expected)) {
        if (!expected.empty() && expected.back() == '\r') expected.pop_back();
        ++count;
        const auto got = engine.ask(request);
        auto text = field(got, "text");
        check(has(got, "\"alternates\":[\"" + text + '"'), "the first reading is the number: " + got);
        std::erase(text, ' ');
        std::erase(expected, ' ');
        check(!spanish || text == expected, "reads " + expected + ": " + got);
        // What one request expects never stays for the next one.
        check(engine.ask("{\"id\":1," + letters + '}') == usual, "reads letters as before after " + expected);
    }
    check(count == 10, "the handwritten numbers are present");
}

void conversation(const fs::path &program) {
    Engine engine(program, L"--contract 1");
    const auto hello = engine.line().value_or("");
    check(hello.starts_with("{\"engine\":\"elite-pen\",\"contract\":[1,1],\"app\":\""), "greets first with contract and version: " + hello);
    for (const char *tool : {"Pen", "Highlighter", "Line", "Arrow", "CurvedArrow", "CurvedArrowDown", "Rectangle", "Square", "Ellipse",
                             "Triangle", "Pentagon", "Hexagon", "Heptagon", "Octagon", "Cross", "Checkmark", "Warning", "Prohibition"}) {
        const std::string name = std::string("\"id\":\"") + tool + '"';
        check(has(hello, name), "announces " + name);
        const bool points = std::string_view(tool) == "Pen" || std::string_view(tool) == "Highlighter";
        const auto drawn = engine.ask(std::string("{\"id\":1,\"op\":\"draw\",\"items\":[{\"tool\":\"") + tool + "\",\"width\":4," +
                                      (points ? "\"points\":[0,0,1,9,9,1]" : "\"box\":[0,0,90,60]") + "}]}");
        check(has(drawn, "\"ok\":true") && has(drawn, "\"d\":\"M") && !has(drawn, "error"), std::string("draws ") + tool);
    }
    // Only the letters that Elite Docs accepts, never an exponent.
    const auto distant = engine.ask("{\"id\":1,\"op\":\"draw\",\"items\":[{\"tool\":\"Pen\",\"width\":4,\"points\":[-1000000,1000000,0.5,999999.5,0.001,0.7]}]}");
    const auto start = distant.find("\"d\":\"") + 5;
    check(distant.find_first_not_of("MLCZ0123456789 .-", start) == distant.find('"', start), "paths use plain numbers: " + distant.substr(0, 200));

    // A bad line never ends the conversation.
    for (const char *wrong : {"hola", "{", "[]", "{\"id\":1}x", "{\"id\":1,\"op\":\"draw\",\"items\":[1,]}", "{\"id\":[1],\"op\":\"draw\"}", "\"\\u12\""})
        check(has(engine.ask(wrong), "\"bad_request\""), std::string("rejects ") + wrong);
    check(has(engine.ask(std::string(100, '[')), "bad_request"), "rejects deep nesting");
    check(has(engine.ask(std::string("{\"id\":1,\"op\":\"\xFF\xFE\"}")), "unknown_op"), "survives bytes that are not text");
    engine.send("\r\n  \n");
    check(has(engine.ask("{\"id\":\"a-1\",\"op\":\"nada\"}\r"), "{\"id\":\"a-1\",\"ok\":false,\"error\":{\"code\":\"unknown_op\""), "keeps the id and skips empty lines");

    // Limits.
    std::string many = "{\"id\":2,\"op\":\"draw\",\"items\":[";
    for (int n = 0; n < 2001; ++n) many += std::string(n ? "," : "") + "{\"tool\":\"Line\",\"width\":1,\"box\":[0,0,1,1]}";
    check(has(engine.ask(many + "]}"), "\"too_large\""), "limits the items of a request");
    std::string points = "{\"id\":2,\"op\":\"draw\",\"items\":[{\"tool\":\"Pen\",\"width\":1,\"points\":[0,0,1";
    for (int n = 0; n < 200000; ++n) points += ",0,0,1";
    const auto crowded = engine.ask(points + "]},{\"tool\":\"Line\",\"width\":1,\"box\":[0,0,1,1]}]}");
    check(has(crowded, "[{\"error\":{\"code\":\"too_large\"") && has(crowded, "\"d\":\"M0 0L1 1\""), "limits the points of a request");
    engine.send(std::string((16 << 20) + 10, ' '));
    engine.send("{\"id\":3,\"op\":\"draw\",\"items\":[]}\n");
    check(has(engine.line(20).value_or(""), "\"too_large\""), "rejects a line that is too long");
    check(engine.ask("{\"id\":4,\"op\":\"draw\",\"items\":[]}") == "{\"id\":4,\"ok\":true,\"items\":[]}", "and carries on with the next one");

    // Pieces of a line, and several lines in one piece.
    engine.send("{\"id\":5,\"op\":\"dr");
    Sleep(30);
    engine.send("aw\",\"items\":[]}\n{\"id\":6,\"op\":\"draw\",\"items\":[]}\n{\"id\":7,");
    check(has(engine.line().value_or(""), "\"id\":5"), "joins the pieces of a line");
    check(has(engine.line().value_or(""), "\"id\":6"), "splits lines that arrive together");
    check(has(engine.ask("\"op\":\"draw\",\"items\":[]}"), "\"id\":7"), "keeps the beginning of the next one");

    // The same question always has the same answer, soon enough to draw while the pen moves.
    std::string stroke = "{\"id\":8,\"op\":\"draw\",\"items\":[{\"tool\":\"Pen\",\"width\":8,\"points\":[";
    for (int n = 0; n < 500; ++n)
        stroke += (n ? "," : "") + std::to_string(n * 1.7) + ',' + std::to_string(200 + 90 * std::sin(n / 9.0)) + ',' + std::to_string(.5 + .4 * std::sin(n / 40.0));
    stroke += "]}]}";
    const auto first = engine.ask(stroke);
    const auto before = std::chrono::steady_clock::now();
    bool equal = true;
    for (int n = 0; n < 50; ++n) equal = equal && engine.ask(stroke) == first;
    const auto each = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - before).count() / 50;
    check(equal, "drawing is deterministic");
    check(each < 100, "a stroke of 500 points is not delayed");
    std::cout << "Stroke of 500 points with pressure: " << each << " ms, " << first.size() / 1024 << " KB\n";

    // Handwriting goes on its own thread: ink that arrives later does not wait for it.
    engine.send("{\"id\":\"letras\",\"op\":\"recognize\",\"strokes\":[[10,10,10,60],[40,10,40,60],[10,35,40,35],[60,10,60,60],[90,10,90,60,120,60]]}\n");
    check(has(engine.ask("{\"id\":9,\"op\":\"draw\",\"items\":[]}", 5), "\"id\":9"), "ink overtakes the recognition");
    const auto text = engine.line(60).value_or("(sin respuesta)");
    // A computer without handwriting for its language is a valid answer, not a failure.
    check(has(text, "\"id\":\"letras\"") && ((has(text, "\"ok\":true,\"text\":\"") && has(text, "\"recognizer\":\"")) || has(text, "\"unavailable\"")), "answers the recognition: " + text);
    std::cout << "Recognition: " << text << '\n';
    check(has(engine.ask("{\"id\":10,\"op\":\"recognize\",\"strokes\":[[1,2,3]]}"), "bad_request"), "rejects half a point");
    std::string long_ink = "{\"id\":11,\"op\":\"recognize\",\"strokes\":[[1,1";
    for (int n = 0; n < 100000; ++n) long_ink += ",1,1";
    check(has(engine.ask(long_ink + "]]}"), "too_large"), "limits the recognition");

    engine.send("{\"id\":12,\"op\":\"recognize\",\"strokes\":[]}\n");
    engine.close();
    check(has(engine.line(60).value_or(""), "\"id\":12"), "answers what it had before leaving");
    check(engine.exit_code(10000) == 0, "ends when its input is closed");
}

void lifetime(const fs::path &program) {
    {
        Engine engine(program, L"--contract 2");
        const auto line = engine.line().value_or("");
        check(has(line, "\"code\":\"contract\"") && has(line, "\"contract\":[1,1]"), "explains which contract it offers");
        check(engine.exit_code(5000) == 3, "ends with code 3 without that contract");
    }
    {
        Engine engine(program, L"--idle 1");
        engine.line();
        Sleep(600);
        check(has(engine.ask("{\"id\":1,\"op\":\"draw\",\"items\":[]}"), "true"), "answers before the idle time");
        Sleep(600);
        check(engine.exit_code(0) == STILL_ACTIVE, "a request starts the idle time again");
        check(engine.exit_code(5000) == 0, "ends by itself when nobody asks");
    }
    Engine engine(program, L"");
    engine.line();
    engine.ask("{\"id\":1,\"op\":\"settings\"}");
    struct Search { DWORD id; bool found; } search{engine.id, false};
    EnumWindows([](HWND window, LPARAM data) -> BOOL {
        auto &wanted = *reinterpret_cast<Search *>(data);
        DWORD owner{};
        GetWindowThreadProcessId(window, &owner);
        if (owner == wanted.id && IsWindowVisible(window)) wanted.found = true;
        return TRUE;
    }, reinterpret_cast<LPARAM>(&search));
    check(!search.found, "never shows a window");
}

// A portable copy with its own settings, which must come out untouched.
void settings(const fs::path &program) {
    const auto folder = fs::temp_directory_path() / (L"elite-pen-engine-" + std::to_wstring(GetCurrentProcessId()));
    fs::create_directories(folder / "data");
    const auto copy = folder / "Elite Pen Engine.exe";
    fs::copy_file(program, copy, fs::copy_options::overwrite_existing);
    write(folder / "portable.flag", "QA");
    const std::string ask = "{\"id\":1,\"op\":\"settings\"}";
    {
        Engine engine(copy, L"");
        engine.line();
        const auto empty = engine.ask(ask);
        check(has(empty, "\"ok\":true") && has(empty, "\"color\":\"#18181b\"") && has(empty, "\"width\":4,"), "uses the defaults of a new installation: " + empty.substr(0, 200));
        check(fs::is_empty(folder / "data"), "does not create settings");

        const std::string ini = "[ElitePen]\r\nHotkeySchemeVersion=2\r\nThickness=12.5\r\nColor=10,200,255\r\nCustomColors=#FF8800;#00AA11\r\nBoardTextSize=36\r\nBoardAutoText=1\r\nBoardFont=Ñandú \"X\"\r\nHotkeyPen=2,65\r\nHotkeyLine=3,66\r\n";
        const std::string pad = "[Koolertron]\r\nVersion=1\r\nEnabled=1\r\nK1=0,124\r\nK2=off\r\nK3=6,82\r\n";
        write(folder / "data" / "settings.ini", ini);
        write(folder / "data" / "koolertron-profile.ini", pad);
        const auto got = engine.ask(ask);
        for (const char *part : {"\"color\":\"#0ac8ff\",\"colors\":[\"#ff8800\",\"#00aa11\"],\"width\":12.5,\"font\":\"Ñandú \\\"X\\\"\",\"textSize\":36,\"autoText\":true",
                                 "{\"action\":\"Pen\",\"scope\":\"global\",\"mods\":2,\"vk\":65}", "{\"action\":\"Line\",\"scope\":\"global\",\"mods\":0,\"vk\":124}",
                                 "\"koolertron\":{\"enabled\":true,\"keys\":[{\"key\":1,\"action\":\"Line\",\"mods\":0,\"vk\":124},{\"key\":2,\"action\":\"Arrow\",\"mods\":0,\"vk\":0},{\"key\":3,\"action\":\"CurvedArrow\",\"mods\":6,\"vk\":82}",
                                 "\"scope\":\"board\"", "\\\\data\\\\settings.ini\",\"", "\\\\data\\\\koolertron-profile.ini\"]}"})
            check(has(got, part), std::string("settings include ") + part + "\n  received " + got);
        check(!has(got, "\"action\":\"Arrow\",\"scope\""), "a key switched off is not a shortcut");
        check(read(folder / "data" / "settings.ini") == ini && read(folder / "data" / "koolertron-profile.ini") == pad &&
                  std::distance(fs::directory_iterator(folder / "data"), {}) == 2, "settings are only read");
        write(folder / "data" / "settings.ini", "basura");
        check(has(engine.ask(ask), "\"unavailable\""), "a damaged file is not taken for new settings");
    }
    std::error_code ignored;
    fs::remove_all(folder, ignored);
}
} // namespace

int wmain(int count, wchar_t **arguments) {
    SetConsoleOutputCP(CP_UTF8);
    if (count < 3) return 2;
    const fs::path program = fs::absolute(arguments[1]).make_preferred(), examples = arguments[2];
    const bool rewrite = count > 3 && std::wstring_view(arguments[3]) == L"--write";
    fixtures(program, examples, rewrite);
    if (!rewrite) {
        conversation(program);
        numbers(program, examples.parent_path() / "engine-numbers.jsonl");
        lifetime(program);
        settings(program);
    }
    std::cout << checks - failures << " engine checks passed";
    if (failures) std::cout << ", " << failures << " failed";
    std::cout << '\n';
    return failures ? 1 : 0;
}
