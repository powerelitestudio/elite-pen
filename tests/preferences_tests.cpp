#include "preferences.hpp"
#include "koolertron_profile.hpp"
#include "history_shortcuts.hpp"
#include "control_layout.hpp"

#include <windows.h>

#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <string>

using namespace elite_pen;
using namespace elite_pen::win;

namespace {

int failures = 0;

void check(bool condition, const char* message) {
    if (!condition) {
        std::cerr << "FAIL: " << message << '\n';
        ++failures;
    }
}

std::filesystem::path executable_directory() {
    std::wstring path(32768, L'\0');
    const DWORD length = GetModuleFileNameW(nullptr, path.data(),
                                            static_cast<DWORD>(path.size()));
    path.resize(length);
    return std::filesystem::path(path).parent_path();
}

std::string read_text(const std::wstring& path) {
    std::ifstream input{std::filesystem::path(path), std::ios::binary};
    return {std::istreambuf_iterator<char>(input), {}};
}

void write_text(const std::wstring& path, const std::string& text) {
    std::ofstream{std::filesystem::path(path), std::ios::binary | std::ios::trunc} << text;
}

std::string replaced(std::string text, const std::string& from, const std::string& to) {
    const auto at = text.find(from);
    check(at != std::string::npos, ("fixture contains " + from).c_str());
    return at == std::string::npos ? text : text.replace(at, from.size(), to);
}

bool uses_whole_map(const Preferences& preferences) {
    for (const auto& key : kKoolertronMap)
        if (preferences.hotkeys[static_cast<std::size_t>(key.action)] != key.binding) return false;
    return true;
}

bool no_repeated_hotkeys(const Preferences& preferences) {
    for (std::size_t a = 0; a < kHotkeyActionCount; ++a)
        for (std::size_t b = 0; b < a; ++b)
            if (preferences.hotkeys[a].virtual_key && hotkey_scopes_overlap(a, b) &&
                preferences.hotkeys[a] == preferences.hotkeys[b]) return false;
    return true;
}

// Each case starts in an empty folder with its own settings, profile and log.
void koolertron_tests(const std::filesystem::path& root) {
    constexpr auto index = [](HotkeyAction action) { return static_cast<std::size_t>(action); };
    const auto line = index(HotkeyAction::Line), triangle = index(HotkeyAction::Triangle);
    const auto rectangle = index(HotkeyAction::Rectangle), pen = index(HotkeyAction::Pen);
    const auto background = index(HotkeyAction::BoardBackground), text = index(HotkeyAction::Text);
    int number = 0;
    const auto fresh = [&] {
        const auto folder = root / (L"koolertron-" + std::to_wstring(++number));
        std::filesystem::remove_all(folder);
        std::filesystem::create_directories(folder);
        return PreferencesStore((folder / L"settings.ini").wstring());
    };
    // The studio's installation before this version: the map lives in settings.ini.
    Preferences studio;
    for (const auto& key : kKoolertronMap) studio.hotkeys[index(key.action)] = key.binding;
    studio.custom_colors = {{255, 105, 180, 255}};
    studio.has_palette_position = true;
    std::wstring error;

    check(kKoolertronMap.size() == 15 && uses_whole_map(studio) && no_repeated_hotkeys(studio),
          "the approved map covers K1-K13, K15 and K16 without repeating a combination");
    check(hotkey_scope(background) == 2, "K16 stays limited to the editable board");

    {   // Someone without the keypad notices nothing.
        const auto store = fresh();
        Preferences plain;
        plain.hotkeys[pen] = {0, VK_F13};
        check(store.save(plain), "plain settings save");
        LoadReport report;
        const auto loaded = store.load(&report);
        check(!loaded.koolertron.configured && !loaded.koolertron.enabled && !report.migrated &&
              report.recovered.empty() && loaded.hotkeys == plain.hotkeys,
              "one shared function key does not switch the profile on");
        check(!std::filesystem::exists(store.profile_path()), "no profile file appears without the keypad");
        const auto target = store.path() + L".json";
        check(store.export_json(target, loaded, error) &&
              read_text(target).find("koolertron") == std::string::npos,
              "files exported without the keypad still open in earlier versions");
    }
    {   // Migration, then the failure of 23, 25 and 29 December.
        const auto store = fresh();
        check(store.save(studio), "studio settings save");
        check(!std::filesystem::exists(store.profile_path()), "an earlier version leaves no profile");
        LoadReport report;
        const auto migrated = store.load(&report);
        check(report.migrated && migrated.koolertron.configured && migrated.koolertron.enabled &&
              !migrated.koolertron.inferred && migrated.hotkeys == studio.hotkeys &&
              no_repeated_hotkeys(migrated), "a map already in use becomes the profile without duplicates");
        check(store.save(migrated), "migrated profile saves");
        const auto again = store.load(&report);
        check(!report.migrated && report.recovered.empty() && again.koolertron == migrated.koolertron &&
              again.hotkeys == migrated.hotkeys, "the profile reloads exactly and migrates once");

        // An earlier version, or anything else, replaces settings.ini with factory values.
        const auto wiped = fresh();
        check(wiped.save(Preferences{}), "factory settings fixture saves");
        const auto factory = read_text(wiped.path());
        for (const auto& key : kKoolertronMap)
            if (key.number != 13)
                check(Preferences{}.hotkeys[index(key.action)] == HotkeyBinding{},
                      "factory settings leave the same fourteen actions empty");
        write_text(store.path(), factory);
        const auto recovered = store.load(&report);
        check(report.recovered.size() == 14 && uses_whole_map(recovered) && no_repeated_hotkeys(recovered),
              "fourteen emptied shortcuts come back complete from the profile");
        check(store.save(recovered) && read_text(store.path()).find("HotkeyLine=0,124") != std::string::npos,
              "settings.ini shows the map again after the next save");

        // The same failure with no profile saved yet: the button brings the map back.
        auto manual = wiped.load(&report);
        check(!report.migrated && !manual.koolertron.enabled && !uses_whole_map(manual),
              "empty shortcuts alone never switch the profile on");
        restore_koolertron_map(manual);
        check(uses_whole_map(manual) && manual.koolertron.enabled && wiped.save(manual) &&
              uses_whole_map(wiped.load()), "restoring rebuilds and keeps the complete map");

        // Losing only the profile file loses nothing: settings.ini mirrors it.
        std::filesystem::remove(store.profile_path());
        check(store.load(&report).koolertron == migrated.koolertron && report.migrated,
              "a missing profile file is rebuilt from settings.ini");
    }
    {   // A key switched off on purpose is not a missing entry.
        const auto store = fresh();
        auto current = studio;
        enable_koolertron_profile(current);
        assign_hotkey(current, triangle, {});
        assign_hotkey(current, rectangle, {MOD_CONTROL | MOD_ALT, 'R'});
        assign_hotkey(current, pen, {MOD_CONTROL | MOD_ALT, 'P'});
        check(store.save(current), "customized profile saves");
        auto loaded = store.load();
        check(loaded.hotkeys[triangle] == HotkeyBinding{} &&
              loaded.hotkeys[rectangle] == HotkeyBinding{MOD_CONTROL | MOD_ALT, 'R'} &&
              loaded.koolertron == current.koolertron &&
              koolertron_customized(loaded.koolertron) == std::vector<std::size_t>{4, 6},
              "a disabled key and a personal combination survive a restart");
        const auto saved = read_text(store.profile_path());
        check(saved.find("K5=off\r\n") != std::string::npos, "the profile names a disabled key explicitly");

        write_text(store.path(), replaced(read_text(store.path()), "HotkeyLine=0,124", "HotkeyLine=0,0"));
        LoadReport report;
        loaded = store.load(&report);
        check(report.recovered == std::vector<std::size_t>{0} && loaded.hotkeys[line] == HotkeyBinding{0, VK_F13} &&
              loaded.hotkeys[triangle] == HotkeyBinding{},
              "a lost key returns while the disabled one stays disabled");
        write_text(store.profile_path(), replaced(replaced(saved, "K1=0,124\r\n", ""), "K2=0,125", "K2=0,0"));
        loaded = store.load();
        check(loaded.hotkeys[line] == HotkeyBinding{0, VK_F13} &&
              loaded.hotkeys[index(HotkeyAction::Arrow)] == HotkeyBinding{0, VK_F14} &&
              loaded.hotkeys[triangle] == HotkeyBinding{},
              "an absent entry or a stray 0,0 takes the approved map, never an empty key");
        write_text(store.profile_path(), replaced(replaced(saved, "K1=0,124", "K1=0,125"), "K9=0,132", "K9=6,83"));
        loaded = store.load();
        check(uses_whole_map(loaded) == false && loaded.hotkeys[line] == HotkeyBinding{0, VK_F13} &&
              loaded.hotkeys[index(HotkeyAction::Cross)] == HotkeyBinding{0, VK_F21} && no_repeated_hotkeys(loaded),
              "repeated or reserved combinations in a damaged profile fall back key by key");

        write_text(store.profile_path(), saved);
        loaded = store.load();
        reset_general_hotkeys(loaded);
        check(loaded.hotkeys[pen] == kDefaultHotkeys[pen] && loaded.hotkeys[line] == HotkeyBinding{0, VK_F13} &&
              loaded.hotkeys[triangle] == HotkeyBinding{} &&
              loaded.hotkeys[rectangle] == HotkeyBinding{MOD_CONTROL | MOD_ALT, 'R'},
              "a general reset leaves the keypad exactly as it was");
        loaded.hotkeys[pen] = {MOD_CONTROL | MOD_ALT, 'P'};
        restore_koolertron_map(loaded);
        check(uses_whole_map(loaded) && loaded.hotkeys[pen] == HotkeyBinding{MOD_CONTROL | MOD_ALT, 'P'},
              "restoring the keypad does not touch any other shortcut");
    }
    {   // Installations that switched a key off before this version, or never had it.
        const auto store = fresh();
        auto earlier = studio;
        earlier.hotkeys[triangle] = {};
        check(store.save(earlier), "earlier customized settings save");
        write_text(store.path(), replaced(read_text(store.path()), "HotkeyBoardBackground=6,123\r\n", ""));
        const auto loaded = store.load();
        check(loaded.koolertron.enabled && loaded.hotkeys[triangle] == HotkeyBinding{} &&
              loaded.hotkeys[background] == HotkeyBinding{MOD_CONTROL | MOD_SHIFT, VK_F12},
              "migration keeps an explicit empty key and completes one the file never had");
    }
    {   // Switching the profile off returns the general shortcuts and frees the keys.
        const auto store = fresh();
        Preferences general;
        general.hotkeys[rectangle] = {MOD_CONTROL | MOD_ALT, 'R'};
        general.hotkeys[pen] = {0, VK_F13};
        auto current = general;
        check(koolertron_displaced(current, current.koolertron) == std::vector<std::size_t>{pen},
              "an outside action holding a keypad combination is reported before switching on");
        enable_koolertron_profile(current);
        check(uses_whole_map(current) && current.hotkeys[pen] == HotkeyBinding{} && no_repeated_hotkeys(current),
              "the profile takes its combinations without registering any of them twice");
        assign_hotkey(current, triangle, {});
        check(store.save(current), "enabled profile saves");
        current = store.load();
        disable_koolertron_profile(current);
        check(store.save(current), "disabled profile saves");
        LoadReport report;
        current = store.load(&report);
        check(current.koolertron.configured && !current.koolertron.enabled && !report.migrated &&
              current.hotkeys[rectangle] == HotkeyBinding{MOD_CONTROL | MOD_ALT, 'R'} &&
              current.hotkeys[line] == HotkeyBinding{} && current.hotkeys[text] == kDefaultHotkeys[text],
              "switching off returns the general shortcuts and stays off after a restart");
        enable_koolertron_profile(current);
        check(current.hotkeys[triangle] == HotkeyBinding{} && current.hotkeys[line] == HotkeyBinding{0, VK_F13},
              "switching on again remembers the disabled key");

        auto moved = studio;
        enable_koolertron_profile(moved);
        disable_koolertron_profile(moved);
        check(moved.hotkeys[line] == HotkeyBinding{}, "switching off also frees a map that came from settings.ini");
    }
    {   // Imports: old files, files with their own section, and files that make no sense.
        const auto store = fresh();
        auto local = studio;
        enable_koolertron_profile(local);
        assign_hotkey(local, triangle, {});
        const auto file = store.path() + L".json";
        Preferences old_file;
        old_file.hotkeys[rectangle] = {0, VK_F19};
        old_file.hotkeys[pen] = {0, VK_F14};
        old_file.board_font = L"Consolas";
        check(store.export_json(file, old_file, error), "old configuration without a section exports");
        Preferences imported;
        check(store.read_json(file, imported, error) && !imported.koolertron.configured &&
              keep_local_koolertron(imported, local), "an old file is recognized and keeps the local profile");
        check(imported.koolertron.enabled && imported.koolertron.keys == local.koolertron.keys &&
              imported.hotkeys[line] == HotkeyBinding{0, VK_F13} && imported.hotkeys[triangle] == HotkeyBinding{} &&
              imported.board_font == L"Consolas" && no_repeated_hotkeys(imported),
              "the rest of the old file applies around the local map and its customizations");
        disable_koolertron_profile(imported);
        check(imported.hotkeys[rectangle] == HotkeyBinding{}, "an old copy of the map is not a general shortcut");

        auto off = local;
        disable_koolertron_profile(off);
        check(store.read_json(file, imported, error) && keep_local_koolertron(imported, off) &&
              !imported.koolertron.enabled && imported.hotkeys[pen] == HotkeyBinding{0, VK_F14},
              "an old file does not switch on a profile the user switched off");

        check(store.export_json(file, studio, error) && store.read_json(file, imported, error) &&
              !keep_local_koolertron(imported, Preferences{}) && imported.koolertron.enabled && uses_whole_map(imported),
              "a recovery file with the whole map creates the profile on a new computer");
        check(store.export_json(file, local, error) && store.read_json(file, imported, error) &&
              !keep_local_koolertron(imported, studio) && imported.koolertron == local.koolertron &&
              imported.hotkeys == local.hotkeys, "a file with its own section moves the exact profile");

        const auto good = read_text(file);
        for (const auto& [from, to] : {std::pair<std::string, std::string>{"\"K1\": \"0,124\"", "\"K1\": \"0,999\""},
                {"\"K1\": \"0,124\"", "\"K1\": \"0,125\""}, {"\"K1\": \"0,124\"", "\"K14\": \"3,121\""},
                {"\"Enabled\": \"1\"", "\"Enabled\": \"yes\""}, {"\"Version\": \"1\"", "\"Version\": \"2\""}}) {
            write_text(file, replaced(good, from, to));
            imported.board_font = L"unchanged";
            check(!store.read_json(file, imported, error) && imported.board_font == L"unchanged",
                  "an invalid Koolertron section rejects the whole file");
        }
        write_text(file, replaced(good, "\"K1\": \"0,124\",", ""));
        check(store.read_json(file, imported, error) && imported.koolertron.keys[0] == HotkeyBinding{0, VK_F13},
              "a section without one key completes it from the approved map");
    }
    {   // The log names the operation that empties a shortcut, and only then.
        const auto store = fresh();
        check(store.save(studio, "prueba inicial") && store.save(studio) &&
              !std::filesystem::exists(store.log_path()), "ordinary saves leave no log");
        auto emptied = studio;
        emptied.hotkeys[line] = emptied.hotkeys[triangle] = {};
        check(store.save(emptied, "operación de prueba"), "emptied settings save");
        const auto log = read_text(store.log_path());
        check(log.find("operación de prueba | HotkeyLine 0,124 -> 0,0; HotkeyTriangle 0,128 -> 0,0") != std::string::npos,
              "the log says which operation emptied which shortcuts");
        check(store.save(emptied) && read_text(store.log_path()) == log, "an already empty shortcut is not logged again");
    }
    {   // An unreadable file is never treated as a new installation.
        const auto store = fresh();
        auto current = studio;
        enable_koolertron_profile(current);
        check(store.save(current), "settings before the lock save");
        const auto intact = read_text(store.path());
        HANDLE lock = CreateFileW(store.path().c_str(), GENERIC_READ, 0, nullptr, OPEN_EXISTING, 0, nullptr);
        check(lock != INVALID_HANDLE_VALUE, "settings can be locked by another program");
        LoadReport report;
        const auto blind = store.load(&report);
        check(report.unreadable && uses_whole_map(blind) && !store.save(blind),
              "a locked file is reported, keeps the keypad working and is not overwritten");
        CloseHandle(lock);
        check(read_text(store.path()) == intact, "the locked settings stay intact");
        check(store.save(blind) && read_text(store.path() + L".unreadable") == intact,
              "the unread settings are kept aside before the first save");

        write_text(store.path(), std::string(3400, '\0'));  // What a power cut can leave behind.
        check(uses_whole_map(store.load(&report)) && report.unreadable, "a zeroed file is damaged, not new");
        std::filesystem::remove(store.path());
        check(uses_whole_map(store.load(&report)) && !report.unreadable, "a deleted settings.ini still finds the keypad");
    }
}

}  // namespace

