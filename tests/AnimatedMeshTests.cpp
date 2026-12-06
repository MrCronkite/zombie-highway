#include <cstddef>
#include "../src/AnimatedMesh.hpp"
#include <cassert>
#include <vector>

int main() {
    AnimatedMesh mesh;
    assert(mesh.load("assets/boss_3d/boss.mesh"));
    auto frame = [&](float time, float heading) {
        auto rgba = mesh.render(time, heading);
        return std::vector<unsigned char>(rgba, rgba + AnimatedMesh::size * AnimatedMesh::size * 4);
    };
    auto first = frame(0, 0);
    int visible = 0;
    for (size_t i = 3; i < first.size(); i += 4) visible += first[i] != 0;
    assert(visible > 1000 && visible < AnimatedMesh::size * AnimatedMesh::size);
    assert(first != frame(.04f, 0));
    assert(first != frame(0, .5f));
    assert(first == frame(1, 0));

    // Обе текстуры загружаются новым форматом и совмещаются со старой сеткой оружия.
    assert(mesh.load("assets/vehicle/car.mesh"));
    auto redBody = frame(0, 0);
    assert(mesh.load("assets/vehicle/car_blue.mesh"));
    auto blueBody = frame(0, 0);
    assert(redBody != blueBody);
    for (const char *name : {"assets/vehicle/machine_gun.mesh", "assets/vehicle/twin.mesh", "assets/vehicle/scatter.mesh"}) {
        AnimatedMesh module;
        AnimatedMesh body = mesh;
        assert(module.load(name));
        assert(body.attachStatic(module, {0,0,.17f}));
        assert(body.render(0,0));
    }
    assert(mesh.load("assets/fast_zombie/run.mesh"));
    auto runner = frame(0, 0);
    assert(runner != frame(.5f, 0));
    assert(runner == frame(2, 0));
    assert(mesh.load("assets/fast_zombie/hit.mesh"));
    assert(runner != frame(0, 0));
}
