#pragma once

#include "elite_pen/core.hpp"
#include "elite_pen/emoji.hpp"
#include "elite_pen/focus.hpp"

#include <windows.h>

#include <array>
#include <cstdint>
#include <string>
#include <optional>
#include <string_view>
#include <vector>

namespace elite_pen::win {

enum class AppTheme : std::uint8_t {
    Dark = 0,
    Light = 1,
};

enum class ControlMode : std::uint8_t {
    Palette = 0,
    Linear = 1,
};

// Standard is 60% of the original design canvas. Keep the saved indices stable
// and append sizes so existing installed and portable preferences still match.
inline constexpr std::array<float, 6> kPaletteScales{
    0.48F, 0.60F, 0.75F, 0.90F, 1.20F, 1.80F};
inline constexpr std::array<float, 6> kGeometryPanelScales{
    0.8F, 1.0F, 1.25F, 1.5F, 2.0F, 3.0F};
inline constexpr std::array<const wchar_t*, 6> kControlSizeLabels{
    L"Compacta · 80 %", L"Estándar · 100 %", L"Grande · 125 %",
    L"Muy grande · 150 %", L"Extra grande · 200 %", L"Gigante · 300 %"};
static_assert(kPaletteScales.size() == kControlSizeLabels.size() &&
              kGeometryPanelScales.size() == kControlSizeLabels.size());

enum class HotkeyAction : std::uint8_t {
    Interact,
    Visibility,
    Whiteboard,
    Undo,
    Redo,
    Clear,
    Zoom,
    Blackboard,
    Pen,
    Highlighter,
    Eraser,
    Line,
    Rectangle,
    Ellipse,
    Arrow,
    CurvedArrow,
    Text,
    Screenshot,
    ColorPanel,
    GeometryPanel,
    ToolPanel,
    Settings,
    PaletteCollapse,
    ColorBlack,
    ColorYellow,
    ColorBlue,
    ColorRed,
    ColorGreen,
    ColorPurple,
    ColorPanelAlternate,
    Pentagon,
    Hexagon,
    Cross,
    Checkmark,
    Warning,
    Prohibition,
    EmojiPanel,
    EmojiFavorite1,
    EmojiFavorite2,
    EmojiFavorite3,
    EmojiFavorite4,
    EmojiFavorite5,
    EmojiFavorite6,
    EmojiFavorite7,
    EmojiFavorite8,
    FocusToggle,
    FocusSelect,
    FocusMask,
    FocusMasksToggle,
    FocusIsolation,
    FocusOverview,
    FocusNext,
    FocusPrevious,
    FocusRecall1,
    FocusRecall2,
    FocusRecall3,
    FocusRecall4,
    FocusRecall5,
    FocusRecall6,
    FocusRecall7,
    FocusRecall8,
    FocusSave1,
    FocusSave2,
    FocusSave3,
    FocusSave4,
    FocusSave5,
    FocusSave6,
    FocusSave7,
    FocusSave8,
    BoardOpen,
    Triangle,
    Square,
    Heptagon,
    Octagon,
    CurvedArrowDown,
    ZoomFreeze,
    ZoomFullscreen,
    ZoomLens,
    ZoomDocked,
    ZoomCycleView,
    ZoomInvert,
    ZoomOverview,
    ZoomIn,
    ZoomOut,
    ZoomEdit,
    BoardPen, BoardHighlighter, BoardEraser, BoardSelect, BoardHand,
    BoardFullscreen, BoardBackground, BoardInkToText,
    Count
};

struct HotkeyBinding {
    UINT modifiers{};
    UINT virtual_key{};

