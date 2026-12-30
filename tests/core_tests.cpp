#include "elite_pen/core.hpp"
#include "elite_pen/emoji.hpp"
#include "elite_pen/focus.hpp"
#include "elite_pen/style_steps.hpp"

#include <array>
#include <cstdlib>
#include <iostream>
#include <string_view>

using namespace elite_pen;

namespace {

int failures = 0;

void check(bool condition, std::string_view message) {
    if (!condition) {
        std::cerr << "FAIL: " << message << '\n';
        ++failures;
    }
}

bool nearly(float left, float right) { return std::abs(left - right) < 0.001F; }

Drawable line(PointF a, PointF b) {
    Drawable result;
    result.kind = Tool::Line;
    result.points = {a, b};
    return result;
}

void test_document_history() {
    Document document(3);
    check(document.empty(), "new document is empty");
    document.add(line({0, 0}, {100, 0}));
    document.add(line({0, 20}, {100, 20}));
    check(document.items().size() == 2, "add stores drawables");
    check(document.undo(), "undo succeeds");
    check(document.items().size() == 1, "undo removes latest add");
    check(document.redo(), "redo succeeds");
    check(document.items().size() == 2, "redo restores latest add");
    check(document.clear(), "clear non-empty succeeds");
    check(document.empty(), "clear removes all");
    check(document.undo(), "clear is undoable");
    check(document.items().size() == 2, "undo clear restores exact content");
    check(document.redo(), "clear is redoable");
    check(document.empty(), "redo clear removes content");
    check(!document.clear(), "clear empty is a no-op");
}

void test_erase_and_redo_invalidation() {
    Document document;
    document.add(line({0, 0}, {100, 0}));
    document.add(line({0, 20}, {100, 20}));
    check(document.erase_at({50, 20}, 2), "erase hits topmost line");
    check(document.items().size() == 1, "erase removes one object");
    check(document.undo(), "erase undo succeeds");
    check(document.items().size() == 2, "erase undo restores position");
    document.add(line({0, 40}, {100, 40}));
    check(!document.can_redo(), "new operation invalidates redo branch");
    check(!document.erase_at({500, 500}), "erase miss is no-op");
}

void test_compound_erase() {
    Document document;
    document.add(line({0, 0}, {100, 0}));
    document.add(line({0, 20}, {100, 20}));
    document.add(line({0, 40}, {100, 40}));
    document.begin_compound();
    check(document.erase_at({50, 0}), "compound erase removes first hit");
    check(document.erase_at({50, 20}), "compound erase removes second hit");
    document.end_compound();
    check(document.items().size() == 1, "compound erase applies all removals");
    check(document.undo(), "compound erase uses one undo operation");
    check(document.items().size() == 3, "one undo restores entire eraser gesture");
    check(document.redo(), "compound erase can be redone");
    check(document.items().size() == 1 && document.items().front().points.front().y == 40,
          "compound erase redo preserves surviving order");

    Document reverse;
    reverse.add(line({0, 0}, {100, 0}));
    reverse.add(line({0, 20}, {100, 20}));
    reverse.add(line({0, 40}, {100, 40}));
    reverse.begin_compound();
    check(reverse.erase_at({50, 40}), "reverse compound removes the last object first");
    check(reverse.erase_at({50, 0}), "reverse compound then removes the first object");
    reverse.end_compound();
    check(reverse.undo() && reverse.items().size() == 3,
          "reverse compound undo restores every original position");
    check(reverse.redo() && reverse.items().size() == 1 &&
          reverse.items().front().points.front().y == 20,
          "reverse compound redo removes the same objects deterministically");

    std::array<std::size_t, 5> order{0, 1, 2, 3, 4};
    do {
        Document permutation;
        for (std::size_t index = 0; index < 5; ++index) {
            permutation.add(line({0, static_cast<float>(index * 20)},
                                 {100, static_cast<float>(index * 20)}));
        }
        permutation.begin_compound();
        for (std::size_t index = 0; index < 3; ++index) {
            check(permutation.erase_at({50, static_cast<float>(order[index] * 20)}),
                  "compound erase accepts every removal order");
        }
        permutation.end_compound();
        std::array<bool, 5> removed{};
        for (std::size_t index = 0; index < 3; ++index) removed[order[index]] = true;
        check(permutation.undo() && permutation.items().size() == 5,
              "permuted compound undo restores all objects");
        check(permutation.redo() && permutation.items().size() == 2,
              "permuted compound redo restores the survivor count");
        std::size_t survivor = 0;
        for (std::size_t index = 0; index < 5; ++index) {
            if (!removed[index]) {
                check(permutation.items()[survivor].points.front().y ==
                          static_cast<float>(index * 20),
                      "permuted compound redo preserves survivor ordering");
                ++survivor;
            }
        }
    } while (std::next_permutation(order.begin(), order.end()));
}

void test_hit_testing() {
    Drawable rectangle;
    rectangle.kind = Tool::Rectangle;
    rectangle.width = 4;
    rectangle.points = {{10, 10}, {110, 60}};
    check(hit_test(rectangle, {10, 30}), "rectangle edge hits");
    check(!hit_test(rectangle, {50, 30}), "rectangle interior does not hit outline");

    Drawable ellipse = rectangle;
    ellipse.kind = Tool::Ellipse;
    check(hit_test(ellipse, {110, 35}), "ellipse edge hits");
    check(!hit_test(ellipse, {60, 35}), "ellipse center does not hit outline");

    Drawable flat_ellipse;
    flat_ellipse.kind = Tool::Ellipse;
    flat_ellipse.width = 4;
    flat_ellipse.points = {{0, 0}, {200, 20}};
    check(hit_test(flat_ellipse, {100, 23}, 2),
          "flat ellipse keeps pixel-accurate tolerance on its short axis");
    check(!hit_test(flat_ellipse, {100, 30}, 2),
          "flat ellipse rejects points beyond pixel tolerance");

    Drawable pentagon;
    pentagon.kind = Tool::Pentagon;
    pentagon.width = 4;
    pentagon.points = {{10, 10}, {110, 110}};
    const auto pentagon_vertices = polygon_vertices(
        pentagon.points.front(), pentagon.points.back(),
        tool_polygon_sides(pentagon.kind));
    check(tool_polygon_sides(Tool::Pentagon) == 5 &&
          pentagon_vertices.size() == 5,
          "pentagon produces exactly five deterministic vertices");
    check(distance(pentagon_vertices.front(), {60, 10}) < 0.001F,
          "pentagon starts at the top of its drag bounds");
    check(hit_test(pentagon,
                   {(pentagon_vertices[0].x + pentagon_vertices[1].x) * 0.5F,
                    (pentagon_vertices[0].y + pentagon_vertices[1].y) * 0.5F}, 1.0F),
          "pentagon outline can be selected and erased");
    check(!hit_test(pentagon, {60, 60}, 1.0F),
          "pentagon interior does not hit its outline");

    Drawable hexagon = pentagon;
    hexagon.kind = Tool::Hexagon;
    const auto hexagon_vertices = polygon_vertices(
        hexagon.points.front(), hexagon.points.back(),
        tool_polygon_sides(hexagon.kind));
    check(tool_polygon_sides(Tool::Hexagon) == 6 &&
          hexagon_vertices.size() == 6,
          "hexagon produces exactly six deterministic vertices");
    check(hit_test(hexagon,
                   {(hexagon_vertices[2].x + hexagon_vertices[3].x) * 0.5F,
                    (hexagon_vertices[2].y + hexagon_vertices[3].y) * 0.5F}, 1.0F),
          "hexagon outline can be selected and erased");
    check(!hit_test(hexagon, {60, 60}, 1.0F),
          "hexagon interior does not hit its outline");
    check(polygon_vertices({0, 0}, {10, 10}, 2).empty() &&
          tool_polygon_sides(Tool::Rectangle) == 0,
          "non-polygon requests fail safely without synthetic vertices");

    const RectF original_bounds = rectangle.bounds();
    rectangle.points.back() = {210, 160};
    rectangle.invalidate_bounds_cache();
    const RectF updated_bounds = rectangle.bounds();
    check(updated_bounds.right > original_bounds.right &&
          updated_bounds.bottom > original_bounds.bottom,
          "bounds cache invalidates after editable geometry changes");

    Drawable curved;
    curved.kind = Tool::CurvedArrow;
    curved.width = 4;
    curved.points = {{0, 0}, {100, 0}};
    const auto bezier = curved_arrow_bezier(curved.points.front(), curved.points.back());
    const PointF crest = cubic_bezier_point(bezier, 0.5F);
    check(crest.y > 15.0F, "curved arrow uses a visible cubic Bezier bend");
    check(curved.bounds().bottom > 15.0F, "curved arrow bounds include Bezier controls");
    check(hit_test(curved, crest, 2.0F), "curved arrow hit testing follows Bezier path");
    check(!hit_test(curved, {50, -30}, 2.0F), "curved arrow misses away from Bezier path");

    Drawable arrow;
    arrow.kind = Tool::Arrow;
    arrow.width = 4;
    arrow.points = {{10, 100}, {110, 100}};
    const std::vector<PointF> hand{{0, 0}, {6, 12}, {18, 12}};
    const auto opening = stroke_curve(hand, 0), closing = stroke_curve(hand, 1);
    check(nearly(opening.start.x, 0) && nearly(opening.control1.x, 1) &&
          nearly(opening.control1.y, 2) && nearly(opening.control2.x, 3) &&
          nearly(opening.control2.y, 10) && nearly(opening.end.y, 12) &&
          nearly(closing.start.x, 6) && nearly(closing.control1.x, 9) &&
          nearly(closing.control2.x, 16) && nearly(closing.end.x, 18),
          "a freehand stroke curves smoothly through its points");
    const auto arrow_head = arrow_head_points(arrow.points.front(), arrow.points.back(),
                                              arrow.width);
    const PointF arrow_head_midpoint{
        (arrow.points.back().x + arrow_head.left.x) * 0.5F,
        (arrow.points.back().y + arrow_head.left.y) * 0.5F};
    check(arrow.bounds().contains(arrow_head.left),
          "arrow bounds include the rendered arrowhead");
    check(hit_test(arrow, arrow_head_midpoint, 1.0F),
          "arrowhead can be selected and erased");

    const PointF icon_start{-9.0F, 6.0F};
    const PointF icon_end{9.0F, -6.0F};
    const auto icon_head = arrow_head_points(icon_start, icon_end, 2.0F, 2.0F);
    const PointF icon_direction{icon_end.x - icon_start.x,
                                icon_end.y - icon_start.y};
    const PointF icon_left{icon_head.left.x - icon_end.x,
                           icon_head.left.y - icon_end.y};
    const PointF icon_right{icon_head.right.x - icon_end.x,
                            icon_head.right.y - icon_end.y};
    const float left_cross = icon_direction.x * icon_left.y -
                             icon_direction.y * icon_left.x;
    const float right_cross = icon_direction.x * icon_right.y -
                              icon_direction.y * icon_right.x;
    check(left_cross * right_cross < 0.0F &&
          std::abs(distance(icon_end, icon_head.left) -
                   distance(icon_end, icon_head.right)) < 0.001F,
          "icon arrowhead exposes two symmetric wings on opposite sides");
    check(distance(icon_end, icon_head.left) < 7.0F,
          "icon arrowhead respects its compact optical scale");

    const auto curved_head = arrow_head_points(bezier.control2, bezier.end, curved.width);
    const PointF curved_head_midpoint{
        (bezier.end.x + curved_head.right.x) * 0.5F,
        (bezier.end.y + curved_head.right.y) * 0.5F};
    check(curved.bounds().contains(curved_head.right),
          "curved arrow bounds include the rendered arrowhead");
    check(hit_test(curved, curved_head_midpoint, 1.0F),
          "curved arrowhead can be selected and erased");
}

void test_simplification() {
    std::vector<PointF> points;
    for (int x = 0; x <= 100; ++x) points.push_back({static_cast<float>(x), 0.01F * (x % 2)});
    const auto simplified = simplify_path(points, 0.1F);
    check(simplified.size() == 2, "nearly straight path is reduced to endpoints");
    check(simplified.front().x == 0 && simplified.back().x == 100,
          "simplification preserves endpoints");

    std::vector<PointF> adversarial;
    adversarial.reserve(12000);
    for (int index = 0; index < 12000; ++index) {
        adversarial.push_back({static_cast<float>(index),
                               index % 2 == 0 ? 0.0F : 2.0F});
    }
    const auto stable = simplify_path(adversarial, 0.25F);
    check(stable.size() > 1000 && stable.front().x == 0.0F &&
          stable.back().x == 11999.0F,
          "iterative simplification handles deep adversarial paths without recursion");
}

void test_modifier_gestures() {
    check(gesture_tool(Tool::Pen, true, false, false, false) == Tool::Line,
          "Shift temporarily selects a straight line");
    check(gesture_tool(Tool::Pen, false, true, false, false) == Tool::Rectangle,
          "Control temporarily selects a rectangle");
    check(gesture_tool(Tool::Pen, false, false, false, true) == Tool::Ellipse,
          "Tab temporarily selects an ellipse");
    check(gesture_tool(Tool::Pen, true, true, false, false) == Tool::Arrow,
          "Control Shift temporarily selects an arrow");
    check(gesture_tool(Tool::Pen, true, false, false, true) == Tool::CurvedArrow,
          "Shift Tab temporarily selects a curved arrow");
    check(gesture_tool(Tool::Pen, false, true, true, false) == Tool::Rectangle,
          "Alt does not change the Control rectangle gesture");
    check(gesture_tool(Tool::Pen, true, true, true, true) == Tool::Arrow,
          "arrow chord has deterministic priority over other modifiers");
    check(gesture_tool(Tool::Rectangle, true, false, false, false) == Tool::Rectangle,
          "explicit rectangle keeps Shift square constraint");
    check(gesture_tool(Tool::Pentagon, true, true, true, true) == Tool::Pentagon &&
          gesture_tool(Tool::Hexagon, true, true, true, true) == Tool::Hexagon,
          "modifier gestures never replace explicitly selected polygons");
    check(gesture_tool(Tool::Eraser, true, true, true, true) == Tool::Eraser,
          "modifier gestures never override the eraser");
    check(gesture_tool(Tool::Text, true, true, true, true) == Tool::Text,
          "modifier gestures never override text insertion");
}

void test_document_revision() {
    Document document;
    const auto initial = document.revision();
    document.add(line({0, 0}, {10, 10}));
    const auto added = document.revision();
    check(added > initial, "document revision advances on add");
    check(document.undo() && document.revision() > added,
          "document revision advances on undo");
    const auto undone = document.revision();
    check(document.redo() && document.revision() > undone,
          "document revision advances on redo");
    const auto redone = document.revision();
    check(!document.erase_at({500, 500}) && document.revision() == redone,
          "document revision stays stable for no-op eraser misses");
}

void test_zoom_viewport_transform() {
    const ZoomViewportTransform transform{{-1920.0F, 120.0F, -960.0F, 660.0F}, 2.5F};
    const PointF source{-1712.5F, 307.5F};
    const PointF view = transform.source_to_view(source);
    check(std::abs(view.x - 518.75F) < 0.001F &&
          std::abs(view.y - 468.75F) < 0.001F,
          "zoom transform supports negative desktop coordinates");
    const PointF round_trip = transform.view_to_source(view);
    check(distance(round_trip, source) < 0.001F,
          "zoom source and viewport transforms round trip");
    check(std::abs(transform.view_to_source_length(10.0F) - 4.0F) < 0.001F &&
          std::abs(transform.source_to_view_length(4.0F) - 10.0F) < 0.001F,
          "zoom transform scales annotation widths consistently");

    ZoomViewportTransform moved = transform;
    moved.source.left += 80.0F;
    moved.source.top -= 40.0F;
    const PointF moved_view = moved.source_to_view(source);
    check(std::abs(moved_view.x - (view.x - 200.0F)) < 0.001F &&
          std::abs(moved_view.y - (view.y + 100.0F)) < 0.001F,
          "anchored points move with the magnified source");

    const ZoomViewportTransform invalid{{10.0F, 20.0F, 30.0F, 40.0F}, 0.0F};
    const PointF safe = invalid.view_to_source({5.0F, 7.0F});
    check(safe.x == 15.0F && safe.y == 27.0F,
          "invalid zoom factors fail safely at one-to-one scale");

    const auto full_curve = curved_arrow_bezier({0, 0}, {400, 0});
    const auto source_curve = curved_arrow_bezier({0, 0}, {200, 0}, 2.0F);
    check(distance(full_curve.control1,
                   {source_curve.control1.x * 2.0F,
                    source_curve.control1.y * 2.0F}) < 0.001F &&
          distance(full_curve.control2,
                   {source_curve.control2.x * 2.0F,
                    source_curve.control2.y * 2.0F}) < 0.001F,
          "curved arrow controls preserve their creation geometry in source space");
    const auto full_head = arrow_head_points({0, 0}, {400, 0}, 4.0F);
    const auto source_head = arrow_head_points({0, 0}, {200, 0}, 2.0F, 2.0F);
    check(distance(full_head.left,
                   {source_head.left.x * 2.0F,
                    source_head.left.y * 2.0F}) < 0.001F,
          "arrow head limits preserve their creation geometry in source space");
}

void test_zoom_entry_transition() {
    check(std::abs(zoom_entry_factor(1.0F, 3.0F, 0.0F) - 1.0F) < 0.001F,
          "zoom entry starts at one-to-one scale");
    check(std::abs(zoom_entry_factor(1.0F, 3.0F, 1.0F) - 3.0F) < 0.001F,
          "zoom entry reaches the configured factor exactly");
    const float first = zoom_entry_factor(1.0F, 3.0F, 0.25F);
    const float middle = zoom_entry_factor(1.0F, 3.0F, 0.50F);
    const float last = zoom_entry_factor(1.0F, 3.0F, 0.75F);
    check(first > 1.0F && first < middle && middle < last && last < 3.0F,
          "zoom entry is monotonic throughout the transition");
    check((middle - first) > (last - middle),
          "zoom entry uses a fast ease-out instead of a linear cut");
    check(zoom_entry_factor(1.0F, 3.0F, -2.0F) == 1.0F &&
          zoom_entry_factor(1.0F, 3.0F, 4.0F) == 3.0F,
          "zoom entry safely clamps invalid progress ranges");
}

void test_lens_screen_edges() {
    // Corners used to map to the corners of a square source, outside the lens
    // circle. Test the actual visible point, not just source/target agreement.
    const std::array<RectF, 4> monitors{{
        {0, 0, 1920, 1080}, {-1920, -120, 0, 960},
        {1920, -1440, 4480, 0}, {0, 0, 320, 240}}};
    for (const auto monitor : monitors) {
        for (const float diameter : {360.0F, 440.0F, 520.0F, 640.0F, 760.0F}) {
            const float viewport = std::min(diameter,
                std::min(monitor.width(), monitor.height()) - 48.0F);
            for (const float factor : {1.0F, 1.25F, 2.0F, 3.5F, 8.0F, 16.0F}) {
                const float side = std::floor(viewport / factor);
                for (const float x : {monitor.left, monitor.left + 1,
                        (monitor.left + monitor.right) / 2, monitor.right - 1}) {
                    for (const float y : {monitor.top, monitor.top + 1,
                            (monitor.top + monitor.bottom) / 2, monitor.bottom - 1}) {
                        const auto requested = zoom_source_bounds(
                            {x, y}, {side, side}, monitor, true);
                        const ZoomViewportTransform transform{requested, factor};
                        const auto focus = transform.source_to_view({x, y});
                        check(distance(focus, {viewport / 2, viewport / 2}) < factor * 1.5F,
                              "lens keeps edge/corner pixels safely inside its circle");
                        const auto clip = clip_zoom_source(
                            requested, monitor, {side * factor, side * factor});
                        check(clip.has_value(), "every monitor corner has real lens content");
                        if (!clip) continue;
                        check(monitor.contains({clip->source.left, clip->source.top}) &&
                              monitor.contains({clip->source.right, clip->source.bottom}),
                              "lens never asks native capture for pixels outside its monitor");
                        const PointF mapped{
                            clip->destination.left + (x - clip->source.left) * factor,
                            clip->destination.top + (y - clip->source.top) * factor};
                        check(distance(mapped, focus) < 0.01F,
                              "clipping preserves focus position at every edge and zoom factor");
                        check(std::abs(clip->destination.width() - clip->source.width() * factor) < 0.01F &&
                              std::abs(clip->destination.height() - clip->source.height() * factor) < 0.01F,
                              "clipping never stretches edge content");
                    }
                }
            }
        }
    }
    const auto corner = clip_zoom_source({-130, -130, 130, 130},
                                        {0, 0, 1920, 1080}, {520, 520});
    check(corner && corner->destination.left == 260 &&
          corner->destination.top == 260 && corner->destination.right == 520,
          "top-left corner appears at lens center with padding outside the desktop");
    const auto narrow_window = clip_zoom_source({-130, -130, 130, 130},
                                               {0, 0, 60, 90}, {520, 520});
    check(narrow_window && narrow_window->destination.width() == 120 &&
          narrow_window->destination.height() == 180,
          "recording a partial application window preserves scale and offset");
    check(!clip_zoom_source({0, 0, 260, 260}, {500, 500, 900, 900}, {520, 520}),
          "disjoint recording sources are hidden rather than showing unrelated pixels");
    check(!clip_zoom_source({0, 0, 0, 0}, {0, 0, 100, 100}, {520, 520}),
          "empty source does not divide by zero");
    const auto full = zoom_source_bounds({0, 0}, {960, 540}, {0, 0, 1920, 1080}, false);
    check(full.left == 0 && full.top == 0 && full.right == 960 && full.bottom == 540,
          "fullscreen and docked zoom retain their monitor-clamped behavior");
}

void test_symbols() {
    for (Tool tool : {Tool::Cross, Tool::Checkmark, Tool::Warning, Tool::Prohibition}) {
        check(is_symbol_tool(tool) && is_drawing_tool(tool),
              "all four symbols are drawing tools");
        Drawable symbol;
        symbol.kind = tool;
        symbol.width = 4;
        symbol.points = {{-210, -160}, {-110, -60}};
        const auto geometry = symbol_geometry(tool, symbol.points[0], symbol.points[1]);
        const auto reversed = symbol_geometry(tool, symbol.points[1], symbol.points[0]);
        check(geometry.segment_count > 0 && geometry.segment_count == reversed.segment_count,
              "drag direction preserves symbol geometry");
        for (std::size_t index = 0; index < geometry.segment_count; ++index) {
            const auto& segment = geometry.segments[index];
            const PointF middle{(segment.start.x + segment.end.x) * 0.5F,
                                 (segment.start.y + segment.end.y) * 0.5F};
            check(hit_test(symbol, middle, 1), "every symbol stroke is erasable");
            check(symbol.bounds().contains(segment.start) &&
                  symbol.bounds().contains(segment.end), "symbol bounds contain its strokes");
            check(distance(segment.start, reversed.segments[index].start) < 0.001F &&
                  distance(segment.end, reversed.segments[index].end) < 0.001F,
                  "reverse drags do not mirror the check or warning");
        }
        Document document;
        document.add(symbol);
        check(document.items().size() == 1 && document.undo() && document.empty() &&
              document.redo() && document.items().size() == 1,
              "a multi-stroke symbol has one undo and redo operation");
        const auto& segment = geometry.segments[0];
        check(document.erase_at(segment.start, 1) && document.empty() && document.undo(),
              "erasing one symbol stroke removes and restores the entire symbol");
    }
    Drawable symbol;
    symbol.width = 4;
    symbol.points = {{0, 0}, {100, 100}};
    symbol.kind = Tool::Cross;
    check(hit_test(symbol, {50, 50}, 1) && !hit_test(symbol, {50, 0}, 1),
          "cross has two diagonals with no phantom connecting segment");
    symbol.kind = Tool::Checkmark;
    check(hit_test(symbol, {35, 100}, 1) && !hit_test(symbol, {50, 20}, 1),
          "checkmark follows its two strokes rather than its bounding box");
    symbol.kind = Tool::Warning;
    check(hit_test(symbol, {50, 82}, 1) && hit_test(symbol, {50, 48}, 1) &&
          !hit_test(symbol, {50, 72}, 1) && !hit_test(symbol, {25, 65}, 1),
          "warning has an erasable exclamation dot and empty interior gaps");
    symbol.kind = Tool::Prohibition;
    check(hit_test(symbol, {100, 50}, 1) && hit_test(symbol, {50, 50}, 1) &&
          !hit_test(symbol, {25, 60}, 1),
          "prohibition outline and slash erase without filling the circle");
    symbol.points = {{200, 80}, {0, 0}};
    symbol.invalidate_bounds_cache();
    check(hit_test(symbol, {200, 40}, 1) && hit_test(symbol, {100, 40}, 1),
          "non-square prohibition follows a reversed ellipse and its slash");
    check(symbol_geometry(Tool::Pen, {0, 0}, {100, 100}).segment_count == 0,
          "freehand tools do not acquire symbol geometry");
}

void test_emojis() {
    check(kEmojis.size() == 72 && !valid_emoji(-1) && !valid_emoji(72),
          "catalog IDs validate persisted favorites");
    for (std::size_t id = 0; id < kEmojis.size(); ++id) {
        check(kEmojis[id].glyph[0] && kEmojis[id].name[0], "every emoji has a glyph and a name");
        for (std::size_t previous = 0; previous < id; ++previous)
            check(std::wstring_view(kEmojis[id].glyph) != kEmojis[previous].glyph,
                  "emoji IDs identify distinct glyph sequences");
    }
    Drawable emoji;
    emoji.kind = Tool::Emoji;
    emoji.width = 1;
    emoji.points = {{-180, -140}, {-244, -204}};
    emoji.text = kEmojis[3].glyph;
    check(is_drawing_tool(Tool::Emoji) &&
          gesture_tool(Tool::Emoji, true, true, true, true) == Tool::Emoji,
          "emojis remain a dedicated drawing tool under keyboard modifiers");
    check(hit_test(emoji, {-212, -172}) && !hit_test(emoji, {-100, -100}),
          "emoji erasing supports reversed drags and negative monitor coordinates");
    Document document;
    document.add(emoji);
    check(document.undo() && document.empty() && document.redo() &&
          document.items().back().text == kEmojis[3].glyph,
          "undo and redo preserve the complete multi-codepoint emoji");
    check(document.erase_at({-212, -172}) && document.empty() && document.undo() &&
          document.items().back().text == emoji.text,
          "erasing an emoji removes and restores one complete annotation");
}

void test_focus_frames() {
    const RectF monitor{-1920, -1200, 0, 0};
    const RectF area{-1500, -1000, -900, -600};
    const auto source = fit_focus_source(area, monitor);
    check(source.contains({area.left, area.top}) && source.contains({area.right, area.bottom}),
          "focus source contains the selected region on negative-coordinate monitors");
    check(std::abs(source.width() / source.height() - monitor.width() / monitor.height()) < 0.001F,
          "focus source preserves the monitor aspect ratio without stretching");
    const auto tiny = fit_focus_source({-1910, -1190, -1902, -1182}, monitor);
    check(tiny.left >= monitor.left && tiny.top >= monitor.top && tiny.right <= monitor.right &&
          tiny.bottom <= monitor.bottom && tiny.width() >= monitor.width() / 8,
          "focus clamps edge selections and caps magnification at eight times");
    const auto other = fit_focus_source({-800, -600, -100, -100}, monitor);
    for (float t : {-1.0F, 0.0F, 0.1F, 0.25F, 0.5F, 0.75F, 0.9F, 1.0F, 2.0F}) {
        const auto frame = interpolate_focus(source, other, t);
        check(frame.left >= std::min(source.left, other.left) - 0.01F &&
              frame.left <= std::max(source.left, other.left) + 0.01F &&
              std::abs(frame.width() / frame.height() - monitor.width() / monitor.height()) < 0.001F,
              "transitions stay bounded and preserve aspect throughout pan and zoom");
    }
    check(interpolate_focus(source, other, 0).left == source.left &&
          interpolate_focus(source, other, 1).left == other.left,
          "focus transitions finish at the exact requested frames");
    const auto restored = clamp_focus_area({8000, 5000, 8600, 5400}, monitor);
    check(restored.left >= monitor.left && restored.right <= monitor.right &&
          restored.width() == 600 && restored.height() == 400,
          "a disconnected monitor's saved selection moves into an available monitor");
    check(!valid_focus_rect({0, 0, 1, 1}) && !valid_focus_rect({0, 0, 2000000, 400}) &&
          !is_drawing_tool(Tool::Focus), "invalid focus scenes and tool drawing are rejected");
}

void test_added_figures() {
    // Saved boards store these numbers, so they can never be reordered.
    check(static_cast<int>(Tool::Emoji) == 18 && static_cast<int>(Tool::Board) == 20 &&
          static_cast<int>(Tool::Triangle) == 21 && static_cast<int>(Tool::Square) == 22 &&
          static_cast<int>(Tool::Heptagon) == 23 && static_cast<int>(Tool::Octagon) == 24 &&
          static_cast<int>(Tool::CurvedArrowDown) == 25 && kLastTool == Tool::CurvedArrowDown,
          "stored tool numbers stay stable");
    check(tool_polygon_sides(Tool::Triangle) == 3 && tool_polygon_sides(Tool::Heptagon) == 7 &&
          tool_polygon_sides(Tool::Octagon) == 8 && tool_polygon_sides(Tool::Square) == 0,
          "added polygons declare their side count");
    for (const Tool tool : {Tool::Triangle, Tool::Heptagon, Tool::Octagon}) {
        Drawable figure;
        figure.kind = tool;
        figure.width = 4;
        figure.points = {{10, 10}, {110, 110}};
        const auto vertices = polygon_vertices(figure.points.front(), figure.points.back(),
                                               tool_polygon_sides(tool));
        check(vertices.size() == tool_polygon_sides(tool) &&
              std::abs(vertices.front().y - 10.0F) < 0.001F,
              "added polygons start at the top of their drag bounds");
        for (std::size_t index = 0; index < vertices.size(); ++index) {
            const PointF a = vertices[index];
            const PointF b = vertices[(index + 1) % vertices.size()];
            check(hit_test(figure, {(a.x + b.x) * 0.5F, (a.y + b.y) * 0.5F}, 1.0F),
                  "every polygon edge, including the closing one, can be erased");
        }
        check(!hit_test(figure, {60, 65}, 1.0F), "added polygons are outlines, not filled");
        check(is_drawing_tool(tool) && gesture_tool(tool, true, true, false, true) == tool,
              "modifiers never replace an explicitly selected figure");
    }
    const auto triangle = polygon_vertices({110, 110}, {10, 10}, 3);
    check(distance(triangle[1], {110, 110}) < 0.001F && distance(triangle[2], {10, 110}) < 0.001F,
          "triangle fills the drag box from any drag direction");

    const auto octagon = polygon_vertices({10, 10}, {110, 110}, 8);
    check(std::abs(octagon[7].y - 10.0F) < 0.001F && std::abs(octagon[1].x - 110.0F) < 0.001F &&
          std::abs(octagon[3].y - 110.0F) < 0.001F && std::abs(octagon[5].x - 10.0F) < 0.001F,
          "octagon rests on flat sides that touch all four edges of the drag box");

    Drawable square;
    square.kind = Tool::Square;
    square.width = 4;
    square.points = {{10, 10}, {110, 110}};
    check(hit_test(square, {10, 60}, 1.0F) && hit_test(square, {60, 110}, 1.0F) &&
          !hit_test(square, {60, 60}, 1.0F), "square is selected by its four edges only");

    Drawable up;
    up.kind = Tool::CurvedArrow;
    up.width = 4;
    up.points = {{0, 0}, {100, 0}};
    Drawable down = up;
    down.kind = Tool::CurvedArrowDown;
    const PointF low = cubic_bezier_point(curved_arrow_bezier(up), 0.5F);
    const PointF high = cubic_bezier_point(curved_arrow_bezier(down), 0.5F);
    check(low.y > 15.0F && std::abs(high.y + low.y) < 0.001F && std::abs(high.x - low.x) < 0.001F,
          "the concave-down arrow mirrors the existing concave-up arrow");
    check(down.bounds().contains(high) && down.bounds().top < -15.0F &&
          hit_test(down, high, 2.0F) && !hit_test(down, low, 2.0F) && !hit_test(up, high, 2.0F),
          "bounds and erasing follow the side each arrow bends to");
}

void test_history_limit() {
    Document document(2);
    document.add(line({0, 0}, {1, 1}));
    document.add(line({0, 1}, {1, 2}));
    document.add(line({0, 2}, {1, 3}));
    check(document.history_size() == 2, "history respects configured limit");
    check(document.undo() && document.undo(), "retained history can be undone");
    check(!document.undo(), "discarded operation cannot be undone");
    check(document.items().size() == 1, "oldest content remains after limited undo");
}

}  // namespace

