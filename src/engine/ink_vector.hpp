#pragma once

#include "elite_pen/board.hpp"

namespace elite_pen {

// What the engine can draw. The id is the name of the action in the shortcuts.
struct InkTool {
    Tool tool{};
    const char *id{};
    const char *label{};
    [[nodiscard]] constexpr bool freehand() const noexcept {
        return tool == Tool::Pen || tool == Tool::Highlighter;
    }
};
[[nodiscard]] std::span<const InkTool> ink_tools() noexcept;
[[nodiscard]] const InkTool *find_ink_tool(std::string_view id) noexcept;

enum class InkPaint : std::uint8_t { Stroke, FlatStroke, Fill };
struct InkPart {
    InkPaint paint{};
    float width{};
    std::string d; // Absolute M, L, C and Z only.
};
struct InkVector {
    std::vector<InkPart> parts;
    float opacity{1};
    RectF bounds{};
};

// The same picture that the windows paint, as paths. The object must be valid.
[[nodiscard]] InkVector ink_vector(const BoardObject &object);

} // namespace elite_pen
