#include "ink_vector.hpp"

#include <limits>

namespace elite_pen {
namespace {

constexpr std::array<InkTool, 18> kInkTools{{
    {Tool::Pen, "Pen", "Lápiz"},
    {Tool::Highlighter, "Highlighter", "Resaltador"},
    {Tool::Line, "Line", "Línea"},
    {Tool::Arrow, "Arrow", "Flecha"},
    {Tool::CurvedArrow, "CurvedArrow", "Flecha curva"},
    {Tool::CurvedArrowDown, "CurvedArrowDown", "Flecha curva (cóncava hacia abajo)"},
    {Tool::Rectangle, "Rectangle", "Rectángulo"},
    {Tool::Square, "Square", "Cuadrado"},
    {Tool::Ellipse, "Ellipse", "Elipse"},
    {Tool::Triangle, "Triangle", "Triángulo"},
    {Tool::Pentagon, "Pentagon", "Pentágono"},
    {Tool::Hexagon, "Hexagon", "Hexágono"},
    {Tool::Heptagon, "Heptagon", "Heptágono"},
    {Tool::Octagon, "Octagon", "Octágono"},
    {Tool::Cross, "Cross", "Tacha (X)"},
    {Tool::Checkmark, "Checkmark", "Chulito"},
    {Tool::Warning, "Warning", "Advertencia"},
    {Tool::Prohibition, "Prohibition", "Prohibido"},
}};
// Interact, Eraser, Text, Screenshot, Zoom, Emoji, Focus and Board are not ink. A new
// tool must be added to the list above or counted here.
constexpr std::size_t kOtherTools = 8;
static_assert(kInkTools.size() + kOtherTools == static_cast<std::size_t>(kLastTool) + 1);

class Path {
  public:
    void move(PointF p) { put('M', p); }
    void line(PointF p) { put('L', p); }
    void curve(PointF a, PointF b, PointF end) {
        put('C', a);
        put(' ', b);
        put(' ', end);
    }
    void curve(const CubicBezier &c) { curve(c.control1, c.control2, c.end); }
    void close() { d_ += 'Z'; }
    void segment(PointF a, PointF b) {
        move(a);
        line(b);
    }
    // Turns the same way as the pieces of a pressure stroke: overlaps never cancel out.
    void ellipse(PointF center, float rx, float ry) {
        constexpr float k = 0.5522847498F;
        const auto at = [&](float x, float y) { return PointF{center.x + rx * x, center.y + ry * y}; };
        move(at(1, 0));
        curve(at(1, -k), at(k, -1), at(0, -1));
        curve(at(-k, -1), at(-1, -k), at(-1, 0));
        curve(at(-1, k), at(-k, 1), at(0, 1));
        curve(at(k, 1), at(1, k), at(1, 0));
        close();
    }
    void add_to(InkVector &out, InkPaint paint, float width = 0) {
        if (d_.empty())
            return;
        const float half = width * .5F;
        const bool first = out.parts.empty();
        auto &b = out.bounds;
        b = {std::min(first ? box_.left - half : b.left, box_.left - half),
             std::min(first ? box_.top - half : b.top, box_.top - half),
             std::max(first ? box_.right + half : b.right, box_.right + half),
             std::max(first ? box_.bottom + half : b.bottom, box_.bottom + half)};
        out.parts.push_back({paint, width, std::move(d_)});
    }

