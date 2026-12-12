#pragma once

#include "raylib.h"

namespace xiangqi {

struct AppState;

Font LoadMoveHistoryFont();

void DrawMoveHistoryPanel(const AppState& app, bool serialMode,
                          Font font, float& rowsFromBottom);

}
