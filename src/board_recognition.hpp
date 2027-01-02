#pragma once
#include "elite_pen/core.hpp"
#include <memory>
#include <string>
#include <vector>

namespace elite_pen::win {
struct BoardRecognition {
    std::wstring text, recognizer, error;
    std::vector<std::wstring> alternates{}; // The first one is text. Only when asked for.
};
struct RecognitionHint {
    bool number{};    // Prefers digits; a recogniser without that help reads as usual.
    int alternates{}; // The most readings wanted.
};
// Keeps the recogniser of Windows open: choosing it takes half a second and reading, a few
// milliseconds. Needs a COM apartment and always the same thread.
class InkReader {
  public:
    InkReader();
    ~InkReader();
    [[nodiscard]] BoardRecognition read(const std::vector<std::vector<PointF>> &strokes, RecognitionHint hint = {});

  private:
    struct Open;
    std::unique_ptr<Open> open_;
};
// Owns its COM apartment. Call on a worker, never on the input/render thread.
[[nodiscard]] BoardRecognition recognize_board_ink(const std::vector<std::vector<PointF>> &strokes);
} // namespace elite_pen::win
