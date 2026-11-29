#pragma once

#include "FPGAEvent.h"

#include <cstdint>
#include <vector>
#include "Moverecord.h"
#include <cstddef>

namespace xiangqi {

enum class InputAction {
    Up,
    Down,
    Left,
    Right,
    Confirm,
   Reset
};

class MockFpga {
public:
    std::vector<FpgaEvent> InitialEvents() const;
    std::vector<FpgaEvent> Press(InputAction action);
    std::vector<FpgaEvent> ReceiveByte(std::uint8_t byte);

private:
    Board board_;
    Position cursor_{BOARD_ROWS - 1, 0};
    Position selectedPosition_{};
    MoveRecord move;

    std::vector<FpgaEvent> MoveCursor(int rowChange, int colChange);
    std::vector<FpgaEvent> Confirm();

    std::uint8_t frame_[8]{};
    std::size_t frameSize_ = 0;
    std::optional<std::vector<FpgaEvent>> ParseFrame();
};

}