  private:
    void put(char command, PointF p) {
        d_ += command;
        number(p.x);
        d_ += ' ';
        number(p.y);
        box_ = {std::min(box_.left, p.x), std::min(box_.top, p.y), std::max(box_.right, p.x),
                std::max(box_.bottom, p.y)};
    }
    // Hundredths of a pixel, never with an exponent.
    void number(float value) {
        auto hundredths = std::llround(static_cast<double>(value) * 100);
        if (hundredths < 0) {
            d_ += '-';
            hundredths = -hundredths;
        }
        d_ += std::to_string(hundredths / 100);
        const auto rest = static_cast<int>(hundredths % 100);
        if (!rest)
            return;
        d_ += '.';
        d_ += static_cast<char>('0' + rest / 10);
        if (rest % 10)
            d_ += static_cast<char>('0' + rest % 10);
    }
    std::string d_;
    static constexpr float kFar = std::numeric_limits<float>::max();
    RectF box_{kFar, kFar, -kFar, -kFar};
};

// Straight pieces with round ends, each as wide as its pressure, joined into one shape.
void pressure_stroke(Path &path, const BoardObject &object) {
    const auto &points = object.ink.points;
    const auto radius = [&](std::size_t n) { // Of the piece that starts at n.
        return object.ink.width * .5F *
               board_pressure_width((object.pressures[n] + object.pressures[n + 1]) * .5F);
    };
    const auto normal = [&](std::size_t n, float r) {
        const auto a = points[n], b = points[n + 1];
        const float length = distance(a, b);
        return length > 0 ? PointF{-(b.y - a.y) / length * r, (b.x - a.x) / length * r} : PointF{};
    };
    const std::size_t last = points.size() - 1;
    if (!last) {
        const float r = object.ink.width * board_pressure_width(object.pressures.front()) * .5F;
        path.ellipse(points.front(), r, r);
        return;
    }
    path.ellipse(points.front(), radius(0), radius(0));
    for (std::size_t n = 0; n < last; ++n) {
        const auto a = points[n], b = points[n + 1];
        const float r = radius(n);
        const auto side = normal(n, r);
        path.move({a.x + side.x, a.y + side.y});
        path.line({b.x + side.x, b.y + side.y});
        path.line({b.x - side.x, b.y - side.y});
        path.line({a.x - side.x, a.y - side.y});
        path.close();
        if (n + 1 < last) {
            const float next = radius(n + 1);
            const auto turned = normal(n + 1, next);
            const float cross = side.x * turned.y - side.y * turned.x;
            const float dot = side.x * turned.x + side.y * turned.y;
            // Between two pieces that hardly turn, a triangle is the round joint to
            // less than a twentieth of a pixel, and much shorter to write.
            const float cosine = r > 0 && next > 0 ? dot / (r * next) : 0;
            const float missing = std::max(r, next) * (1 - std::sqrt(std::max(0.0F, (1 + cosine) * .5F)));
            if (cosine > 0 && missing < .05F && std::abs(r - next) < .05F) {
                if (cross == 0)
                    continue;
                const float outer = cross > 0 ? -1.0F : 1.0F;
                const PointF first{b.x + side.x * outer, b.y + side.y * outer};
                const PointF second{b.x + turned.x * outer, b.y + turned.y * outer};
                path.move(b);
                path.line(cross > 0 ? second : first);
                path.line(cross > 0 ? first : second);
                path.close();
                continue;
            }
            path.ellipse(b, std::max(r, next), std::max(r, next));
        } else {
            path.ellipse(b, r, r);
        }
    }
}

} // namespace

std::span<const InkTool> ink_tools() noexcept { return kInkTools; }
const InkTool *find_ink_tool(std::string_view id) noexcept {
    for (const auto &tool : kInkTools)
        if (id == tool.id)
            return &tool;
    return nullptr;
}

InkVector ink_vector(const BoardObject &object) {
    const auto &ink = object.ink;
    const auto &points = ink.points;
    InkVector result;
    Path path;
    if (ink.kind == Tool::Highlighter)
        result.opacity = object.pressures.empty() ? kHighlighterOpacity : kPressureHighlighterOpacity;
    if (ink.kind == Tool::Pen || ink.kind == Tool::Highlighter) {
        if (!object.pressures.empty()) {
            pressure_stroke(path, object);
            path.add_to(result, InkPaint::Fill);
        } else if (points.size() == 1) {
            path.ellipse(points.front(), ink.width * .5F, ink.width * .5F);
            path.add_to(result, InkPaint::Fill);
        } else {
            path.move(points.front());
            if (points.size() == 2)
                path.line(points.back());
            else
                for (std::size_t n = 0; n + 1 < points.size(); ++n)
                    path.curve(stroke_curve(points, n));
            path.add_to(result, InkPaint::Stroke, ink.width);
        }
        return result;
    }

    const auto a = points.front(), b = points.back();
    const auto ellipse = [&](RectF r) {
        path.ellipse({(r.left + r.right) * .5F, (r.top + r.bottom) * .5F}, r.width() * .5F, r.height() * .5F);
    };
    const RectF box{std::min(a.x, b.x), std::min(a.y, b.y), std::max(a.x, b.x), std::max(a.y, b.y)};
    std::optional<PointF> tail; // An arrow head looks away from here.
    std::optional<PointF> dot;
    if (is_symbol_tool(ink.kind)) {
        const auto symbol = symbol_geometry(ink.kind, a, b);
        for (std::size_t n = 0; n < symbol.segment_count; ++n)
            path.segment(symbol.segments[n].start, symbol.segments[n].end);
        if (symbol.ellipse)
            ellipse(*symbol.ellipse);
        dot = symbol.dot;
    } else if (ink.kind == Tool::Rectangle || ink.kind == Tool::Square) {
        path.move({box.left, box.top});
        path.line({box.right, box.top});
        path.line({box.right, box.bottom});
        path.line({box.left, box.bottom});
        path.close();
    } else if (ink.kind == Tool::Ellipse) {
        ellipse(box);
    } else if (const auto sides = tool_polygon_sides(ink.kind)) {
        const auto corners = polygon_vertices(a, b, sides);
        path.move(corners.front());
        for (std::size_t n = 1; n < corners.size(); ++n)
            path.line(corners[n]);
        path.close();
    } else if (is_curved_arrow(ink.kind)) {
        const auto curve = curved_arrow_bezier(ink);
        path.move(curve.start);
        path.curve(curve);
        tail = curve.control2;
    } else {
        path.segment(a, b);
        if (ink.kind == Tool::Arrow)
            tail = a;
    }
    path.add_to(result, InkPaint::Stroke, ink.width);
    if (tail) {
        const auto head = arrow_head_points(*tail, b, ink.width, ink.reference_scale);
        Path wings;
        wings.segment(b, head.left);
        wings.segment(b, head.right);
        wings.add_to(result, InkPaint::FlatStroke, ink.width);
    }
    if (dot) {
        Path point;
        point.ellipse(*dot, ink.width * kSymbolDotRadius, ink.width * kSymbolDotRadius);
        point.add_to(result, InkPaint::Fill);
    }
    return result;
}

} // namespace elite_pen
