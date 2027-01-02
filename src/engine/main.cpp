// Elite Pen without windows: other programs of the family send points through standard
// input and receive its ink. The contract is docs/ENGINE.md; nothing here writes files.
#include "../board_recognition.hpp"
#include "../color_values.hpp"
#include "../koolertron_profile.hpp"
#include "../preferences.hpp"
#include "elite_pen_version.h"
#include "ink_vector.hpp"
#include "json.hpp"

#include <windows.h>
#include <objbase.h>
#include <shellapi.h>

#include <atomic>
#include <condition_variable>
#include <mutex>
#include <thread>

namespace {
using namespace elite_pen;
using namespace elite_pen::win;

constexpr int kContractMajor = 1, kContractMinor = 1;
constexpr std::size_t kLineLimit = 16U * 1024U * 1024U;
constexpr std::size_t kItemLimit = 2000;
constexpr std::size_t kPointLimit = 200000;       // Of a whole request.
constexpr std::size_t kRecognitionLimit = 100000; // The same as the recogniser.
constexpr int kReadingLimit = 6;
constexpr float kCoordinateLimit = 1000000;

// Nothing has to be saved, and the recogniser of Windows may be busy in its thread.
[[noreturn]] void leave(UINT code) {
    TerminateProcess(GetCurrentProcess(), code);
    std::abort();
}

void send(std::string line) {
    static std::mutex mutex;
    line += '\n';
    const std::lock_guard lock(mutex);
    const HANDLE output = GetStdHandle(STD_OUTPUT_HANDLE);
    for (std::size_t sent = 0; sent < line.size();) {
        DWORD count{};
        const auto size = static_cast<DWORD>(std::min<std::size_t>(line.size() - sent, 1U << 20));
        if (!WriteFile(output, line.data() + sent, size, &count, nullptr) || !count)
            leave(0); // Nobody is listening any more.
        sent += count;
    }
}

struct Failure {
    const char *code;
    const char *message;
};
std::string failure_json(Failure failure) {
    return std::string("{\"code\":\"") + failure.code + "\",\"message\":" + json::quoted(failure.message) + '}';
}
std::string answer(std::string_view id, std::string_view fields) {
    return "{\"id\":" + std::string(id) + ",\"ok\":true" + std::string(fields) + '}';
}
std::string refuse(std::string_view id, Failure failure) {
    return "{\"id\":" + std::string(id) + ",\"ok\":false,\"error\":" + failure_json(failure) + '}';
}

std::string utf8(std::wstring_view text) {
    if (text.empty())
        return {};
    const int size = static_cast<int>(text.size());
    std::string result(static_cast<std::size_t>(
                           WideCharToMultiByte(CP_UTF8, 0, text.data(), size, nullptr, 0, nullptr, nullptr)),
                       '\0');
    WideCharToMultiByte(CP_UTF8, 0, text.data(), size, result.data(), static_cast<int>(result.size()), nullptr,
                        nullptr);
    return result;
}
// At most two decimals and no exponent, like the paths.
std::string number(float value) {
    char text[64];
    const auto rounded = std::round(static_cast<double>(value) * 100) / 100;
    const auto end = std::to_chars(text, text + sizeof(text), rounded == 0 ? 0.0 : rounded, std::chars_format::fixed);
    return {text, end.ptr};
}
std::string color(Color value) {
    auto text = utf8(color_hex(value));
    for (auto &c : text)
        if (c >= 'A' && c <= 'F')
            c = static_cast<char>(c - 'A' + 'a');
    return json::quoted(text);
}

std::string hello() {
    std::string line = "{\"engine\":\"elite-pen\",\"contract\":[" + std::to_string(kContractMajor) + ',' +
                       std::to_string(kContractMinor) + "],\"app\":\"" ELITE_PEN_VERSION
                       "\",\"ops\":[\"draw\",\"recognize\",\"settings\"],\"tools\":[";
    bool first = true;
    for (const auto &tool : ink_tools()) {
        line += first ? "" : ",";
        first = false;
        line += "{\"id\":" + json::quoted(tool.id) + ",\"label\":" + json::quoted(tool.label) +
                ",\"input\":" + (tool.freehand() ? "\"points\"" : "\"box\"") + '}';
    }
    return line + "],\"limits\":{\"line\":" + std::to_string(kLineLimit) + ",\"items\":" +
           std::to_string(kItemLimit) + ",\"points\":" + std::to_string(kPointLimit) + ",\"recognize\":" +
           std::to_string(kRecognitionLimit) + "}}";
}

// ---------- draw ----------

std::string item_json(std::string_view raw, std::size_t &points_left) {
    const auto wrong = [](const char *message, const char *code = "bad_request") {
        return "{\"error\":" + failure_json({code, message}) + '}';
    };
    std::string_view tool_raw, width_raw, points_raw, box_raw, pressure_raw, scale_raw;
    json::Reader(raw).object([&](std::string_view key, std::string_view value) {
        if (key == "tool") tool_raw = value;
        else if (key == "width") width_raw = value;
        else if (key == "points") points_raw = value;
        else if (key == "box") box_raw = value;
        else if (key == "pressure") pressure_raw = value;
        else if (key == "scale") scale_raw = value;
        return true;
    });
    const auto name = json::as_text(tool_raw);
    const auto *tool = name ? find_ink_tool(*name) : nullptr;
    if (!tool)
        return wrong("Herramienta desconocida.");
    const auto width = json::as_number(width_raw);
    if (!width || *width < .01F || *width > 10000)
        return wrong("El grosor va de 0.01 a 10000.");
    if (!pressure_raw.empty() && pressure_raw != "true" && pressure_raw != "false")
        return wrong("«pressure» es true o false.");
    const auto scale = scale_raw.empty() ? std::optional<float>(1.0F) : json::as_number(scale_raw);
    if (!scale || *scale < .01F || *scale > 1000)
        return wrong("«scale» va de 0.01 a 1000.");

    BoardObject object;
    object.ink.kind = tool->tool;
    object.ink.width = *width;
    std::vector<float> values;
    if (tool->freehand()) {
        const bool good = json::as_numbers(points_raw, values, points_left * 3);
        if (!good && values.size() == points_left * 3)
            return wrong("Demasiados puntos en una petición.", "too_large");
        if (!good || values.empty() || values.size() % 3)
            return wrong("«points» lleva x, y y presión por cada punto.");
        points_left -= values.size() / 3;
        const bool pressure = pressure_raw != "false";
        for (std::size_t n = 0; n < values.size(); n += 3) {
            const PointF p{values[n], values[n + 1]};
            if (std::abs(p.x) > kCoordinateLimit || std::abs(p.y) > kCoordinateLimit)
                return wrong("Coordenada fuera de límites.");
            // The board leaves out the points that a hand cannot have meant.
            if (n && distance(object.ink.points.back(), p) * *scale < kBoardPointSpacing)
                continue;
            object.ink.points.push_back(p);
            if (pressure)
                object.pressures.push_back(std::clamp(values[n + 2], 0.0F, 1.0F));
        }
    } else {
        if (!json::as_numbers(box_raw, values, 4) || values.size() != 4)
            return wrong("«box» lleva x1, y1, x2 e y2.");
        for (const auto value : values)
            if (std::abs(value) > kCoordinateLimit)
                return wrong("Coordenada fuera de límites.");
        const PointF first{values[0], values[1]};
        PointF second{values[2], values[3]};
        if (tool->tool == Tool::Square) {
            const float dx = second.x - first.x, dy = second.y - first.y;
            const float side = std::max(std::abs(dx), std::abs(dy));
            second = {first.x + std::copysign(side, dx), first.y + std::copysign(side, dy)};
        }
        object.ink.points = {first, second};
    }

    const auto drawn = ink_vector(object);
    std::string result = "{\"parts\":[";
    for (const auto &part : drawn.parts) {
        if (result.back() == '}')
            result += ',';
        if (part.paint == InkPaint::Fill)
            result += "{\"paint\":\"fill\",\"d\":\"";
        else
            result += "{\"paint\":\"stroke\",\"width\":" + number(part.width) + ",\"cap\":" +
                      (part.paint == InkPaint::Stroke ? "\"round\"" : "\"flat\"") + ",\"d\":\"";
        result += part.d;
        result += "\"}";
    }
    const auto &b = drawn.bounds;
    return result + "],\"opacity\":" + number(drawn.opacity) + ",\"bounds\":[" + number(b.left) + ',' +
           number(b.top) + ',' + number(b.right) + ',' + number(b.bottom) + "]}";
}

std::string draw(std::string_view id, std::string_view items_raw) {
    std::string items;
    std::size_t count = 0, points_left = kPointLimit;
    const bool good = json::Reader(items_raw).array([&](std::string_view item) {
        if (++count > kItemLimit || item.front() != '{')
            return false;
        items += (items.empty() ? "" : ",") + item_json(item, points_left);
        return true;
    });
    if (count > kItemLimit)
        return refuse(id, {"too_large", "Demasiados elementos en una petición."});
    if (!good)
        return refuse(id, {"bad_request", "«items» es una lista de objetos."});
    return answer(id, ",\"items\":[" + items + ']');
}

// ---------- recognize ----------

using Strokes = std::vector<std::vector<PointF>>;

// Recognition takes from tenths of a second to several seconds: it has its own thread
// and never delays the ink.
class Recognition {
  public:
    void add(std::string id, Strokes strokes, bool number) {
        const std::lock_guard lock(mutex_);
        waiting_.push_back({std::move(id), std::move(strokes), number});
        if (!started_)
            std::thread([this] { work(); }).detach();
        started_ = true;
        changed_.notify_all();
    }
    bool busy() {
        const std::lock_guard lock(mutex_);
        return working_ || !waiting_.empty();
    }
    void finish(std::chrono::seconds most) {
        std::unique_lock lock(mutex_);
        changed_.wait_for(lock, most, [this] { return !working_ && waiting_.empty(); });
    }

