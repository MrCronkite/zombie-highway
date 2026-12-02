#pragma once
#include <algorithm>

// Одна проекция для дороги, целей и выстрелов. Y мира растёт вперёд по дороге.
struct ChaseCamera {
    static constexpr int horizon = 555;
    // Поднимаем горизонт, сохраняя прежнюю высоту машины (y = 100).
    static constexpr float perspectiveHeight = 145000.f + (horizon - 520) * 345.f;
    float carX;
    float scale(float y) const { return 500.f / std::max(120.f, y + 245.f); }
    float x(float worldX, float y) const {
        return 400.f + (worldX - carX) * scale(y);
    }
    float screenY(float y) const { return horizon - (perspectiveHeight / 500.f) * scale(y); }
    float groundY(float screen) const { return perspectiveHeight / (horizon - screen) - 245.f; }
};