    constexpr bool operator==(const HotkeyBinding&) const noexcept = default;
};

inline constexpr std::size_t kHotkeyActionCount =
    static_cast<std::size_t>(HotkeyAction::Count);
inline constexpr std::size_t kGlobalHotkeyActionCount =
    static_cast<std::size_t>(HotkeyAction::ZoomFreeze);
inline constexpr std::size_t kBoardHotkeyBegin = static_cast<std::size_t>(HotkeyAction::BoardPen);
constexpr int hotkey_scope(std::size_t index) {
    return index < kGlobalHotkeyActionCount ? 0 : (index < kBoardHotkeyBegin ? 1 : 2);
}
constexpr bool hotkey_scopes_overlap(std::size_t a, std::size_t b) {
    return hotkey_scope(a) == 0 || hotkey_scope(b) == 0 || hotkey_scope(a) == hotkey_scope(b);
}
constexpr bool reserved_board_binding(HotkeyBinding b) {
    if (!b.virtual_key) return false;
    if (b.virtual_key == VK_ESCAPE || b.virtual_key == VK_TAB || b.virtual_key == VK_SPACE) return true;
    if (b.modifiers == 0 && (b.virtual_key == VK_DELETE || b.virtual_key == '0' ||
        b.virtual_key == VK_OEM_PLUS || b.virtual_key == VK_OEM_MINUS)) return true;
    if (b.modifiers == (MOD_CONTROL | MOD_SHIFT)) return b.virtual_key == 'S' || b.virtual_key == 'Z';
    if (b.modifiers == MOD_CONTROL)
        for (auto key : {'S', 'O', 'N', 'V', 'Z', 'Y', 'A', 'D'})
            if (b.virtual_key == static_cast<UINT>(key)) return true;
    return false;
}
inline bool hotkey_binding_available(const std::array<HotkeyBinding, kHotkeyActionCount> &bindings,
                                     std::size_t index, HotkeyBinding binding) {
    if (index >= bindings.size()) return false;
    if (!binding.virtual_key || binding == bindings[index]) return true;
    if ((index >= kBoardHotkeyBegin || index < kGlobalHotkeyActionCount) && reserved_board_binding(binding)) return false;
    for (std::size_t other = 0; other < bindings.size(); ++other)
        if (other != index && hotkey_scopes_overlap(index, other) && bindings[other] == binding) return false;
    return true;
}
inline constexpr int kCurrentHotkeySchemeVersion = 2;

inline constexpr std::array<HotkeyBinding, kHotkeyActionCount> kDefaultHotkeys{{
    {MOD_CONTROL | MOD_SHIFT, 'Q'},
    {MOD_CONTROL | MOD_SHIFT, 'A'},
    {MOD_CONTROL | MOD_SHIFT, 'W'},
    {MOD_CONTROL | MOD_ALT, 'Z'},
    {MOD_CONTROL | MOD_SHIFT, 'Y'},
    {MOD_CONTROL | MOD_SHIFT, 'E'},
    {MOD_CONTROL | MOD_SHIFT, 'Z'},
    {MOD_CONTROL | MOD_SHIFT, 'B'},
    {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0},
    {MOD_CONTROL | MOD_SHIFT, 'T'},
    {0, 0},
    {MOD_CONTROL | MOD_SHIFT, '7'},
    {MOD_CONTROL | MOD_SHIFT, 'G'},
    {0, 0}, {0, 0},
    {MOD_CONTROL | MOD_SHIFT, 'D'},
    {MOD_CONTROL | MOD_SHIFT, '1'},
    {MOD_CONTROL | MOD_SHIFT, '2'},
    {MOD_CONTROL | MOD_SHIFT, '3'},
    {MOD_CONTROL | MOD_SHIFT, '4'},
    {MOD_CONTROL | MOD_SHIFT, '5'},
    {MOD_CONTROL | MOD_SHIFT, '6'},
    {MOD_CONTROL | MOD_SHIFT, VK_OEM_PLUS},
    {0, 0},
    {0, 0},
    {0, 0}, {0, 0}, {0, 0}, {0, 0},
    {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0},
    {0, 0}, {0, 0}, {0, 0}, {0, 0},
    {MOD_CONTROL | MOD_SHIFT, 'M'},
    {MOD_CONTROL | MOD_ALT, 'M'},
    {MOD_CONTROL | MOD_ALT | MOD_SHIFT, 'M'},
    {0, 0}, {0, 0}, {0, 0},
    {MOD_CONTROL | MOD_SHIFT, VK_NEXT},
    {MOD_CONTROL | MOD_SHIFT, VK_PRIOR},
    {MOD_CONTROL | MOD_ALT, VK_F1},
    {MOD_CONTROL | MOD_ALT, VK_F2},
    {MOD_CONTROL | MOD_ALT, VK_F3},
    {MOD_CONTROL | MOD_ALT, VK_F4},
    {MOD_CONTROL | MOD_ALT, VK_F5},
    {MOD_CONTROL | MOD_ALT, VK_F6},
    {MOD_CONTROL | MOD_ALT, VK_F7},
    {MOD_CONTROL | MOD_ALT, VK_F8},
    {MOD_CONTROL | MOD_ALT | MOD_SHIFT, VK_F1},
    {MOD_CONTROL | MOD_ALT | MOD_SHIFT, VK_F2},
    {MOD_CONTROL | MOD_ALT | MOD_SHIFT, VK_F3},
    {MOD_CONTROL | MOD_ALT | MOD_SHIFT, VK_F4},
    {MOD_CONTROL | MOD_ALT | MOD_SHIFT, VK_F5},
    {MOD_CONTROL | MOD_ALT | MOD_SHIFT, VK_F6},
    {MOD_CONTROL | MOD_ALT | MOD_SHIFT, VK_F7},
    {MOD_CONTROL | MOD_ALT | MOD_SHIFT, VK_F8},
    {0, 0}, // Editable whiteboard; assign freely for a macropad.
    {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, // Figures added in 2.20.
    {0, 'P'},
    {0, 'F'},
    {0, 'L'},
    {0, 'D'},
    {0, VK_SPACE},
    {0, 'I'},
    {0, '0'},
    {0, VK_OEM_PLUS},
    {0, VK_OEM_MINUS},
    {0, 'E'},
    {0, 'P'}, {0, 'R'}, {0, 'E'}, {0, 'V'}, {0, 'H'}, {0, VK_F11}, {0, 0}, {0, 0}
}};

// Defaults shipped through 2.3. Existing installations are migrated only when
// a saved binding still matches one of these values; genuine customizations win.
inline constexpr std::array<HotkeyBinding, kHotkeyActionCount> kLegacyDefaultHotkeysV1{{
    {MOD_CONTROL | MOD_SHIFT, 'P'},
    {MOD_CONTROL | MOD_SHIFT, 'H'},
    {MOD_CONTROL | MOD_SHIFT, 'W'},
    {MOD_CONTROL | MOD_SHIFT, 'Z'},
    {MOD_CONTROL | MOD_SHIFT, 'Y'},
    {MOD_CONTROL | MOD_SHIFT, 'C'},
    {MOD_CONTROL | MOD_SHIFT, 'M'},
    {MOD_CONTROL | MOD_SHIFT, 'B'},
    {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0},
    {MOD_CONTROL | MOD_SHIFT, 'T'},
    {0, 0}, {0, 0},
    {MOD_CONTROL | MOD_SHIFT, 'G'},
    {0, 0}, {0, 0}, {0, 0},
    {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0},
    {0, 0}, {0, 0},
    {0, 0}, {0, 0}, {0, 0}, {0, 0},
    {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0},
    {0, 0}, {0, 0}, {0, 0}, {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0},
    {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0},
    {0, 'P'},
    {0, 'F'},
    {0, 'L'},
    {0, 'D'},
    {0, VK_SPACE},
    {0, 'I'},
    {0, '0'},
    {0, VK_OEM_PLUS},
    {0, VK_OEM_MINUS},
    {0, 'E'},
    {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}, {0, 0}
}};

struct Preferences {
    int hotkey_scheme_version{kCurrentHotkeySchemeVersion};
    AppTheme theme{AppTheme::Light};
    ControlMode control_mode{ControlMode::Palette};
    bool confirm_clear{false};
    bool exclude_palette_from_capture{true};
    bool start_in_interact_mode{false};
    bool highlight_cursor{false};
    int fade_seconds{0};
    bool has_palette_position{false};
    int palette_x{};
    int palette_y{};
    int palette_size{1};
    bool palette_collapsed{false};
    int geometry_size{1};
    bool geometry_pinned{false};
    bool geometry_visible{false};
    bool has_geometry_position{false};
    int geometry_x{};
    int geometry_y{};
    int emoji_size{1};
    bool emoji_pinned{false};
    bool emoji_visible{false};
    bool has_emoji_position{false};
    int emoji_x{};
    int emoji_y{};
    int selected_emoji{0};
    std::array<int, kEmojiFavoriteCount> emoji_favorites{kDefaultEmojiFavorites};
    FocusScene focus_last;
    std::array<FocusScene, kFocusZoneCount> focus_zones{};
    int focus_duration_ms{280};
    bool focus_isolation{true};
    bool focus_masks_visible{true};
    float zoom_factor{2.0F};
    int zoom_view{0};
    int zoom_lens_diameter{520};
    bool zoom_invert{false};
    float thickness{4.0F};
    Color color{kBlack};
    std::vector<Color> custom_colors;
    std::wstring board_font{L"Palitoon"};
    float board_text_size{28.0F};
    bool board_auto_text{false};
    std::array<HotkeyBinding, kHotkeyActionCount> hotkeys{kDefaultHotkeys};
};

class PreferencesStore {
public:
    PreferencesStore();
    explicit PreferencesStore(std::wstring path) : path_(std::move(path)) {}

    [[nodiscard]] Preferences load() const;
    bool save(const Preferences& preferences) const;
    bool export_json(const std::wstring& target, const Preferences&, std::wstring& error) const;
    bool read_json(const std::wstring& source, Preferences& result, std::wstring& error) const;
    [[nodiscard]] const std::wstring& path() const noexcept { return path_; }
    [[nodiscard]] bool portable() const noexcept { return portable_; }

private:
    std::wstring path_;
    bool portable_{};
};

}  // namespace elite_pen::win
