#pragma once

#include <charconv>
#include <cmath>
#include <optional>
#include <string>
#include <string_view>
#include <vector>

// Just enough JSON for the engine: requests are cut into validated slices of the
// line, without building a tree for thousands of points.
namespace elite_pen::json {

class Reader {
  public:
    explicit Reader(std::string_view text) : text_(text) {}

    bool finished() {
        space();
        return at_ == text_.size();
    }
    bool value(std::string_view &raw, int depth = 0) {
        space();
        const auto start = at_;
        if (at_ == text_.size() || depth > 16)
            return false;
        const char c = text_[at_];
        std::string_view ignored;
        bool good = false;
        if (c == '"')
            good = string(ignored);
        else if (c == '{')
            good = object([](std::string_view, std::string_view) { return true; }, depth + 1);
        else if (c == '[')
            good = array([](std::string_view) { return true; }, depth + 1);
        else if (c == 't')
            good = word("true");
        else if (c == 'f')
            good = word("false");
        else if (c == 'n')
            good = word("null");
        else
            good = number();
        raw = text_.substr(start, at_ - start);
        return good;
    }
    template <typename Each> bool object(Each each, int depth = 0) {
        if (!take('{'))
            return false;
        if (take('}'))
            return true;
        do {
            std::string_view key, raw;
            space();
            if (!string(key) || !take(':') || !value(raw, depth) || !each(key, raw))
                return false;
        } while (take(','));
        return take('}');
    }
    template <typename Each> bool array(Each each, int depth = 0) {
        if (!take('['))
            return false;
        if (take(']'))
            return true;
        do {
            std::string_view raw;
            if (!value(raw, depth) || !each(raw))
                return false;
        } while (take(','));
        return take(']');
    }

  private:
    void space() {
        while (at_ < text_.size() &&
               (text_[at_] == ' ' || text_[at_] == '\t' || text_[at_] == '\r' || text_[at_] == '\n'))
            ++at_;
    }
    bool take(char c) {
        space();
        if (at_ == text_.size() || text_[at_] != c)
            return false;
        ++at_;
        return true;
    }
    bool word(std::string_view expected) {
        if (text_.substr(at_, expected.size()) != expected)
            return false;
        at_ += expected.size();
        return true;
    }
    // Leaves escapes as they are: every name of the contract is plain ASCII.
    bool string(std::string_view &raw) {
        if (at_ == text_.size() || text_[at_] != '"')
            return false;
        const auto start = ++at_;
        while (at_ < text_.size()) {
            const auto c = static_cast<unsigned char>(text_[at_++]);
            if (c == '"') {
                raw = text_.substr(start, at_ - 1 - start);
                return true;
            }
            if (c < 32)
                return false;
            if (c != '\\')
                continue;
            if (at_ == text_.size())
                return false;
            const char escaped = text_[at_++];
            if (escaped == 'u') {
                for (int n = 0; n < 4; ++n, ++at_)
                    if (at_ == text_.size() || !hexadecimal(text_[at_]))
                        return false;
            } else if (std::string_view("\"\\/bfnrt").find(escaped) == std::string_view::npos)
                return false;
        }
        return false;
    }
    bool digits() {
        const auto start = at_;
        while (at_ < text_.size() && text_[at_] >= '0' && text_[at_] <= '9')
            ++at_;
        return at_ > start;
    }
    bool number() {
        if (at_ < text_.size() && text_[at_] == '-')
            ++at_;
        if (at_ < text_.size() && text_[at_] == '0')
            ++at_;
        else if (!digits())
            return false;
        if (at_ < text_.size() && text_[at_] == '.') {
            ++at_;
            if (!digits())
                return false;
        }
        if (at_ < text_.size() && (text_[at_] == 'e' || text_[at_] == 'E')) {
            ++at_;
            if (at_ < text_.size() && (text_[at_] == '+' || text_[at_] == '-'))
                ++at_;
            if (!digits())
                return false;
        }
        return true;
    }
    static bool hexadecimal(char c) {
        return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F');
    }

    std::string_view text_;
    std::size_t at_{};
};

[[nodiscard]] inline std::optional<float> as_number(std::string_view raw) {
    float value{};
    const auto end = raw.data() + raw.size();
    const auto [stop, error] = std::from_chars(raw.data(), end, value);
    if (error != std::errc{} || stop != end || !std::isfinite(value))
        return std::nullopt;
    return value;
}
[[nodiscard]] inline std::optional<std::string_view> as_text(std::string_view raw) {
    if (raw.size() < 2 || raw.front() != '"')
        return std::nullopt;
    return raw.substr(1, raw.size() - 2);
}
// False when something in the list is not a number or it is longer than `most`.
[[nodiscard]] inline bool as_numbers(std::string_view raw, std::vector<float> &out, std::size_t most) {
    return Reader(raw).array([&](std::string_view item) {
        const auto value = as_number(item);
        if (!value || out.size() == most)
            return false;
        out.push_back(*value);
        return true;
    });
}

// Text inside quotes, from UTF-8.
[[nodiscard]] inline std::string quoted(std::string_view text) {
    constexpr char digits[] = "0123456789abcdef";
    std::string result = "\"";
    for (const char character : text) {
        const auto c = static_cast<unsigned char>(character);
        if (c < 32) {
            result += "\\u00";
            result += digits[c >> 4];
            result += digits[c & 15];
            continue;
        }
        if (c == '"' || c == '\\')
            result += '\\';
        result += character;
    }
    return result + '"';
}

} // namespace elite_pen::json