  private:
    struct Job {
        std::string id;
        Strokes strokes;
        bool number{};
    };
    void work() {
        CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
        InkReader reader; // Stays open between requests.
        std::unique_lock lock(mutex_);
        for (;;) {
            changed_.wait(lock, [this] { return !waiting_.empty(); });
            const Job job = std::move(waiting_.front());
            waiting_.pop_front();
            working_ = true;
            lock.unlock();
            const auto found = reader.read(job.strokes, {job.number, kReadingLimit});
            const auto message = utf8(found.error);
            std::string alternates;
            for (const auto &reading : found.alternates)
                alternates += (alternates.empty() ? "" : ",") + json::quoted(utf8(reading));
            send(found.error.empty()
                     ? answer(job.id, ",\"text\":" + json::quoted(utf8(found.text)) + ",\"recognizer\":" +
                                          json::quoted(utf8(found.recognizer)) + ",\"alternates\":[" +
                                          alternates + ']')
                     : refuse(job.id, {"unavailable", message.c_str()}));
            lock.lock();
            working_ = false;
            changed_.notify_all();
        }
    }
    std::mutex mutex_;
    std::condition_variable changed_;
    std::deque<Job> waiting_;
    bool started_{}, working_{};
};

// Empty when it was handed to the thread.
std::string recognize(std::string_view id, std::string_view strokes_raw, std::string_view expect,
                      Recognition &recognition) {
    Strokes strokes;
    std::size_t left = kRecognitionLimit;
    bool large = false;
    const bool good = json::Reader(strokes_raw).array([&](std::string_view raw) {
        std::vector<float> values;
        if (!json::as_numbers(raw, values, left * 2)) {
            large = values.size() == left * 2;
            return false;
        }
        if (values.size() % 2)
            return false;
        left -= values.size() / 2;
        auto &stroke = strokes.emplace_back();
        for (std::size_t n = 0; n < values.size(); n += 2) {
            if (std::abs(values[n]) > kCoordinateLimit || std::abs(values[n + 1]) > kCoordinateLimit)
                return false;
            stroke.push_back({values[n], values[n + 1]});
        }
        return true;
    });
    if (large)
        return refuse(id, {"too_large", "Convierte fragmentos de escritura más pequeños."});
    if (!good)
        return refuse(id, {"bad_request", "«strokes» es una lista de trazos con x e y por cada punto."});
    // Another word is from a later contract: it reads as usual, like an engine that ignores it.
    recognition.add(std::string(id), std::move(strokes), json::as_text(expect) == "number");
    return {};
}

// ---------- settings ----------

std::string binding_json(HotkeyBinding binding) {
    return "\"mods\":" + std::to_string(binding.modifiers) + ",\"vk\":" + std::to_string(binding.virtual_key);
}

std::string settings(std::string_view id) {
    const PreferencesStore store;
    LoadReport report;
    const auto preferences = store.load(&report);
    if (report.unreadable)
        return refuse(id, {"unavailable", "No se pudieron leer los ajustes de Elite Pen."});
    std::string fields = ",\"color\":" + color(preferences.color) + ",\"colors\":[";
    for (std::size_t n = 0; n < preferences.custom_colors.size(); ++n)
        fields += (n ? "," : "") + color(preferences.custom_colors[n]);
    fields += "],\"width\":" + number(preferences.thickness) + ",\"font\":" +
              json::quoted(utf8(preferences.board_font)) + ",\"textSize\":" + number(preferences.board_text_size) +
              ",\"autoText\":" + (preferences.board_auto_text ? "true" : "false") + ",\"keys\":[";
    constexpr const char *scopes[]{"global", "zoom", "board"};
    bool first = true;
    for (std::size_t action = 0; action < kHotkeyActionCount; ++action) {
        const auto binding = preferences.hotkeys[action];
        if (!binding.virtual_key)
            continue;
        fields += (first ? "" : ",") + ("{\"action\":" + json::quoted(hotkey_action_name(action))) +
                  ",\"scope\":\"" + scopes[hotkey_scope(action)] + "\"," + binding_json(binding) + '}';
        first = false;
    }
    fields += std::string("],\"koolertron\":{\"enabled\":") +
              (preferences.koolertron.enabled ? "true" : "false") + ",\"keys\":[";
    for (std::size_t slot = 0; slot < kKoolertronMap.size(); ++slot)
        fields += (slot ? "," : "") + ("{\"key\":" + std::to_string(kKoolertronMap[slot].number)) +
                  ",\"action\":" + json::quoted(hotkey_action_name(koolertron_action(slot))) + ',' +
                  binding_json(preferences.koolertron.keys[slot]) + '}';
    return answer(id, fields + "]},\"files\":[" + json::quoted(utf8(store.path())) + ',' +
                          json::quoted(utf8(store.profile_path())) + ']');
}

// ---------- Requests ----------

bool valid_id(std::string_view raw) {
    if (raw.empty() || raw.size() > 66)
        return false;
    if (raw.front() == '"')
        return std::all_of(raw.begin(), raw.end(), [](char c) { return c >= 32 && c < 127; });
    return std::all_of(raw.begin(), raw.end(), [](char c) { return c >= '0' && c <= '9'; });
}

std::string respond(std::string_view line, Recognition &recognition) {
    std::string_view id = "null", op_raw, items, strokes, expect;
    bool known = false;
    json::Reader reader(line);
    const bool good = reader.object([&](std::string_view key, std::string_view value) {
        if (key == "id" && valid_id(value)) {
            id = value;
            known = true;
        } else if (key == "op") op_raw = value;
        else if (key == "items") items = value;
        else if (key == "strokes") strokes = value;
        else if (key == "expect") expect = value;
        return true;
    }) && reader.finished();
    if (!good)
        return refuse("null", {"bad_request", "La línea no es un objeto JSON."});
    if (!known)
        return refuse("null", {"bad_request", "«id» es un entero o un texto corto."});
    const auto op = json::as_text(op_raw).value_or("");
    try {
        if (op == "draw")
            return draw(id, items);
        if (op == "recognize")
            return recognize(id, strokes, expect, recognition);
        if (op == "settings")
            return settings(id);
    } catch (...) {
        return refuse(id, {"internal", "El motor no pudo completar la petición."});
    }
    return refuse(id, {"unknown_op", "Operación desconocida."});
}

struct Options {
    int contract{kContractMajor};
    int idle{120};
};
Options read_options() {
    Options options;
    int count{};
    LPWSTR *arguments = CommandLineToArgvW(GetCommandLineW(), &count);
    for (int n = 1; arguments && n + 1 < count; ++n) {
        const std::wstring_view name(arguments[n]);
        if (name == L"--contract")
            options.contract = _wtoi(arguments[++n]);
        else if (name == L"--idle")
            options.idle = std::clamp(_wtoi(arguments[++n]), 0, 86400);
    }
    LocalFree(arguments);
    return options;
}

} // namespace

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR, int) {
    SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX);
    const auto options = read_options();
    if (options.contract != kContractMajor) {
        send("{\"engine\":\"elite-pen\",\"contract\":[" + std::to_string(kContractMajor) + ',' +
             std::to_string(kContractMinor) + "],\"app\":\"" ELITE_PEN_VERSION "\",\"error\":" +
             failure_json({"contract", "Esta versión de Elite Pen no ofrece ese contrato."}) + '}');
        leave(3);
    }
    send(hello());

    static Recognition recognition;
    static std::mutex working;
    static std::atomic<ULONGLONG> last_request{GetTickCount64()};
    if (options.idle)
        std::thread([idle = static_cast<ULONGLONG>(options.idle) * 1000] {
            for (;;) {
                const auto quiet = GetTickCount64() - last_request;
                if (quiet < idle) {
                    Sleep(static_cast<DWORD>(idle - quiet));
                    continue;
                }
                const std::lock_guard lock(working);
                if (recognition.busy())
                    last_request = GetTickCount64();
                else if (GetTickCount64() - last_request >= idle)
                    leave(0);
            }
        }).detach();

    const HANDLE input = GetStdHandle(STD_INPUT_HANDLE);
    std::string pending;
    std::vector<char> chunk(1U << 16);
    bool discarding = false;
    DWORD count{};
    while (ReadFile(input, chunk.data(), static_cast<DWORD>(chunk.size()), &count, nullptr) && count) {
        const std::lock_guard lock(working);
        last_request = GetTickCount64();
        std::string_view rest(chunk.data(), count);
        for (auto end = rest.find('\n'); end != std::string_view::npos; end = rest.find('\n')) {
            pending += rest.substr(0, end);
            rest.remove_prefix(end + 1);
            if (discarding || pending.size() > kLineLimit)
                send(refuse("null", {"too_large", "La línea supera el límite."}));
            else if (pending.find_first_not_of(" \t\r") != std::string::npos)
                if (const auto line = respond(pending, recognition); !line.empty())
                    send(line);
            pending.clear();
            discarding = false;
        }
        if (discarding)
            continue;
        pending += rest;
        if (pending.size() > kLineLimit) {
            discarding = true;
            std::string().swap(pending);
        }
        last_request = GetTickCount64();
    }
    // The other side left or finished: what is already being read is still answered.
    recognition.finish(std::chrono::seconds(30));
    leave(0);
}