int main() {
    check(step_thickness(2, -1) == 2 && step_thickness(100, 1) == 100,
          "rotary thickness stops at 2 and 100 without wrapping");
    check(step_thickness(4, 1) == 8 && step_thickness(16, 1) == 24,
          "rotary thickness follows the visible Board presets before larger sizes");
    check(step_thickness(7, 1) == 8 && step_thickness(7, -1) == 4,
          "rotary thickness handles manually selected intermediate sizes");
    float width = 2;
    for (int n = 0; n < 25; ++n) width = step_thickness(width, 1);
    check(width == 100, "continuous clockwise rotation saturates at maximum thickness");
    for (int n = 0; n < 25; ++n) width = step_thickness(width, -1);
    check(width == 2, "continuous counterclockwise rotation saturates at minimum thickness");
    const std::array<Color, 2> favorites{{{210, 115, 84, 255}, {247, 137, 156, 255}}};
    check(step_color(kBlack, favorites, -1) == kBlack,
          "color stops at black");
    check(step_color(kBlack, favorites, 1) == kRotaryColors[1],
          "white follows black");
    check(step_color(kRotaryColors.back(), favorites, 1) == favorites.front(),
          "custom colors follow orange in saved order");
    check(step_color(favorites.back(), favorites, 1) == favorites.back(),
          "color stops at the final custom swatch");
    check(step_color(favorites.front(), favorites, -1) == kRotaryColors.back(),
          "counterclockwise returns from custom colors to orange");
    check(step_color(kRotaryColors.back(), {}, 1) == kRotaryColors.back(),
          "empty custom palette stops at orange");
    check(style_wheel(true, true, false) == StyleWheel::Thickness &&
          style_wheel(true, false, true) == StyleWheel::Color &&
          style_wheel(true, false, false) == StyleWheel::None &&
          style_wheel(false, true, false) == StyleWheel::None &&
          style_wheel(true, true, true) == StyleWheel::None,
          "style wheel preserves Ctrl-zoom, Shift-pan and unrelated modifier chords");
    test_document_history();
    test_erase_and_redo_invalidation();
    test_compound_erase();
    test_hit_testing();
    test_symbols();
    test_emojis();
    test_focus_frames();
    test_simplification();
    test_modifier_gestures();
    test_added_figures();
    test_history_limit();
    test_document_revision();
    test_zoom_viewport_transform();
    test_zoom_entry_transition();
    test_lens_screen_edges();
    if (failures == 0) {
        std::cout << "Elite Pen core: all tests passed\n";
        return EXIT_SUCCESS;
    }
    std::cerr << failures << " test(s) failed\n";
    return EXIT_FAILURE;
}
