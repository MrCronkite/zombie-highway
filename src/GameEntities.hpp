#pragma once

// Общие типы игрового мира не зависят от Cocoa.
enum class Weapon { Basic, Double, Shotgun, Flamethrower, Rocket, Laser };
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
};
struct Bullet { float x, y; float speed = 520; bool piercing = false; unsigned long long firstHit = 0; float vx = 0, life = 2; Weapon weapon = Weapon::Basic; Ammo ammo = Ammo::Normal; float previousY = 0; };
struct Impact { float x, y, time; };
struct DamageText { float x, y, time; int amount; bool critical = false; };
struct Obstacle { float x, y; };
enum class PickupType { Repair, RapidFire, Coins };
struct Pickup { float x, y; PickupType type; };
