#pragma once

// Соседние копии отражаются, поэтому в стыке повторяется одна и та же строка.
inline int roadTextureRow(int row, int height) {
    int period = 2 * height;
    int position = row % period;
    if (position < 0) position += period;
    return position < height ? position : period - 1 - position;
}
