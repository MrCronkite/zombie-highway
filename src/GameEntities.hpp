#pragma once
#include <algorithm>
#include "RoadDepth.hpp"

// Общие типы игрового мира не зависят от Cocoa.
enum class Weapon { Basic, Double, Shotgun };
inline constexpr int weaponCount = static_cast<int>(Weapon::Shotgun) + 1;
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
    void ignite(float duration) {
        if (burnTime <= 0) burnTick = .4f;
        burnTime = std::max(burnTime,duration);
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
    float slope = 0;
    bool pellet = false;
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
