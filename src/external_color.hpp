#pragma once

#include "elite_pen/core.hpp"
#include "koolertron_rgb.hpp"
#include <windows.h>
#include <shlobj.h>
#include <filesystem>
#include <fstream>
#include <optional>
#include <string>

namespace elite_pen::win {
// Explicitly opt-in, local-only color feed. No drawings, text, or hotkeys exported.
inline void publish_external_color(Color color, const char* source) noexcept {
    try {
        static const auto directory = [] {
            wchar_t folder[MAX_PATH]{};
            if (FAILED(SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr,
                                       SHGFP_TYPE_CURRENT, folder))) return std::filesystem::path{};
            return std::filesystem::path(folder) / L"Power Elite Studio" / L"Elite Pen";
        }();
        if (directory.empty()) return;
        std::error_code error;
        if (!std::filesystem::exists(directory / L"external-color.enabled", error)) return;
        kool_rgb::bridge().update(color, directory);
        static std::optional<Color> previous;
        static std::string previous_source;
        if (previous && *previous == color && previous_source == source) return;
        const auto temp = directory / L"external-color.tmp";
        const auto target = directory / L"external-color.json";
        {
            std::ofstream out(temp, std::ios::binary | std::ios::trunc);
            if (!out) return;
            out << "{\"version\":1,\"pid\":" << GetCurrentProcessId()
                << ",\"source\":\"" << source << "\",\"rgb\":["
                << static_cast<int>(color.r) << ',' << static_cast<int>(color.g)
                << ',' << static_cast<int>(color.b) << "]}";
            out.close();
            if (!out) return;
        }
        if (MoveFileExW(temp.c_str(), target.c_str(), MOVEFILE_REPLACE_EXISTING)) {
            previous = color;
            previous_source = source;
        }
    } catch (...) { /* External accessories must never interrupt drawing. */ }
}
} // namespace elite_pen::win
