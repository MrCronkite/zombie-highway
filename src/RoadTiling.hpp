#pragma once

// Соседние копии отражаются по вертикали: их общие края совпадают пиксель в пиксель.
inline bool roadTileFlipped(int tileIndex) { return (tileIndex & 1) != 0; }
