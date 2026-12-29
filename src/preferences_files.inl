// Included in preferences.cpp: loading, saving and the shortcut log.
namespace {
enum class FileState { Missing, Ready, Unreadable };

// A locked or damaged file is not a new installation: it must never be mistaken
// for one, because the next save would replace the user's settings with defaults.
FileState read_file(const std::wstring& path, const char* section, std::string& content) {
    for (int attempt = 0; attempt < 10; ++attempt) {
        if (attempt) Sleep(50);
        if (GetFileAttributesW(path.c_str()) == INVALID_FILE_ATTRIBUTES) {
            const DWORD error = GetLastError();
            if (error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND) return FileState::Missing;
            continue;
        }
        std::ifstream input{std::filesystem::path(path), std::ios::binary};
        if (!input) continue;
        content.assign(std::istreambuf_iterator<char>(input), {});
        if (input.bad()) continue;
        auto plain = content;  // Windows also accepts this file saved as UTF-16.
        std::erase(plain, '\0');
        return plain.find(section) == std::string::npos ? FileState::Unreadable : FileState::Ready;
    }
    return FileState::Unreadable;
}

std::string shortcut_changes(const std::string& before, const std::string& after) {
    const auto previous = settings_map(before), next = settings_map(after);
    std::string result;
    for (const char* name : kHotkeyKeys) {
        const auto old_value = previous.find(name), new_value = next.find(name);
        if (old_value == previous.end() || new_value == next.end()) continue;
        const auto old_binding = hotkey_from(old_value->second);
        if (!old_binding || !old_binding->virtual_key || new_value->second != "0,0") continue;
        result += (result.empty() ? "" : "; ") + std::string(name) + ' ' + old_value->second + " -> 0,0";
    }
    return result;
}
}  // namespace

std::wstring PreferencesStore::profile_path() const {
    return (std::filesystem::path(path_).parent_path() / L"koolertron-profile.ini").wstring();
}

std::wstring PreferencesStore::log_path() const {
    return (std::filesystem::path(path_).parent_path() / L"hotkeys.log").wstring();
}

void PreferencesStore::log_hotkeys(std::string_view operation, const std::string& detail) const {
    constexpr std::uintmax_t kLogLimit = 128 * 1024;
    const std::filesystem::path target(log_path());
    std::error_code error;
    if (const auto size = std::filesystem::file_size(target, error); !error && size > kLogLimit)
        MoveFileExW(target.c_str(), (target.wstring() + L".old").c_str(), MOVEFILE_REPLACE_EXISTING);
    SYSTEMTIME now{};
    GetLocalTime(&now);
    char date[32]{};
    std::snprintf(date, sizeof(date), "%04u-%02u-%02u %02u:%02u:%02u", now.wYear, now.wMonth,
                  now.wDay, now.wHour, now.wMinute, now.wSecond);
    // The folder tells an installed copy from a portable or a test one.
    const auto folder = std::filesystem::path(executable_directory()).filename().u8string();
    std::ofstream log(target, std::ios::binary | std::ios::app);
    log << date << " | " << std::string(folder.begin(), folder.end()) << " pid "
        << GetCurrentProcessId() << " | " << operation << " | " << detail << "\r\n";
}

Preferences PreferencesStore::load(LoadReport* report) const {
    LoadReport ignored;
    auto& outcome = report ? *report : ignored;
    outcome = {};
    std::bitset<kHotkeyActionCount> missing;
    std::string content;
    const auto state = read_file(path_, "[ElitePen]", content);
    outcome.unreadable = hold_ = state == FileState::Unreadable;
    Preferences result;
    if (state == FileState::Ready) result = load_settings(missing);

    std::string profile_content;
    KoolertronProfile profile;
    if (read_file(profile_path(), "[Koolertron]", profile_content) == FileState::Ready)
        read_profile_values(settings_map(profile_content), profile);
    // A lost profile is rebuilt from settings.ini, which mirrors it while it is on.
    if (profile.configured) result.koolertron = profile;
    else outcome.migrated = infer_koolertron_profile(result, missing);

    if (result.koolertron.enabled)
        for (std::size_t slot = 0; slot < kKoolertronMap.size(); ++slot)
            if (result.hotkeys[koolertron_action(slot)] != result.koolertron.keys[slot])
                outcome.recovered.push_back(slot);
    result.koolertron.inferred = false;
    apply_koolertron_profile(result);
    return result;
}

bool PreferencesStore::save(const Preferences& preferences, std::string_view operation) const {
    if (hold_) {
        if (GetFileAttributesW(path_.c_str()) != INVALID_FILE_ATTRIBUTES &&
            !CopyFileW(path_.c_str(), (path_ + L".unreadable").c_str(), FALSE)) return false;
        hold_ = false;
        log_hotkeys(operation, "settings.ini no se pudo leer al iniciar; copia en settings.ini.unreadable");
    }
    std::string before;
    read_file(path_, "[ElitePen]", before);
    const auto content = preferences_ini(preferences);
    if (!write_settings_atomic(path_, content)) return false;
    if (const auto emptied = shortcut_changes(before, content); !emptied.empty())
        log_hotkeys(operation, emptied);

    if (!preferences.koolertron.configured) return true;
    std::string profile = "[Koolertron]\r\n", saved;
    for (const auto& [key, value] : profile_values(preferences.koolertron))
        profile += key + '=' + value + "\r\n";
    read_file(profile_path(), "[Koolertron]", saved);
    return saved == profile || write_settings_atomic(profile_path(), profile);
}
