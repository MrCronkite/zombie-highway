#include "AnimatedMesh.hpp"
#include <algorithm>
#include <cmath>
#include <fstream>
#include <limits>

bool AnimatedMesh::load(const char *path) {
    std::ifstream f(path, std::ios::binary | std::ios::ate);
    const auto length = f.tellg();
    f.seekg(0);
    char magic[4];
    uint32_t vertices, faces, frames;
    auto read = [&](auto *dst, size_t count) {
        return bool(f.read(reinterpret_cast<char *>(dst), sizeof(*dst) * count));
    };
    if (!read(magic, 4)) return false;
    bool textured = std::string(magic, 4) == "ZHM2";
    if ((!textured && std::string(magic, 4) != "ZHM1") ||
        !read(&vertices, 1) || !read(&faces, 1) || !read(&frames, 1) ||
        !vertices || !faces || !frames || vertices > 100000 || faces > 200000 || frames > 120)
        return false;
    size_t samples = size_t(vertices) * frames;
    AnimatedMesh model;
    size_t expected = 16 + faces*sizeof(Triangle) + vertices*sizeof(Color) + samples*sizeof(Point);
    if (textured) {
        if (!read(&model.textureWidth, 1) || !read(&model.textureHeight, 1) ||
            model.textureWidth < 2 || model.textureWidth > 4096 ||
            model.textureHeight < 2 || model.textureHeight > 4096) return false;
        expected += 8 + vertices*sizeof(Point) + size_t(model.textureWidth)*model.textureHeight*sizeof(Color);
    }
    if (length != std::streamoff(expected)) return false;
    model.triangles.resize(faces);
    model.colors.resize(vertices);
    model.poses.resize(samples);
    if (!read(model.triangles.data(), faces) || !read(model.colors.data(), vertices) ||
        !read(model.poses.data(), samples)) return false;
    if (textured) {
        model.textureCoords.resize(vertices);
        model.texture.resize(size_t(model.textureWidth)*model.textureHeight);
        if (!read(model.textureCoords.data(), vertices) || !read(model.texture.data(), model.texture.size())) return false;
        for (auto uv : model.textureCoords)
            if (!(uv.x >= 0 && uv.x <= 1 && uv.y >= 0 && uv.y <= 1 && uv.z >= 0 && uv.z <= 1)) return false;
    }
    for (const auto &face : model.triangles)
        if (*std::max_element(face.begin(), face.end()) >= vertices) return false;
    for (auto p : model.poses)
        if (!(std::abs(p.x)<=2 && std::abs(p.y)<=2 && std::abs(p.z)<=2)) return false;
    model.projected.resize(vertices);
    *this = std::move(model);
    return true;
}

bool AnimatedMesh::attachStatic(const AnimatedMesh &part, std::array<float, 3> offset) {
    if (poses.empty() || part.poses.empty() || poses.size() != colors.size() ||
        part.poses.size() != part.colors.size()) return false;
    uint32_t base = static_cast<uint32_t>(poses.size());
    for (auto point : part.poses)
        poses.push_back({point.x + offset[0], point.y + offset[1], point.z + offset[2]});
    for (auto face : part.triangles) {
        for (auto &index : face) index += base;
        triangles.push_back(face);
    }
    if (!texture.empty()) textureCoords.resize(poses.size(), {0,0,0});
    colors.insert(colors.end(), part.colors.begin(), part.colors.end());
    projected.resize(poses.size());
    return true;
}

