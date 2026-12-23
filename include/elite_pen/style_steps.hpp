#pragma once

#include "elite_pen/core.hpp"
#include <span>

namespace elite_pen {

// Relative encoders have no physical end stop. Keep both selections bounded;
// the existing panel remains the source of feedback for the selected style.
inline constexpr std::array<float, 10> kRotaryThicknessSteps{
    2, 4, 8, 16, 24, 32, 48, 64, 80, 100};
inline constexpr std::array<Color, 8> kRotaryColors{
    kBlack, {255, 255, 255, 255}, kYellow, kBlue, kRed, kGreen,
    kPurple, {249, 115, 22, 255}};

enum class StyleWheel { None, Thickness, Color };

constexpr StyleWheel style_wheel(bool control, bool shift, bool alt, bool meta = false) noexcept {
    if (!control || meta) return StyleWheel::None;
    if (shift && !alt) return StyleWheel::Thickness;
    if (alt && !shift) return StyleWheel::Color;
    return StyleWheel::None;
}

inline float step_thickness(float current, int direction) noexcept {
    if (!std::isfinite(current)) current = kRotaryThicknessSteps.front();
    if (direction > 0) {
        const auto next = std::upper_bound(kRotaryThicknessSteps.begin(),
                                           kRotaryThicknessSteps.end(), current + .001F);
        return next == kRotaryThicknessSteps.end() ? kRotaryThicknessSteps.back() : *next;
    }
    if (direction < 0) {
        const auto next = std::lower_bound(kRotaryThicknessSteps.begin(),
                                           kRotaryThicknessSteps.end(), current - .001F);
        return next == kRotaryThicknessSteps.begin() ? kRotaryThicknessSteps.front() : *(next - 1);
    }
    return current;
}

inline Color step_color(Color current, std::span<const Color> custom, int direction) {
    if (!direction) return current;
    std::vector<Color> colors(kRotaryColors.begin(), kRotaryColors.end());
    colors.reserve(colors.size() + custom.size());
    for (const auto color : custom)
        if (std::find(colors.begin(), colors.end(), color) == colors.end()) colors.push_back(color);
    const auto found = std::find(colors.begin(), colors.end(), current);
    if (found == colors.end()) return direction > 0 ? colors.front() : colors.back();
    if (direction > 0) return found + 1 == colors.end() ? colors.back() : *(found + 1);
    return found == colors.begin() ? colors.front() : *(found - 1);
}

} // namespace elite_pen
