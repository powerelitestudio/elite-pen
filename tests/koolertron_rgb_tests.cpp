#include "koolertron_rgb.hpp"
#include <iostream>

int main() {
    using namespace elite_pen;
    using namespace elite_pen::win::kool_rgb;
    unsigned checks = 0;
    for (unsigned command = 0; command < 256; ++command) {
        const bool expected = command == 5 || command == 10 || command == 11 ||
                              command == 18 || command == 19;
        if (permitted(static_cast<unsigned char>(command)) != expected) return 1;
        ++checks;
    }
    if (led_color(kBlack) != Color{0,0,0,255}) return 2;
    if (led_color(Color{0,0,0,255}) != Color{0,0,0,255}) return 3;
    // Dark custom colors must not accidentally be treated as black.
    for (auto color : {Color{0,0,24,255}, Color{24,0,0,255}, Color{0,24,0,255},
                       Color{255,255,255,255}}) {
        if (led_color(color) != color) return 4;
        ++checks;
    }
    const auto red = led_color(Color{239,68,68,255});
    const auto pink = led_color(Color{255,105,180,255});
    if (red.r != 239 || red.g >= 25 || red.b >= 25) return 5;
    if (pink.r != 255 || pink.b <= 90 || pink.b <= red.b * 4) return 6;
    std::cout << checks + 4 << " lighting boundary checks passed\n";
}
