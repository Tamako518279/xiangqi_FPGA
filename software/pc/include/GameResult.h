#pragma once

#include "Piece.h"

#include <cstdint>

namespace xiangqi {

enum class GameEndReason : std::uint8_t {
    Timeout = 1,
    Facing = 2,
    Capture = 3
};

struct GameResult {
    Side winner;
    GameEndReason reason;
};

}
