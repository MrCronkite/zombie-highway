#include "Game.hpp"
#include "RoadDepth.hpp"

// Создание снарядов и обработка лазерного луча.
void Game::shoot() {
        if (carHP <= 0 || upgradeMenu || cooldown > 0 || (weapon == Weapon::Laser && laserLock > 0)) return;
        if (weapon == Weapon::Laser) { laserHeat += .2f; if (laserHeat >= 1.f) { laserLock = 2.f; laserHeat = 0; } }
        if (weapon == Weapon::Laser) {
            // Луч наносит урон всем целям на линии в момент каждого импульса.
            laserBeamX = carX; laserBeamTime = shotInterval() * 1.5f + .04f;
            for (auto it = zombies.begin(); it != zombies.end();) {
                if (it->y >= 125 && it->phaseShield <= 0 && std::abs(it->x-carX) < (it->type == ZombieType::Boss ? 80 : 17)) {
                    ++hits; it->hitTime = .22f;
                    if (ammo == Ammo::Fire) { if (it->burnTime <= 0) it->burnTick = .5f; it->burnTime = 2; }
                    if (ammo == Ammo::Slow) it->slowTime = 2;
                    damageTexts.push_back({it->x, it->y, .8f, it->hp});
                    it->hp = 0; // Лазер снимает одну фазу босса или уничтожает обычного врага.
                    const bool fatal = defeated(*it);
                    recordImpact(it->x, it->y, fatal, it->type == ZombieType::Boss);
                    if (fatal) { ++score; grantCoins(it->type == ZombieType::Boss ? 10 : 1); it = zombies.erase(it); continue; }
                }
                ++it;
            }
            ++shotsFired; cooldown = shotInterval() * 1.5f; flashTime = .12f;
            return;
        }
        if (weapon == Weapon::Double) { shootTwin(); return; }
        auto addBullet = [&](float x, float vx, float speed, float life) {
            Bullet b{x, 155, speed, ammo == Ammo::Piercing || (weapon == Weapon::Basic && machineSkills[6] > 0)};
            b.vx = vx; b.life = life; b.weapon = weapon; b.ammo = ammo; b.previousY = b.y;
            bullets.push_back(b);
        };
        switch (weapon) {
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

void Game::shootTwin() {
    constexpr float startY = 155, endOfRoad = RoadDepth::shotLimit;
    const int damage = twinDamage();
    const int penetrations = ammo == Ammo::Piercing ? 2 : 1;
    for (float offset : {-12.f, 12.f}) {
        const float lane = carX + offset;
        float endY = endOfRoad;
        bool hit = false;
        // Выбираем ближайшую цель по входу в её область попадания.
        // Маркер индекса нужен, если первый противник пережил бронебойное попадание.
        size_t previous = zombies.size();
        for (int pass = 0; pass < penetrations; ++pass) {
            size_t closest = zombies.size();
            float entry = endOfRoad;
            for (size_t i = 0; i < zombies.size(); ++i) {
                const auto &z = zombies[i];
                float halfWidth = z.type == ZombieType::Boss ? 80 : 17;
                float halfDepth = z.type == ZombieType::Boss ? 85 : 27;
                if (i == previous || z.phaseShield > 0 || std::abs(lane-z.x) >= halfWidth ||
                    z.y + halfDepth < startY) continue;
                float contact = std::max(startY, z.y-halfDepth);
                if (contact < entry) { closest = i; entry = contact; }
            }
            if (closest == zombies.size()) { endY = endOfRoad; break; }
            auto &target = zombies[closest];
            ++hits;
            target.hitTime = .22f;
            if (ammo == Ammo::Fire) {
                if (target.burnTime <= 0) target.burnTick = .5f;
                target.burnTime = 2;
            }
            if (ammo == Ammo::Slow) target.slowTime = 2;
            damageTexts.push_back({target.x, target.y, .8f, damage});
            target.hp -= damage;
            endY = std::clamp(target.y, startY, endOfRoad);
            hit = true;
            const bool fatal = defeated(target);
            recordImpact(lane, endY, fatal, target.type == ZombieType::Boss);
            if (fatal) {
                ++score;
                grantCoins(target.type == ZombieType::Boss ? 10 : 1);
                zombies.erase(zombies.begin() + closest);
                previous = zombies.size();
            } else previous = closest;
        }
        tracers.push_back({carX, offset, endY, hit && endY < endOfRoad});
        casings.push_back({carX + offset*1.6f, distance + 112.f, animationTime,
                           offset < 0 ? -1.f : 1.f});
    }
    ++shotsFired;
    recoilTime = .09f;
    cooldown = std::max(.35f, 4.f * shotInterval());
}
