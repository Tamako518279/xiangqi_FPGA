#pragma once

#include "Piece.h"

#include <cstdint>

namespace xiangqi {

struct ClockSnapshot {
    std::uint8_t redSeconds;
    std::uint8_t blackSeconds;
    Side sideToMove;
};

}
