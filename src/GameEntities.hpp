#pragma once
#include <algorithm>
#include "RoadDepth.hpp"

// Общие типы игрового мира не зависят от Cocoa.
enum class Weapon { Basic, Double, Shotgun, Flamethrower, Rocket, Laser };
namespace FlameShot {
    inline constexpr float speed = 1500.f;
    inline constexpr float lifetime = (RoadDepth::shotLimit - RoadDepth::projectileStart) / speed;
}
enum class Ammo { Normal, Piercing, Fire, Slow };
enum class ZombieType { Normal, Fast, Armored, Boss };
struct Zombie {
    float x, y, speed;
    int hp;
    float hitTime = 0;
    int maxHP = 3;
    float velocityX = 0;
    ZombieType type = ZombieType::Normal;
    unsigned long long id = 0;
    float burnTime = 0, burnTick = 0, slowTime = 0;
    int bossPhase = 3;
    float phaseShield = 0, attackCooldown = 1;
    float runCycle = 0;
    int burnDamage = 1;
    void ignite(float duration, int damage = 1) {
        if (burnTime <= 0) { burnTick = .4f; burnDamage = damage; }
        burnTime = std::max(burnTime,duration);
        burnDamage = std::max(burnDamage,damage);
    }
};
struct FallenZombie {
    ZombieType type;
    float x, roadY, fallenAt, side;
};
struct Bullet { float x, y; float speed = 520; bool piercing = false; unsigned long long firstHit = 0; float vx = 0, life = 2; Weapon weapon = Weapon::Basic; Ammo ammo = Ammo::Normal; float previousY = 0; };
struct Tracer {
    static constexpr float duration = .14f;
    float carX, laneOffset, endY;
    bool hit;
    float time = duration;
};
struct Casing {
    static constexpr float flight = .31f;
    static constexpr float bounce = .16f;
    static constexpr float forwardSpeed = 155.f;
    float x, roadY, emittedAt, side;

    float groundY(float age, float distance) const {
        return roadY + forwardSpeed * std::clamp(age,0.f,flight) - distance;
    }
};
struct Impact {
    static constexpr float duration = .44f;
    float x, y;
    bool fatal, boss;
    float time = duration;
};
struct BloodStain {
    float x, roadY, createdAt, size;
};
struct DamageText { float x, y, time; int amount; bool critical = false; };
struct Obstacle { float x, y; };
enum class PickupType { Repair, RapidFire, Coins };
struct Pickup { float x, y; PickupType type; };
