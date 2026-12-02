#pragma once
#include <array>
#include <cstdint>
#include <vector>

class AnimatedMesh {
public:
    static constexpr int size = 192;
    bool load(const char *path);
    bool attachStatic(const AnimatedMesh &part, std::array<float, 3> offset);
    // RGBA, строки сверху вниз. Прозрачные пиксели пропускают фон игры.
    const unsigned char *render(double seconds, float heading, int resolution = size, float pitch = 0);

private:
    struct Point { float x, y, z; };
    using Triangle = std::array<uint32_t, 3>;
    using Color = std::array<unsigned char, 3>;
    std::vector<Triangle> triangles;
    std::vector<Color> colors;
    // Координаты проекции и вес текстуры. У навесного оружия остаётся свой цвет.
    std::vector<Point> textureCoords;
    std::vector<Color> texture;
    uint32_t textureWidth = 0, textureHeight = 0;
    std::vector<Point> poses, projected;
    std::vector<unsigned char> pixels;
    std::vector<float> depth;
};
