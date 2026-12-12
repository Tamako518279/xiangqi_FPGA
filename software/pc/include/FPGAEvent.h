#pragma once

#include "Board.h"
#include "ClockSnapshot.h"
#include "GameResult.h"
#include "Position.h"

#include <optional>
#include "Moverecord.h"

namespace xiangqi {

enum class FpgaEventType {
    CursorChanged,
    SelectionChanged,
    BoardState,
    MoveResult,
    GameReset,
    GameEnded,
    ClockUpdated
};

struct FpgaEvent {
    FpgaEventType type;
    Position position{};
    bool selected = false;
    std::optional<Board> snapshot{};
    std::optional<MoveRecord> moveRecord{};
    std::optional<GameResult> gameResult{};
    std::optional<ClockSnapshot> clock{};
};

}
