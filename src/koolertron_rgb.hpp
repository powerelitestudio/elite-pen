#pragma once

#include "elite_pen/core.hpp"
#include <windows.h>
#include <hidsdi.h>
#include <hidpi.h>
#include <setupapi.h>
#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <filesystem>
#include <fstream>
#include <mutex>
#include <optional>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>

namespace elite_pen::win::kool_rgb {
using Frame = std::array<unsigned char, 64>;
using Light = std::array<unsigned char, 11>;
using Colors = std::array<unsigned char, 75>;

// Deliberately closed command surface: no keymap/macro/profile/firmware writes.
inline bool permitted(unsigned char command) noexcept {
    return command == 5 || command == 10 || command == 11 ||
           command == 18 || command == 19;
}
inline Color led_color(Color ink) noexcept {
    if (ink == kBlack || (ink.r == 0 && ink.g == 0 && ink.b == 0))
        return {0, 0, 0, 255};
    // Screen RGB values encode perceived brightness; raw PWM mixes looked washed
    // out on this unit. Apply a 2.2 channel curve while keeping peak brightness.
    const auto peak = std::max({ink.r, ink.g, ink.b});
    auto channel = [peak](unsigned char value) -> unsigned char {
        if (!value || !peak) return 0;
        const auto corrected = std::lround(std::pow(static_cast<double>(value) / peak, 2.2) * peak);
        return static_cast<unsigned char>(std::clamp(corrected, 1L, 255L));
    };
    return {channel(ink.r), channel(ink.g), channel(ink.b), 255};
}

class Device {
    HANDLE handle_{INVALID_HANDLE_VALUE};
    bool transfer(bool write, std::array<unsigned char, 65>& bytes) {
        OVERLAPPED operation{};
        operation.hEvent = CreateEventW(nullptr, TRUE, FALSE, nullptr);
        if (!operation.hEvent) return false;
        DWORD transferred{};
        BOOL ok = write ? WriteFile(handle_, bytes.data(), 65, &transferred, &operation)
                        : ReadFile(handle_, bytes.data(), 65, &transferred, &operation);
        if (!ok && GetLastError() == ERROR_IO_PENDING) {
            if (WaitForSingleObject(operation.hEvent, 700) != WAIT_OBJECT_0) {
                CancelIoEx(handle_, &operation);
                GetOverlappedResult(handle_, &operation, &transferred, TRUE);
                CloseHandle(operation.hEvent);
                return false;
            }
            ok = GetOverlappedResult(handle_, &operation, &transferred, FALSE);
        }
        CloseHandle(operation.hEvent);
        return ok && transferred == 65;
    }
public:
    Device() = default;
    Device(const Device&) = delete;
    ~Device() { close(); }
    void close() noexcept {
        if (handle_ != INVALID_HANDLE_VALUE) CloseHandle(handle_);
        handle_ = INVALID_HANDLE_VALUE;
    }
    bool open() {
        close();
        GUID guid{}; HidD_GetHidGuid(&guid);
        const HDEVINFO info = SetupDiGetClassDevsW(&guid, nullptr, nullptr,
                                                   DIGCF_PRESENT | DIGCF_DEVICEINTERFACE);
        if (info == INVALID_HANDLE_VALUE) return false;
        std::wstring selected;
        unsigned matches{};
        for (DWORD index = 0; index < 300; ++index) {
            SP_DEVICE_INTERFACE_DATA item{}; item.cbSize = sizeof(item);
            if (!SetupDiEnumDeviceInterfaces(info, nullptr, &guid, index, &item)) break;
            DWORD required{};
            SetupDiGetDeviceInterfaceDetailW(info, &item, nullptr, 0, &required, nullptr);
            if (required < sizeof(SP_DEVICE_INTERFACE_DETAIL_DATA_W)) continue;
            std::vector<unsigned char> memory(required);
            auto* detail = reinterpret_cast<SP_DEVICE_INTERFACE_DETAIL_DATA_W*>(memory.data());
            detail->cbSize = sizeof(*detail);
            if (!SetupDiGetDeviceInterfaceDetailW(info, &item, detail, required, nullptr, nullptr)) continue;
            const std::wstring path(detail->DevicePath);
            if (path.find(L"vid_0816&pid_2475") == std::wstring::npos) continue;
            const auto probe = CreateFileW(path.c_str(), 0, FILE_SHARE_READ | FILE_SHARE_WRITE,
                                           nullptr, OPEN_EXISTING, 0, nullptr);
            if (probe == INVALID_HANDLE_VALUE) continue;
            HIDD_ATTRIBUTES attributes{}; attributes.Size = sizeof(attributes);
            PHIDP_PREPARSED_DATA preparsed{}; HIDP_CAPS caps{};
            if (HidD_GetAttributes(probe, &attributes) &&
                HidD_GetPreparsedData(probe, &preparsed)) {
                const auto status = HidP_GetCaps(preparsed, &caps);
                HidD_FreePreparsedData(preparsed);
                if (status == HIDP_STATUS_SUCCESS && attributes.VendorID == 0x0816 &&
                    attributes.ProductID == 0x2475 && caps.UsagePage == 0xff00 &&
                    caps.Usage == 2 && caps.InputReportByteLength == 65 &&
                    caps.OutputReportByteLength == 65) {
                    selected = path; ++matches;
                }
            }
            CloseHandle(probe);
        }
        SetupDiDestroyDeviceInfoList(info);
        if (matches != 1) return false;
        handle_ = CreateFileW(selected.c_str(), GENERIC_READ | GENERIC_WRITE,
                             FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING,
                             FILE_FLAG_OVERLAPPED, nullptr);
        return handle_ != INVALID_HANDLE_VALUE;
    }
    Frame request(unsigned char command, const std::vector<unsigned char>& args = {}) {
        if (!permitted(command) || args.size() > 62) throw std::runtime_error("Command refused");
        std::array<unsigned char, 65> report{};
        report[1] = 6; report[2] = command;
        std::copy(args.begin(), args.end(), report.begin() + 3);
        if (!transfer(true, report)) throw std::runtime_error("HID write failed");
        for (int tries = 0; tries < 8; ++tries) {
            report.fill(0);
            if (!transfer(false, report)) throw std::runtime_error("HID read failed");
            if (report[1] == 0xaa && report[2] == command) {
                Frame result{}; std::copy(report.begin() + 1, report.end(), result.begin());
                return result;
            }
            if (report[1] != 0xaa || report[2] != 0xfa)
                throw std::runtime_error("Unexpected HID response");
        }
        throw std::runtime_error("Too many HID events");
    }
    unsigned char profile() { return request(5)[16]; }
    Light light() {
        const auto reply = request(10); Light result{};
        std::copy_n(reply.begin() + 5, 11, result.begin()); return result;
    }
    Colors colors() {
        Colors result{};
        for (unsigned off = 0; off < 75; off += 56) {
            const auto reply = request(19, {58, static_cast<unsigned char>(off), 0});
            const auto count = std::min(56U, 75U - off);
            std::copy_n(reply.begin() + 8, count, result.begin() + off);
        }
        return result;
    }
    void set_light(const Light& value) {
        std::vector<unsigned char> args{11, 0, 0};
        args.insert(args.end(), value.begin(), value.end()); request(11, args);
    }
    void set_colors(const Colors& value) {
        for (unsigned off = 0; off < 75; off += 56) {
            const auto count = std::min(56U, 75U - off);
            std::vector<unsigned char> args{static_cast<unsigned char>(count + 3),
                                            static_cast<unsigned char>(off), 0, 0, 0, 0};
            args.insert(args.end(), value.begin() + off, value.begin() + off + count);
            request(18, args);
        }
    }
};

class Bridge {
    std::mutex mutex_;
    std::condition_variable wake_;
    std::thread worker_;
    std::atomic<bool> stopping_{false};
    std::optional<Color> desired_;
    std::filesystem::path directory_;
    static Colors table(Color color) noexcept {
        Colors out{};
        for (unsigned i = 0; i < 25; ++i) {
            out[3*i] = color.r; out[3*i+1] = color.g; out[3*i+2] = color.b;
        }
        return out;
    }
    void status(const char* state, std::optional<Color> color = {}) noexcept {
        try {
            const auto temp = directory_ / L"koolertron-rgb-status.tmp";
            const auto path = directory_ / L"koolertron-rgb-status.json";
            std::ofstream out(temp, std::ios::binary | std::ios::trunc);
            out << "{\"version\":1,\"pid\":" << GetCurrentProcessId()
                << ",\"state\":\"" << state << "\"";
            if (color) out << ",\"rgb\":[" << static_cast<int>(color->r) << ','
                           << static_cast<int>(color->g) << ',' << static_cast<int>(color->b) << ']';
            out << '}'; out.close();
            if (out) MoveFileExW(temp.c_str(), path.c_str(), MOVEFILE_REPLACE_EXISTING);
        } catch (...) {}
    }
    // Recovery journal allows restoration after an unexpected application exit.
    void journal(const Light& light, const Colors& colors) {
        const auto temp = directory_ / L"koolertron-rgb-recovery.tmp";
        const auto target = directory_ / L"koolertron-rgb-recovery.bin";
        std::ofstream out(temp, std::ios::binary | std::ios::trunc);
        const char magic[8] = {'E','P','R','G','B','0','0','1'};
        out.write(magic, 8);
        out.write(reinterpret_cast<const char*>(light.data()), 11);
        out.write(reinterpret_cast<const char*>(colors.data()), 75);
        out.close();
        if (!out || !MoveFileExW(temp.c_str(), target.c_str(), MOVEFILE_REPLACE_EXISTING))
            throw std::runtime_error("Cannot preserve original lighting");
    }
    bool load_journal(Light& light, Colors& colors) {
        const auto target = directory_ / L"koolertron-rgb-recovery.bin";
        std::error_code error;
        if (!std::filesystem::exists(target, error)) return false;
        if (std::filesystem::file_size(target, error) != 94 || error)
            throw std::runtime_error("Invalid lighting recovery journal");
        std::ifstream in(target, std::ios::binary);
        std::array<char, 8> magic{}; in.read(magic.data(), 8);
        if (std::string(magic.data(), 8) != "EPRGB001") throw std::runtime_error("Wrong recovery format");
        in.read(reinterpret_cast<char*>(light.data()), 11);
        in.read(reinterpret_cast<char*>(colors.data()), 75);
        if (!in || light[0] != 1 || light[2] > 5) throw std::runtime_error("Invalid original lighting");
        return true;
    }
    void run() noexcept {
        Device device; bool connected = false; bool saved = false;
        Light original_light{}; Colors original_colors{}; std::optional<Color> sent;
        auto retry_at = std::chrono::steady_clock::now();
        auto profile_at = retry_at;
        auto restore = [&] {
            if (connected && saved) {
                device.set_colors(original_colors); device.set_light(original_light);
                if (device.colors() != original_colors || device.light() != original_light)
                    throw std::runtime_error("Lighting restoration not confirmed");
                std::error_code error;
                std::filesystem::remove(directory_ / L"koolertron-rgb-recovery.bin", error);
            }
            connected = false; saved = false; sent.reset(); device.close();
        };
        while (!stopping_) {
            try {
                std::error_code error;
                const bool enabled = std::filesystem::exists(directory_ / L"external-color.enabled", error);
                if (!enabled) {
                    if (connected) { restore(); status("disabled"); }
                } else {
                    const auto now = std::chrono::steady_clock::now();
                    if (!connected && now >= retry_at) {
                        retry_at = now + std::chrono::seconds(2);
                        if (device.open()) {
                            connected = true;
                            if (device.profile() != 0) {
                                connected = false; device.close(); status("other-profile");
                            } else {
                                // Reuse pre-crash originals, never mistake our last color for them.
                                if (!load_journal(original_light, original_colors)) {
                                    original_light = device.light(); original_colors = device.colors();
                                    journal(original_light, original_colors);
                                }
                                saved = true;
                                auto custom = original_light;
                                custom[2] = 5; custom[3] = 4; custom[6] = 0;
                                device.set_light(custom); sent.reset(); profile_at = now;
                                status("connected");
                            }
                        } else status("waiting-device");
                    }
                    if (connected) {
                        if (now >= profile_at) {
                            profile_at = now + std::chrono::seconds(2);
                            if (device.profile() != 0) { restore(); status("other-profile"); }
                        }
                        std::optional<Color> desired;
                        { std::lock_guard lock(mutex_); desired = desired_; }
                        if (connected && desired) {
                            const auto led = led_color(*desired);
                            if (!sent || *sent != led) {
                                const auto values = table(led); device.set_colors(values);
                                if (device.colors() != values) throw std::runtime_error("RGB verification failed");
                                sent = led; status("following", led);
                            }
                        }
                    }
                }
            } catch (...) {
                // If a device disappears, keep the journal for recovery on reconnection.
                try { restore(); } catch (...) { connected = false; saved = false; sent.reset(); device.close(); }
                retry_at = std::chrono::steady_clock::now() + std::chrono::seconds(2);
                status("waiting-device");
            }
            std::unique_lock lock(mutex_);
            wake_.wait_for(lock, std::chrono::milliseconds(150));
        }
        try { restore(); status("stopped-restored"); }
        catch (...) { status("stopped-recovery-pending"); }
    }
public:
    ~Bridge() { stop(); }
    void update(Color color, const std::filesystem::path& directory) noexcept {
        if (stopping_) return;
        try {
            std::lock_guard lock(mutex_); desired_ = color;
            if (!worker_.joinable()) { directory_ = directory; worker_ = std::thread([this] { run(); }); }
            wake_.notify_one();
        } catch (...) {}
    }
    void stop() noexcept {
        stopping_ = true; wake_.notify_all();
        if (worker_.joinable()) worker_.join();
    }
};
inline Bridge& bridge() { static Bridge value; return value; }
} // namespace elite_pen::win::kool_rgb