const unsigned char *AnimatedMesh::render(double seconds, float heading, int resolution, float pitch) {
    if (poses.empty() || resolution < 1 || resolution > 2048) return nullptr;
    pixels.resize(resolution * resolution * 4);
    depth.resize(resolution * resolution);
    std::fill(pixels.begin(), pixels.end(), 0);
    std::fill(depth.begin(), depth.end(), -std::numeric_limits<float>::infinity());
    const size_t count = projected.size(), frames = poses.size() / count;
    double time = std::fmod(std::max(seconds, 0.0) * 12, frames);
    const Point *a = poses.data() + size_t(time) * count;
    const Point *b = poses.data() + ((size_t(time) + 1) % frames) * count;
    float t = time - size_t(time), cs = std::cos(heading), sn = std::sin(heading);
    const float cosPitch = std::cos(pitch), sinPitch = std::sin(pitch);
    for (size_t i = 0; i < count; ++i) {
        float x = a[i].x + t*(b[i].x-a[i].x);
        float y = a[i].y + t*(b[i].y-a[i].y);
        float z = a[i].z + t*(b[i].z-a[i].z);
        float tippedY = y*cosPitch - z*sinPitch;
        z = y*sinPitch + z*cosPitch;
        y = tippedY;
        float forward = x*sn + y*cs;
        // Ортографическая камера смотрит спереди и немного сверху.
        projected[i] = {resolution*(.5f-.88f*(x*cs-y*sn)), resolution*(.5f-.88f*(.84f*z-.54f*forward)),
                        .54f*z+.84f*forward};
    }
    for (const auto &face : triangles) {
        bool useTexture = !texture.empty() && (textureCoords[face[0]].z + textureCoords[face[1]].z + textureCoords[face[2]].z > 0);
        auto p = projected[face[0]], q = projected[face[1]], r = projected[face[2]];
        float dx = q.x-p.x, dy = q.y-p.y, ex = r.x-p.x, ey = r.y-p.y;
        float area = dx*ey-dy*ex;
        if (std::abs(area) < .0001f) continue;
        float inverse = 1.f/area;
        int left = std::max(0, int(std::min({p.x,q.x,r.x})));
        int right = std::min(resolution-1, int(std::max({p.x,q.x,r.x})));
        int top = std::max(0, int(std::min({p.y,q.y,r.y})));
        int bottom = std::min(resolution-1, int(std::max({p.y,q.y,r.y})));
        for (int y = top; y <= bottom; ++y) for (int x = left; x <= right; ++x) {
            float sx = x+.5f-p.x, sy = y+.5f-p.y;
            float u = (sx*ey-sy*ex)*inverse, v = (dx*sy-dy*sx)*inverse, w = 1-u-v;
            if (u<0 || v<0 || w<0) continue;
            int index = y*resolution+x;
            float z = w*p.z + u*q.z + v*r.z;
            if (z <= depth[index]) continue;
            depth[index] = z;
            for (int k = 0; k < 3; ++k)
                pixels[index*4+k] = std::clamp(w*colors[face[0]][k] + u*colors[face[1]][k] + v*colors[face[2]][k], 0.f, 255.f);
            if (useTexture) {
                auto a = textureCoords[face[0]], b = textureCoords[face[1]], c = textureCoords[face[2]];
                float tx = std::clamp(w*a.x+u*b.x+v*c.x,0.f,1.f)*(textureWidth-1);
                float ty = std::clamp(w*a.y+u*b.y+v*c.y,0.f,1.f)*(textureHeight-1);
                int ix = std::min(int(tx),int(textureWidth)-2), iy = std::min(int(ty),int(textureHeight)-2);
                float fx=tx-ix, fy=ty-iy, blend=std::clamp(w*a.z+u*b.z+v*c.z,0.f,1.f);
                const Color *row=&texture[iy*textureWidth+ix], *next=row+textureWidth;
                for (int k=0;k<3;++k) {
                    float texel=(1-fy)*((1-fx)*row[0][k]+fx*row[1][k])+fy*((1-fx)*next[0][k]+fx*next[1][k]);
                    auto &base=pixels[index*4+k];
                    base=std::clamp(base+blend*(texel-base),0.f,255.f);
                }
            }
            pixels[index*4+3] = 255;
        }
    }
    return pixels.data();
}
