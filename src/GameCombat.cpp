#include "Game.hpp"

// Создание снарядов и обработка лазерного луча.
void Game::shoot() {
        if (carHP <= 0 || upgradeMenu || cooldown > 0 || (weapon == Weapon::Laser && laserLock > 0)) return;
        if (weapon == Weapon::Laser) { laserHeat += .2f; if (laserHeat >= 1.f) { laserLock = 2.f; laserHeat = 0; } }
        if (weapon == Weapon::Laser) {
            // Луч наносит урон всем целям на линии в момент каждого импульса.
            laserBeamX = carX; laserBeamTime = shotInterval() * 1.5f + .04f;
            for (auto it = zombies.begin(); it != zombies.end();) {
                if (it->y >= 125 && it->phaseShield <= 0 && std::abs(it->x-carX) < (it->type == ZombieType::Boss ? 32 : 17)) {
                    ++hits; it->hitTime = .22f;
                    impacts.push_back({it->x, it->y, .32f});
                    if (ammo == Ammo::Fire) { if (it->burnTime <= 0) it->burnTick = .5f; it->burnTime = 2; }
                    if (ammo == Ammo::Slow) it->slowTime = 2;
                    damageTexts.push_back({it->x, it->y, .8f, it->hp});
                    it->hp = 0; // Лазер снимает одну фазу босса или уничтожает обычного врага.
                    if (defeated(*it)) { ++score; grantCoins(it->type == ZombieType::Boss ? 10 : 1); it = zombies.erase(it); continue; }
                }
                ++it;
            }
            ++shotsFired; cooldown = shotInterval() * 1.5f; flashTime = .12f;
            return;
        }
        auto addBullet = [&](float x, float vx, float speed, float life) {
            Bullet b{x, 155, speed, ammo == Ammo::Piercing || (weapon == Weapon::Basic && machineSkills[6] > 0)};
            b.vx = vx; b.life = life; b.weapon = weapon; b.ammo = ammo; b.previousY = b.y;
            bullets.push_back(b);
        };
        switch (weapon) {
            case Weapon::Double: addBullet(carX-12, 0, bulletSpeed(), 2); addBullet(carX+12, 0, bulletSpeed(), 2); break;
            case Weapon::Shotgun: for (int i=-2; i<=2; ++i) addBullet(carX, i*115.f, bulletSpeed()*.8f, .48f); break;
            case Weapon::Flamethrower: addBullet(carX, 0, 400, .6f); break;
            case Weapon::Rocket: addBullet(carX, 0, 320, 2); break;
            case Weapon::Laser: addBullet(carX, 0, 1150, 2); break;
            default: addBullet(carX, 0, bulletSpeed() * (1.f + .25f * machineSkills[5]), 2); break;
        }
        ++shotsFired;
        recoilTime = .09f;
        if (weapon == Weapon::Rocket) ++rocketsFired;
        cooldown = shotInterval() * (weapon == Weapon::Rocket ? 4.f : weapon == Weapon::Shotgun ? 2.5f : 1.f) / (weapon == Weapon::Basic ? 1.f + .2f * machineSkills[4] : 1.f);
        flashTime = 0.12f;
    }
