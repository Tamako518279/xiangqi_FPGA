#include "MockFPGA.h"

#include <algorithm>

namespace xiangqi {

std::vector<FpgaEvent> MockFpga::InitialEvents() const {
    return {
        {FpgaEventType::BoardState, {}, false, board_},
        {FpgaEventType::CursorChanged, cursor_},
        {FpgaEventType::SelectionChanged}
    };
}

std::vector<FpgaEvent> MockFpga::Press(InputAction action) {
    switch (action) {
        case InputAction::Up:    return MoveCursor(-1, 0);
        case InputAction::Down:  return MoveCursor(1, 0);
        case InputAction::Left:  return MoveCursor(0, -1);
        case InputAction::Right: return MoveCursor(0, 1);
        case InputAction::Confirm: return Confirm();
        case InputAction::Reset: {
             board_.Reset();
             cursor_ = {BOARD_ROWS - 1, 0};
             selectedPosition_ = {};

             auto events = InitialEvents();  // 开局棋盘、光标位置、未选中
             events.push_back({FpgaEventType::GameReset});
             return events;
}
    }
    return {};
}

std::vector<FpgaEvent> MockFpga::ReceiveByte(std::uint8_t byte) {
    frame_[frameSize_] = byte;
    ++frameSize_;
if (frameSize_ < sizeof frame_) {
    return {};
}

auto result = ParseFrame();
if (result.has_value()) {
    frameSize_ = 0;
    return *result;
}

    // 当前 8 个字节无效，保留后 7 个，从下一个位置继续找帧头。
    for (std::size_t i = 1; i < sizeof frame_; ++i) {
        frame_[i - 1] = frame_[i];
    }
    --frameSize_;
    return {};
}

std::optional<std::vector<FpgaEvent>> MockFpga::ParseFrame() {//使用的所有变量都是类的私有变量，所以无需传入参数
    // 下标 0、1 是帧头，2是TYPE，4是LEN。
    if (frame_[0] != 0xAA || frame_[1] != 0x55 ||frame_[4] != 0x02) {
        return {};
    }

    // 累加 TYPE、SEQ、LEN 和两个载荷字节。
    std::uint8_t checksum = 0;
    for (std::size_t i = 2; i < 7; ++i) {
        checksum += frame_[i];
    }

    if (checksum != frame_[7]) 
    {
        return {};
    }

    if(frame_[2] == 0x01)
    {
    
    cursor_ = {frame_[5], frame_[6]};
    std::vector<FpgaEvent> events = {{FpgaEventType::CursorChanged, cursor_}};
    return events;
    }

    else if (frame_[2] == 0x02) {
        int result_code_0 = frame_[5] / 128;
        int result_code_1 = frame_[6] / 128;
        int result_code = result_code_0 * 2 + result_code_1;
        int result_addr0 = frame_[5] % 128;
        int result_addr1 = frame_[6] % 128;
        if(result_code == 0 || result_addr0 >= 90 || result_addr1 >= 90)
        {
            return {};
        }
        switch (result_code) {
            case 1: //选中或改选
            {
                int cursor_row = result_addr0 / 9;
                int cursor_col = result_addr0 % 9;
                selectedPosition_ = {cursor_row, cursor_col};
                return std::vector<FpgaEvent> {{FpgaEventType::SelectionChanged, selectedPosition_, true}};
            
            }
            case 2://取消选中
            {
                selectedPosition_ = {};
                return std::vector<FpgaEvent> {{FpgaEventType::SelectionChanged}};
            }
            case 3://成功落子
            {
                int from_row = result_addr0 / 9;
                int from_col = result_addr0 % 9;
                int to_row = result_addr1 / 9;
                int to_col = result_addr1 % 9;
                const Position from{from_row, from_col};
                const Position to{to_row, to_col};
                const auto& source = board_.GetPiece(from.row, from.col);
                const auto& target = board_.GetPiece(to.row, to.col);
        
                if (!source) {
                    return std::vector<FpgaEvent>{};
                }
                const MoveRecord record{from, to, *source, target};
                if (!board_.MovePieces(from.row, from.col, to.row, to.col)) {
                    return std::vector<FpgaEvent>{};
                }
                move = record;
                FpgaEvent moveEvent{FpgaEventType::MoveResult};
                moveEvent.moveRecord = record;
                selectedPosition_ = {};
                return std::vector<FpgaEvent> {
                    moveEvent,
                    {FpgaEventType::BoardState, {}, false, board_},
                    {FpgaEventType::SelectionChanged}
                };
            }
            default:
                return {};
        }
            
        }
    

    else if (frame_[2] == 0x04) {
        // 第一个字节的最高位是行棋方，第二个字节的最高位保留为 0。
        if (frame_[6] & 0x80) {
            return std::nullopt;
        }
        FpgaEvent event{FpgaEventType::ClockUpdated};
        event.clock = ClockSnapshot{
            static_cast<std::uint8_t>(frame_[5] & 0x7F),
            frame_[6],
            (frame_[5] & 0x80) ? Side::Black : Side::Red
        };
        return std::vector<FpgaEvent>{event};
    }
    else if (frame_[2] == 0x05) {
        const auto winner = frame_[5];
        const auto reason = frame_[6];
        if (winner > 1 ||
            reason < static_cast<std::uint8_t>(GameEndReason::Timeout) ||
            reason > static_cast<std::uint8_t>(GameEndReason::Capture)) {
            return std::nullopt;
        }

        selectedPosition_ = {};
        FpgaEvent event{FpgaEventType::GameEnded};
        event.gameResult = GameResult{
            winner == 0 ? Side::Red : Side::Black,
            static_cast<GameEndReason>(reason)
        };
        return std::vector<FpgaEvent>{event};
    }
    else if(frame_[2] == 0x03)
   {
      board_.Reset();
      cursor_ = {BOARD_ROWS - 1, 0};
      selectedPosition_ = {};

      auto events = InitialEvents();  // 开局棋盘、光标位置、未选中
      events.push_back({FpgaEventType::GameReset});
      return events;
    }
      else
    {
        return std::nullopt;
    }
}

std::vector<FpgaEvent> MockFpga::MoveCursor(int rowChange, int colChange) {
    Position next{
        std::clamp(cursor_.row + rowChange, 0, BOARD_ROWS - 1),//clamp的作用是当值超出边界时，返回最近的边界值
        std::clamp(cursor_.col + colChange, 0, BOARD_COLS - 1)
    };
    if (next.row == cursor_.row && next.col == cursor_.col) {
        return {};
    }
    cursor_ = next;
    return {{FpgaEventType::CursorChanged, cursor_}};//MoveCursor实际上跟CursorChanged是等价的
    //只不过为了将Press返回值的形式统一为一个事件表，同时进行位置移动判断，又进行了一次封装
}

std::vector<FpgaEvent> MockFpga::Confirm() {
    const auto& target = board_.GetPiece(cursor_.row, cursor_.col);
    if (selectedPosition_.row == -1) {//如果没有已经选择的棋子
        if (!target) {//如果选择的位置没有棋子，这里返回的是std::optional<Piece>的空指针
            return {};
        }
        selectedPosition_ = cursor_;//第一次选择成功
        return {{FpgaEventType::SelectionChanged, selectedPosition_, true}};
    }

    const Position from = selectedPosition_;//已经选择过棋子
    const auto& source = board_.GetPiece(from.row, from.col);
    if (!source || (from.row == cursor_.row && from.col == cursor_.col)) {
        selectedPosition_ = {};
        return {{FpgaEventType::SelectionChanged}};//选择的位置与上次相同，取消选中
    }

    if (target && target->side == source->side) {
        selectedPosition_ = cursor_;
        return {{FpgaEventType::SelectionChanged, selectedPosition_, true}};
    }//新选择位置的棋子的阵营与之前相同，改变选中对象

     const MoveRecord record{from, cursor_, *source, target};
    
     if (!board_.MovePieces(from.row, from.col, cursor_.row, cursor_.col)) {
        return {};
    }
//上面枚举了所有移动失败的情况，下面的代码只有在移动成功时执行
    
    move = record;
    
    FpgaEvent moveEvent{FpgaEventType::MoveResult};
    moveEvent.moveRecord = record;
    
    selectedPosition_ = {};
    return {
        moveEvent,
        {FpgaEventType::BoardState, {}, false, board_},//更新棋盘状态
        {FpgaEventType::SelectionChanged}//更新为未选中状态
    };
    
}
}
