#include "raylib.h"

#include "BoardView.h"
#include "EventHandler.h"
#include "MockFPGA.h"

#include "MoveHistoryView.h"
#include "SerialPort.h"

#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <exception>
#include <optional>
#include <string>
#include <string_view>

namespace {

std::optional<xiangqi::InputAction> ToInputAction(int key) {
    using xiangqi::InputAction;

    switch (key) {
        case KEY_UP:    return InputAction::Up;
        case KEY_DOWN:  return InputAction::Down;
        case KEY_LEFT:  return InputAction::Left;
        case KEY_RIGHT: return InputAction::Right;
        case KEY_ENTER: return InputAction::Confirm;
        case KEY_R:     return InputAction::Reset;
        default:        return std::nullopt;
    }
}

}

int main(int argc, char** argv) {
    const bool keyboardMode = argc == 2 && std::string_view(argv[1]) == "--keyboard";
    std::string portName = "COM4";
    if (argc == 3 && std::string_view(argv[1]) == "--serial") {
        portName = argv[2];
    } else if (argc != 1 && !keyboardMode) {
        std::fprintf(stderr, "Usage: xiangqi_pc [--serial COMn | --keyboard]\n");
        return 1;
    }

    std::optional<xiangqi::SerialPort> serial;
    try {
        if (!keyboardMode) {
            serial.emplace(portName, 115200);
        }
    } catch (const std::exception& error) {
        std::fprintf(stderr, "%s: %s\n", portName.c_str(), error.what());
        return 1;
    }

    InitWindow(1400, 900, keyboardMode ? "Xiangqi - Keyboard" : "Xiangqi - FPGA");
    SetTargetFPS(60);

    const Font historyFont = xiangqi::LoadMoveHistoryFont();
    float historyRowsFromBottom = 0.0f;

    xiangqi::AppState app;
    xiangqi::MockFpga mock;
    if (keyboardMode) {
        for (const auto& event : mock.InitialEvents()) {
            xiangqi::HandleFpgaEvent(app, event);
        }
    }

    std::uint8_t bytes[256]{};
    while (!WindowShouldClose()) {
        if (serial) {
            const std::size_t count = serial->Read(bytes, sizeof bytes);
            for (std::size_t i = 0; i < count; ++i) {
                std::printf("RX: %02X\n", static_cast<unsigned>(bytes[i]));
                const auto events = mock.ReceiveByte(bytes[i]);
                if (!app.boardSynchronized &&
                    std::none_of(events.begin(), events.end(), [](const xiangqi::FpgaEvent& event) {
                        return event.type == xiangqi::FpgaEventType::GameReset;
                    })) {
                    continue;
                }
                for (const auto& event : events) {
                    xiangqi::HandleFpgaEvent(app, event);
                }
            }
        } else {
            while (const int key = GetKeyPressed()) {
                const auto action = ToInputAction(key);
                if (action) {
                    for (const auto& event : mock.Press(*action)) {
                        xiangqi::HandleFpgaEvent(app, event);
                    }
                }
            }
        }

        BeginDrawing();
        ClearBackground(RAYWHITE);

        xiangqi::DrawXiangqiBoard(historyFont);
        if (app.boardSynchronized) {
            xiangqi::DrawPieces(app.board, historyFont);
            xiangqi::DrawCursor(app.cursor);
            if (app.hasSelection) {
                const auto& selected = app.selectedPosition;
                const Vector2 center = xiangqi::BoardToScreen(selected.row, selected.col);
                DrawCircleLinesV(center, 35.0f, RED);
                DrawText(TextFormat("Selected: (%d, %d)", selected.row, selected.col),
                         20, 45, 20, RED);
            }
            DrawText(TextFormat("Pieces: %d", app.board.CountPieces()), 20, 75, 20, DARKGRAY);
        }

        const char* instructions = serial ? "FPGA keys / S6: reset and sync"
                                          : "Arrows: move cursor / Enter: confirm / R: reset";
        DrawText(instructions, 20, 15, 20, DARKGRAY);
        xiangqi::DrawMoveHistoryPanel(app, serial.has_value(), historyFont, historyRowsFromBottom);

        EndDrawing();
    }

    if (historyFont.texture.id != 0 && historyFont.texture.id != GetFontDefault().texture.id) {
        UnloadFont(historyFont);
    }

    CloseWindow();
    return 0;
}