int main() {
    HistoryShortcutRouter keys;
    check(keys.route('Z', true, MOD_CONTROL, true, false) == HistoryKeyResult::Undo,
          "Ctrl+Z undoes annotations");
    check(keys.route('Z', true, MOD_CONTROL, true, false) == HistoryKeyResult::Consume,
          "holding undo does not erase the whole history");
    check(keys.route('Z', false, 0, false, false) == HistoryKeyResult::Consume,
          "owned key-up stays consumed after leaving drawing mode");
    check(keys.route('Y', true, MOD_CONTROL, true, false) == HistoryKeyResult::Redo,
          "Ctrl+Y redoes annotations");
    keys.route('Y', false, 0, true, false);
    for (const UINT modifiers : {0U, static_cast<UINT>(MOD_SHIFT),
            static_cast<UINT>(MOD_CONTROL | MOD_SHIFT),
            static_cast<UINT>(MOD_CONTROL | MOD_ALT),
            static_cast<UINT>(MOD_CONTROL | MOD_WIN)}) {
        check(keys.route('Z', true, modifiers, true, false) == HistoryKeyResult::Pass,
              "plain typing, zoom, AltGr and other combinations pass through");
        check(keys.route('Z', false, modifiers, true, false) == HistoryKeyResult::Pass,
              "unowned key-up passes through");
    }
    check(keys.route('Z', true, MOD_CONTROL, false, false) == HistoryKeyResult::Pass,
          "interact, live zoom and text editing keep their own undo");
    check(keys.route('Z', true, MOD_CONTROL, true, false) == HistoryKeyResult::Pass,
          "a key already held before annotation is not stolen on repeat");
    keys.route('Z', false, 0, true, false);
    check(keys.route('Z', true, MOD_CONTROL, true, true) == HistoryKeyResult::Pass,
          "custom shortcuts take precedence without double dispatch");
    keys.route('Z', false, 0, true, false);
    check(keys.route('V', true, MOD_CONTROL, true, false) == HistoryKeyResult::Pass,
          "unrelated shortcuts remain untouched");

    const auto root = executable_directory();
    const auto data = root / L"data";
    std::error_code error;
    std::filesystem::remove_all(data, error);
    error.clear();
    {
        std::ofstream flag(root / L"portable.flag", std::ios::binary | std::ios::trunc);
        flag << "Elite Pen preferences QA";
    }

    PreferencesStore store;
    check(store.portable(), "portable.flag selects portable preferences");
    check(std::filesystem::path(store.path()).parent_path() == data,
          "portable settings stay beside the executable");
    const Preferences fresh = store.load();
    const auto board_hand = static_cast<std::size_t>(HotkeyAction::BoardHand);
    const auto board_pen = static_cast<std::size_t>(HotkeyAction::BoardPen);
    check(hotkey_binding_available(kDefaultHotkeys, board_hand, {0, VK_F13}), "board supports macropad function keys");
    check(!hotkey_binding_available(kDefaultHotkeys, board_hand, {0, 'P'}), "duplicate board key rejected");
    check(hotkey_binding_available(kDefaultHotkeys, board_pen, {0, 'P'}), "board and zoom may share exclusive context keys");
    check(!hotkey_binding_available(kDefaultHotkeys, board_hand, {MOD_CONTROL | MOD_SHIFT, 'M'}), "board cannot steal focus zoom");
    check(!hotkey_binding_available(kDefaultHotkeys, board_hand, {MOD_CONTROL, 'S'}), "board cannot steal save");
    check(!hotkey_binding_available(kDefaultHotkeys, static_cast<std::size_t>(HotkeyAction::Pen), {0, VK_F11}), "global cannot steal board fullscreen");
    check(!hotkey_binding_available(kDefaultHotkeys, static_cast<std::size_t>(HotkeyAction::Pen), {MOD_CONTROL, 'Z'}), "global cannot steal board undo");
    std::filesystem::create_directories(data);
    {
        std::ofstream existing{std::filesystem::path(store.path())};
        existing << "[ElitePen]\r\nHotkeySchemeVersion=2\r\nHotkeyPen=0,122\r\nHotkeyBoardHand=0,124\r\nHotkeyBoardInkToText=2,83\r\n";
    }
    WritePrivateProfileStringW(nullptr, nullptr, nullptr, store.path().c_str());
    const auto custom = store.load();
    check(custom.hotkeys[static_cast<std::size_t>(HotkeyAction::Pen)] == HotkeyBinding{0, VK_F11} &&
          custom.hotkeys[static_cast<std::size_t>(HotkeyAction::BoardFullscreen)] == HotkeyBinding{}, "new defaults preserve existing global F11");
    check(custom.hotkeys[board_hand] == HotkeyBinding{0, VK_F13}, "board macropad assignment loads");
    check(custom.hotkeys[static_cast<std::size_t>(HotkeyAction::BoardInkToText)] == HotkeyBinding{}, "reserved saved board assignment rejected");
    std::filesystem::remove(store.path());

    check(fresh.geometry_size == 1 && !fresh.geometry_pinned &&
          !fresh.geometry_visible && !fresh.has_geometry_position,
          "figures start at 100 percent as an optional transient panel");
    check(kHotkeyActionCount == 93 && kGlobalHotkeyActionCount == 75,
          "eight board actions and ten zoom actions are contextual; global IDs remain stable");
    check(fresh.hotkeys[static_cast<std::size_t>(HotkeyAction::BoardOpen)] == HotkeyBinding{},
          "board shortcut starts unassigned to preserve existing combinations");
    check(fresh.emoji_size == 1 && !fresh.emoji_pinned && !fresh.emoji_visible &&
          !fresh.has_emoji_position && fresh.emoji_favorites == kDefaultEmojiFavorites,
          "emoji panel starts optional at 100 percent with eight useful defaults");
    for (std::size_t index = static_cast<std::size_t>(HotkeyAction::EmojiPanel);
         index < static_cast<std::size_t>(HotkeyAction::FocusToggle); ++index)
        check(fresh.hotkeys[index] == HotkeyBinding{}, "emoji shortcuts start unassigned");
    for (auto action : {HotkeyAction::Cross, HotkeyAction::Checkmark,
                        HotkeyAction::Warning, HotkeyAction::Prohibition,
                        HotkeyAction::Triangle, HotkeyAction::Square,
                        HotkeyAction::Heptagon, HotkeyAction::Octagon,
                        HotkeyAction::CurvedArrowDown}) {
        check(fresh.hotkeys[static_cast<std::size_t>(action)] == HotkeyBinding{},
              "figures do not occupy a new global shortcut until assigned");
    }
    check(fresh.theme == AppTheme::Light,
          "fresh installations start with the light appearance");
    check(fresh.hotkeys[static_cast<std::size_t>(HotkeyAction::ZoomEdit)] ==
              HotkeyBinding{0, 'E'},
          "zoom edit ships with the contextual E shortcut");
    check(fresh.hotkeys[static_cast<std::size_t>(HotkeyAction::Pentagon)] ==
              HotkeyBinding{} &&
          fresh.hotkeys[static_cast<std::size_t>(HotkeyAction::Hexagon)] ==
              HotkeyBinding{},
          "polygon tools ship without preassigned shortcuts");
    check(fresh.zoom_lens_diameter == 520,
          "lens mode starts with the standard circular diameter");

    std::filesystem::create_directories(data, error);
    {
        std::ofstream legacy(std::filesystem::path(store.path()),
                             std::ios::binary | std::ios::trunc);
        legacy << "[ElitePen]\r\n"
               << "HotkeyInteract=6,80\r\n"
               << "HotkeyVisibility=6,72\r\n"
               << "HotkeyWhiteboard=3,88\r\n"
               << "HotkeyUndo=6,90\r\n"
               << "HotkeyClear=6,67\r\n"
               << "HotkeyZoom=6,77\r\n"
               << "HotkeyColorPanel=0,0\r\n"
               << "HotkeyPaletteCollapse=0,0\r\n";
    }
    const Preferences migrated = store.load();
    check(migrated.theme == AppTheme::Light,
          "settings without an appearance choice inherit the light default");
    check(migrated.hotkey_scheme_version == kCurrentHotkeySchemeVersion,
          "legacy shortcuts migrate to the current scheme");
    check(migrated.hotkeys[static_cast<std::size_t>(HotkeyAction::Interact)] ==
              HotkeyBinding{MOD_CONTROL | MOD_SHIFT, 'Q'} &&
          migrated.hotkeys[static_cast<std::size_t>(HotkeyAction::Visibility)] ==
              HotkeyBinding{MOD_CONTROL | MOD_SHIFT, 'A'} &&
          migrated.hotkeys[static_cast<std::size_t>(HotkeyAction::Undo)] ==
              HotkeyBinding{MOD_CONTROL | MOD_ALT, 'Z'} &&
          migrated.hotkeys[static_cast<std::size_t>(HotkeyAction::Clear)] ==
              HotkeyBinding{MOD_CONTROL | MOD_SHIFT, 'E'} &&
          migrated.hotkeys[static_cast<std::size_t>(HotkeyAction::Zoom)] ==
              HotkeyBinding{MOD_CONTROL | MOD_SHIFT, 'Z'},
          "legacy primary shortcuts receive the new defaults");
    check(migrated.hotkeys[static_cast<std::size_t>(HotkeyAction::ColorPanel)] ==
              HotkeyBinding{MOD_CONTROL | MOD_SHIFT, '7'} &&
          migrated.hotkeys[static_cast<std::size_t>(HotkeyAction::PaletteCollapse)] ==
              HotkeyBinding{MOD_CONTROL | MOD_SHIFT, 'D'} &&
          migrated.hotkeys[static_cast<std::size_t>(HotkeyAction::ColorBlack)] ==
              HotkeyBinding{MOD_CONTROL | MOD_SHIFT, '1'},
          "legacy settings gain palette and direct color shortcuts");
    check(migrated.hotkeys[static_cast<std::size_t>(HotkeyAction::Whiteboard)] ==
              HotkeyBinding{MOD_CONTROL | MOD_ALT, 'X'},
          "migration preserves genuinely customized shortcuts");
    check(migrated.hotkeys[static_cast<std::size_t>(HotkeyAction::ZoomEdit)] ==
              HotkeyBinding{0, 'E'},
          "legacy settings gain editable zoom without shifting saved actions");

    {
        std::ofstream previous(std::filesystem::path(store.path()),
                               std::ios::binary | std::ios::trunc);
        previous << "[ElitePen]\r\nHotkeySchemeVersion=2\r\n"
                    "HotkeyPentagon=3,119\r\nHotkeyHexagon=6,120\r\n"
                    "HotkeyZoomFreeze=1,80\r\nHotkeyZoomEdit=1,69\r\n";
    }
    const Preferences previous_version = store.load();
    check(previous_version.hotkeys[static_cast<std::size_t>(HotkeyAction::Pentagon)] ==
              HotkeyBinding{3, 119} &&
          previous_version.hotkeys[static_cast<std::size_t>(HotkeyAction::Hexagon)] ==
              HotkeyBinding{6, 120} &&
          previous_version.hotkeys[static_cast<std::size_t>(HotkeyAction::ZoomFreeze)] ==
              HotkeyBinding{MOD_ALT, 'P'} &&
          previous_version.hotkeys[static_cast<std::size_t>(HotkeyAction::ZoomEdit)] ==
              HotkeyBinding{MOD_ALT, 'E'},
          "adding symbols preserves existing polygon and contextual zoom keys by name");
    check(previous_version.hotkeys[static_cast<std::size_t>(HotkeyAction::Cross)] ==
              HotkeyBinding{}, "old settings gain symbols without overwriting user bindings");

    Preferences expected;
    expected.theme = AppTheme::Light;
    expected.control_mode = ControlMode::Linear;
    expected.confirm_clear = true;
    expected.exclude_palette_from_capture = false;
    expected.has_palette_position = true;
    expected.palette_x = -420;
    expected.palette_y = 73;
    expected.palette_size = 3;
    expected.palette_collapsed = true;
    expected.geometry_size = 5;
    expected.geometry_pinned = true;
    expected.geometry_visible = true;
    expected.has_geometry_position = true;
    expected.geometry_x = -2880;
    expected.geometry_y = 260;
    expected.emoji_size = 5;
    expected.emoji_pinned = true;
    expected.emoji_visible = true;
    expected.has_emoji_position = true;
    expected.emoji_x = -440;
    expected.emoji_y = -1040;
    expected.selected_emoji = 71;
    expected.emoji_favorites = {71, 24, -1, 49, 13, 5, 1, 0};
    for (std::size_t slot = 0; slot < kEmojiFavoriteCount; ++slot)
        expected.hotkeys[static_cast<std::size_t>(HotkeyAction::EmojiFavorite1) + slot] =
            {0, VK_F17 + static_cast<UINT>(slot)};
    expected.zoom_factor = 6.0F;
    expected.zoom_view = 2;
    expected.zoom_lens_diameter = 760;
    expected.zoom_invert = true;
    expected.thickness = 100.0F; // The maximum rotary size must survive restart and JSON transfer.
    expected.color = kPurple;
    expected.hotkeys[static_cast<std::size_t>(HotkeyAction::Interact)] =
        {MOD_CONTROL | MOD_ALT, 'D'};
    expected.hotkeys[static_cast<std::size_t>(HotkeyAction::Zoom)] =
        {MOD_WIN | MOD_SHIFT, VK_F8};
    expected.hotkeys[static_cast<std::size_t>(HotkeyAction::Pen)] =
        {MOD_CONTROL | MOD_ALT, 'K'};
    expected.hotkeys[static_cast<std::size_t>(HotkeyAction::Settings)] =
        {MOD_CONTROL | MOD_SHIFT, 'S'};
    expected.hotkeys[static_cast<std::size_t>(HotkeyAction::ZoomFreeze)] =
        {MOD_ALT, 'P'};
    expected.hotkeys[static_cast<std::size_t>(HotkeyAction::ZoomIn)] = {};
    expected.hotkeys[static_cast<std::size_t>(HotkeyAction::ZoomEdit)] =
        {MOD_ALT, 'E'};
    expected.hotkeys[static_cast<std::size_t>(HotkeyAction::Octagon)] = {0, VK_F20};
    expected.hotkeys[static_cast<std::size_t>(HotkeyAction::BoardOpen)] =
        {MOD_CONTROL | MOD_ALT, VK_F10};
    for (std::size_t offset = 0; offset < 4; ++offset) {
        expected.hotkeys[static_cast<std::size_t>(HotkeyAction::Cross) + offset] =
            {0, VK_F13 + static_cast<UINT>(offset)};
    }

    check(store.save(expected), "preferences save atomically");
    const Preferences actual = store.load();
    check(actual.hotkeys[static_cast<std::size_t>(HotkeyAction::FocusToggle)] ==
          HotkeyBinding{MOD_CONTROL | MOD_SHIFT, 'M'} && actual.focus_duration_ms == 280,
          "focus defaults to Ctrl Shift M and a short smooth transition");
    check(actual.theme == expected.theme, "appearance theme round trip");
    check(actual.emoji_size == 5 && actual.emoji_pinned && actual.emoji_visible &&
          actual.has_emoji_position && actual.emoji_x == -440 && actual.emoji_y == -1040 &&
          actual.selected_emoji == 71 && actual.emoji_favorites == expected.emoji_favorites,
          "emoji panel, selection, empty slots and all favorite IDs survive restart");
    check(actual.control_mode == expected.control_mode,
          "control presentation mode round trip");
    check(actual.confirm_clear == expected.confirm_clear, "boolean preference round trip");
    check(actual.has_palette_position && actual.palette_x == expected.palette_x &&
          actual.palette_y == expected.palette_y, "negative monitor coordinates round trip");
    check(actual.palette_size == expected.palette_size && actual.palette_collapsed,
          "palette size and hibernation round trip");
    check(actual.geometry_size == 5 && actual.geometry_pinned && actual.geometry_visible &&
          actual.has_geometry_position && actual.geometry_x == -2880 && actual.geometry_y == 260,
          "pinned figures retain an independent size and negative monitor position");
    check(actual.zoom_factor == expected.zoom_factor && actual.zoom_view == expected.zoom_view &&
          actual.zoom_lens_diameter == expected.zoom_lens_diameter && actual.zoom_invert,
          "zoom preferences round trip");
    check(actual.thickness == expected.thickness && actual.color == expected.color,
          "drawing preferences round trip");
    check(actual.hotkeys == expected.hotkeys, "custom hotkeys round trip");
    check(!std::filesystem::exists(std::filesystem::path(store.path()).wstring() + L".tmp"),
          "atomic temporary file is removed after save");

    const std::array<int, 6> palette_widths{139, 174, 218, 261, 348, 522};
    const std::array<int, 6> palette_heights{134, 168, 210, 252, 336, 504};
    for (std::size_t index = 0; index < kPaletteScales.size(); ++index) {
        expected.palette_size = static_cast<int>(index);
        check(store.save(expected), "each control size saves successfully");
        check(store.load().palette_size == expected.palette_size,
              "all six size indices survive restart without changing legacy indices");
        check(control_pixel_width(ControlMode::Palette, kPaletteScales[index], false) ==
                  palette_widths[index] &&
              control_pixel_height(ControlMode::Palette, kPaletteScales[index], false) ==
                  palette_heights[index],
              "palette dimensions preserve standard-relative percentages");
    }
    check(control_pixel_width(ControlMode::Linear, kPaletteScales[4], false) == 91 &&
          control_pixel_height(ControlMode::Linear, kPaletteScales[4], false) == 811 &&
          control_pixel_width(ControlMode::Linear, kPaletteScales[5], false) == 137 &&
          control_pixel_height(ControlMode::Linear, kPaletteScales[5], false) == 1217,
          "extra large and giant scale the linear presentation too");
    check(control_pixel_width(ControlMode::Palette, kPaletteScales[5], true) == 157 &&
          control_pixel_height(ControlMode::Palette, kPaletteScales[5], true) == 151 &&
          control_pixel_height(ControlMode::Linear, kPaletteScales[5], true) == 148,
          "giant controls keep their scaled collapsed dimensions");
    const RECT negative_monitor{-1280, -720, 0, 0};
    const POINT giant_position = control_position_in_work_area(
        {-30, -30}, negative_monitor, 137, 1217);
    check(giant_position.x == -137 && giant_position.y == -720,
          "an oversized bar keeps its origin reachable on negative-coordinate monitors");
    const POINT oversized_position = control_position_in_work_area(
        {900, 600}, {0, 0, 320, 240}, 522, 504);
    check(oversized_position.x == 0 && oversized_position.y == 0,
          "oversized controls never use inverted position bounds");

    expected.palette_size = 99;
    check(store.save(expected) && store.load().palette_size == 5,
          "unknown future sizes clamp to the largest supported size");

    const std::array<LONG, 6> figure_widths{293, 366, 458, 549, 732, 1098};
    const std::array<LONG, 6> figure_heights{234, 292, 365, 438, 584, 876};
    expected.palette_size = 3;
    for (std::size_t index = 0; index < kGeometryPanelScales.size(); ++index) {
        expected.geometry_size = static_cast<int>(index);
        check(store.save(expected) && store.load().geometry_size == static_cast<int>(index) &&
              store.load().palette_size == 3,
              "each figures size persists independently of the painter palette");
        const auto size = geometry_panel_pixel_size(static_cast<int>(index));
        check(size.cx == figure_widths[index] && size.cy == figure_heights[index],
              "all six figures sizes scale the entire panel");
        const float scale = kGeometryPanelScales[index];
        const auto point = geometry_panel_logical_point(
            {static_cast<LONG>(std::lround(260 * scale)),
             static_cast<LONG>(std::lround(22 * scale))}, static_cast<int>(index));
        check(point_in_rect(point, kGeometryPinBounds),
              "scaled pin hit testing uses the same logical layout as rendering");
    }
    expected.geometry_size = 99;
    check(store.save(expected) && store.load().geometry_size == 5,
          "unknown future figures sizes clamp to giant");
    expected.geometry_size = -1;
    check(store.save(expected) && store.load().geometry_size == 0,
          "negative figures sizes clamp to compact");

    for (int index = 0; index < 6; ++index) {
        const auto size = emoji_panel_pixel_size(index);
        const float scale = geometry_panel_scale(index);
        check(size.cx == figure_widths[static_cast<std::size_t>(index)] &&
              size.cy == std::lround(kEmojiPanelDesignHeight * scale),
              "emoji dimensions scale all controls through 300 percent");
        for (std::size_t cell = 0; cell < kEmojisPerPage; ++cell) {
            const auto bounds = emoji_catalog_bounds(cell);
            const POINT pixel{static_cast<LONG>((bounds.left + 26) * scale),
                              static_cast<LONG>((bounds.top + 18) * scale)};
            check(point_in_rect(geometry_panel_logical_point(pixel, index), bounds),
                  "catalog cells remain selectable at every panel size");
        }
    }
    expected.emoji_size = 99;
    expected.selected_emoji = 999;
    expected.emoji_favorites = {-2, 999, -1, 24, 71, 0, 1, 2};
    check(store.save(expected), "malformed emoji settings fixture saves");
    const auto sanitized = store.load();
    check(sanitized.emoji_size == 5 && sanitized.selected_emoji == 0 &&
          sanitized.emoji_favorites[0] == kDefaultEmojiFavorites[0] &&
          sanitized.emoji_favorites[1] == kDefaultEmojiFavorites[1] &&
          sanitized.emoji_favorites[2] == -1 && sanitized.emoji_favorites[4] == 71,
          "invalid IDs recover individually without damaging valid or empty favorites");

    Preferences focus;
    focus.focus_duration_ms = 420;
    focus.focus_isolation = false;
    focus.focus_masks_visible = false;
    focus.focus_last.area = {-1600, -800, -1000, -400};
    focus.focus_last.masks[0] = {-1500, -700, -1450, -650};
    focus.focus_last.mask_count = 1;
    for (std::size_t slot = 0; slot < kFocusZoneCount; ++slot) focus.focus_zones[slot] = focus.focus_last;
    check(store.save(focus), "focus scenes save");
    const auto focus_saved = store.load();
    check(focus_saved.focus_duration_ms == 420 && !focus_saved.focus_isolation &&
          !focus_saved.focus_masks_visible && focus_saved.focus_zones[7].area.left == -1600 &&
          focus_saved.focus_zones[7].mask_count == 1 && focus_saved.focus_zones[7].masks[0].left == -1500,
          "eight zones preserve their masks, independent settings and negative coordinates");
    {
        std::ofstream malformed(std::filesystem::path(store.path()), std::ios::binary | std::ios::trunc);
        malformed << "[ElitePen]\r\nHotkeySchemeVersion=2\r\nHotkeyPen=6,77\r\n"
            "FocusDurationMs=9999\r\nFocusLastArea=1,2,-5,9\r\n"
            "FocusZone1Area=-500,-400,600,300\r\nFocusZone1MaskCount=999\r\n"
            "FocusZone1Mask1=-400,-300,80,80\r\nFocusZone1Mask2=0,0,0,0\r\n";
    }
    const auto sanitized_focus = store.load();
    check(sanitized_focus.focus_duration_ms == 600 && !valid_focus_rect(sanitized_focus.focus_last.area) &&
          sanitized_focus.focus_zones[0].mask_count == 1 &&
          sanitized_focus.hotkeys[static_cast<std::size_t>(HotkeyAction::FocusToggle)] == HotkeyBinding{} &&
          sanitized_focus.hotkeys[static_cast<std::size_t>(HotkeyAction::Pen)] == HotkeyBinding{6, 'M'},
          "invalid focus values sanitize and a new shortcut never takes an existing custom binding");

    Preferences portable;
    portable.custom_colors = {{18, 52, 86, 255}, {255, 128, 0, 255}};
    portable.board_font = L"Fuente ñ 漢字";
    portable.board_text_size = 48;
    portable.board_auto_text = true;
    portable.focus_zones[7] = focus.focus_last;
    portable.hotkeys[board_hand] = {0, VK_F13};
    check(store.save(portable), "custom palette and Unicode font persist");
    const auto persisted = store.load();
    check(persisted.custom_colors == portable.custom_colors && persisted.board_font == portable.board_font &&
          persisted.board_text_size == 48 && persisted.board_auto_text, "colors and font survive a new preferences load");
    const auto json_path = (data / L"settings.json").wstring();
    std::wstring transfer_error;
    check(store.export_json(json_path, portable, transfer_error), "all preferences export as JSON");
    Preferences imported;
    check(store.read_json(json_path, imported, transfer_error), "exported JSON imports including focus masks");
    check(imported.custom_colors == portable.custom_colors && imported.board_font == portable.board_font &&
          imported.hotkeys == portable.hotkeys && imported.focus_zones[7].mask_count == 1 && imported.board_auto_text,
          "full round trip preserves palette, fonts, shortcuts, and saved zones");
    const auto corrupt = [&](const std::string& payload) {
        std::ofstream out{std::filesystem::path(json_path), std::ios::binary | std::ios::trunc}; out << payload;
    };
    for (const std::string payload : {
        "{}", "{\"format\":\"OtherApp\",\"version\":1,\"settings\":{\"Theme\":\"1\"}}",
        "{\"format\":\"ElitePen.Settings\",\"version\":2,\"settings\":{\"Theme\":\"1\"}}",
        "{\"format\":\"ElitePen.Settings\",\"version\":1,\"settings\":{\"Theme\":\"9\"}}",
        "{\"format\":\"ElitePen.Settings\",\"version\":1,\"settings\":{\"Theme\":\"1\",\"Theme\":\"0\"}}",
        "{\"format\":\"ElitePen.Settings\",\"version\":1,\"settings\":{\"BoardFont\":\"x\\nTheme=0\"}}",
        "{\"format\":\"ElitePen.Settings\",\"version\":1,\"settings\":{\"RunCommand\":\"anything\"}}",
        "{\"format\":\"ElitePen.Settings\",\"version\":1,\"settings\":{\"ZoomFactor\":\"nan\"}}"}) {
        corrupt(payload);
        imported.board_font = L"unchanged";
        check(!store.read_json(json_path, imported, transfer_error) && imported.board_font == L"unchanged",
              "malformed, foreign, duplicate, unsupported, injected and invalid values never change the candidate");
        check(store.load().custom_colors == portable.custom_colors && store.load().board_font == portable.board_font,
              "rejected import leaves the installed preferences untouched");
    }
    corrupt(std::string(65537, 'x'));
    check(!store.read_json(json_path, imported, transfer_error), "oversized configuration is rejected");
    koolertron_tests(data);
    if (failures == 0) std::cout << "Elite Pen preferences: all tests passed\n";
    return failures == 0 ? 0 : 1;
}
