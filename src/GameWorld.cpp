#include "Game.hpp"
#include "RoadDepth.hpp"

// Появление врагов и обновление игрового мира.
Zombie Game::createZombie(bool boss) {
        std::uniform_real_distribution<float> spawnX(225.f, 575.f);
        std::uniform_real_distribution<float> targetOffset(-110.f, 110.f);
        std::uniform_int_distribution<int> direction(0, 1);
        float x = spawnX(random);
        float deltaX = carX + targetOffset(random) - x;
        // Даже когда цель прямо под зомби, он идёт по диагонали.
        if (std::abs(deltaX) < 80.f) deltaX = (direction(random) ? 80.f : -80.f);
        float vx = std::clamp(deltaX / (RoadDepth::zombieSpawn - 105.f) * 120.f, -100.f, 100.f);
        int base = normalZombieHP(); // Каждые четыре убийства усиливают новых врагов.
        std::uniform_int_distribution<int> kind(0, 9);
        int roll = kind(random);
        ZombieType type = boss ? ZombieType::Boss : (roll < 3 ? ZombieType::Fast : (roll < 5 ? ZombieType::Armored : ZombieType::Normal));
        int health = type == ZombieType::Boss ? base * 20 : type == ZombieType::Armored ? base * 2 : type == ZombieType::Fast ? std::max(1, base - 1) : base;
        float speed = type == ZombieType::Boss ? 115.f : type == ZombieType::Fast ? 335.f : type == ZombieType::Armored ? 145.f : 205.f;
        // Горизонтальная скорость сохраняет направление, но учитывает скорость врага.
        vx *= speed / 120.f;
        return {x, RoadDepth::zombieSpawn, speed, health, 0.f, health, vx, type, nextZombieId++};
    }

void Game::update(float dt) {
        if (carHP <= 0 || upgradeMenu) return;
        dt = std::min(dt, 0.05f);
        if (hitStop > 0) { hitStop = std::max(0.f, hitStop-dt); return; }
        carX = std::clamp(carX + (right - left) * 320.f * dt, 210.f, 590.f);
        distance += 240.f * dt;
        bloodStains.erase(std::remove_if(bloodStains.begin(), bloodStains.end(), [&](const BloodStain &stain) {
            return stain.roadY - distance < -90.f;
        }), bloodStains.end());
        animationTime += dt;
        fallenZombies.erase(std::remove_if(fallenZombies.begin(),fallenZombies.end(),[&](const FallenZombie &body) {
            return body.roadY - distance < -120.f;
        }),fallenZombies.end());
        casings.erase(std::remove_if(casings.begin(),casings.end(),[&](const Casing &casing) {
            return casing.groundY(animationTime-casing.emittedAt,distance) < -70.f;
        }),casings.end());
        waveNotice = std::max(0.f, waveNotice - dt); carDamageFlash = std::max(0.f, carDamageFlash - dt);
        bossWinNotice = std::max(0.f, bossWinNotice - dt);
        bossWarning = std::max(0.f, bossWarning - dt); shakeTime = std::max(0.f, shakeTime - dt); recoilTime = std::max(0.f, recoilTime - dt);
        for (auto &d : damageTexts) d.time -= dt;
        damageTexts.erase(std::remove_if(damageTexts.begin(), damageTexts.end(), [](const DamageText &d) { return d.time <= 0; }), damageTexts.end());
        for (auto &tracer : tracers) tracer.time -= dt;
        tracers.erase(std::remove_if(tracers.begin(), tracers.end(), [](const Tracer &t) { return t.time <= 0; }), tracers.end());
        for (auto &impact : impacts) impact.time -= dt;
        impacts.erase(std::remove_if(impacts.begin(), impacts.end(), [](const Impact &i) { return i.time <= 0; }), impacts.end());
        spawn -= dt;
        if (spawn <= 0 && remainingToSpawn > 0) {
            bool boss = wave % 3 == 0 && remainingToSpawn == 1;
            zombies.push_back(createZombie(boss));
            if (boss) bossWarning = 2;
            --remainingToSpawn;
            spawn += spawnInterval;
        }
        rapidFireTime = std::max(0.f, rapidFireTime - dt);
        laserLock = std::max(0.f, laserLock - dt);
        laserBeamTime = std::max(0.f, laserBeamTime - dt);
        laserHeat = std::max(0.f, laserHeat - dt * .08f);
        obstacleTimer -= dt; pickupTimer -= dt;
        std::uniform_real_distribution<float> lane(225.f, 575.f);
        if (obstacleTimer <= 0) { obstacles.push_back({lane(random), 650}); obstacleTimer = 9; }
        if (pickupTimer <= 0) {
            std::uniform_int_distribution<int> type(0, 2);
            pickups.push_back({lane(random), 650, static_cast<PickupType>(type(random))});
            pickupTimer = 12;
        }
        for (auto &o : obstacles) o.y -= 240.f * dt;
        for (auto &p : pickups) p.y -= 240.f * dt;
        for (auto it = obstacles.begin(); it != obstacles.end();) {
            if (std::abs(it->x - carX) < 38 && std::abs(it->y - 105) < 48) {
                --carHP; ++crashes; carDamageFlash = .35f; shakeTime = .3f; it = obstacles.erase(it);
                if (carHP <= 0) return;
            } else if (it->y < -50) it = obstacles.erase(it); else ++it;
        }
        for (auto it = pickups.begin(); it != pickups.end();) {
            if (std::abs(it->x - carX) < 35 && std::abs(it->y - 105) < 48) {
                if (it->type == PickupType::Repair) carHP = std::min(maxCarHP(), carHP + 1);
                else if (it->type == PickupType::RapidFire) rapidFireTime = 8;
                else grantCoins(3);
                it = pickups.erase(it);
            } else if (it->y < -50) it = pickups.erase(it); else ++it;
        }
        cooldown -= dt;
        flashTime = std::max(0.f, flashTime - dt);
        if (firing) shoot();
        for (auto &bullet : bullets) {
            float travelTime = bullet.weapon == Weapon::Flamethrower
                ? std::clamp(bullet.life,0.f,dt) : dt;
            bullet.previousY = bullet.y;
            bullet.y += bullet.speed * travelTime;
            bullet.x += bullet.vx * travelTime;
            bullet.life -= dt;
        }
        for (auto it = zombies.begin(); it != zombies.end();) {
            auto &z = *it;
            z.hitTime = std::max(0.f, z.hitTime - dt);
            z.phaseShield = std::max(0.f, z.phaseShield - dt);
            z.attackCooldown = std::max(0.f, z.attackCooldown - dt);
            float factor = z.slowTime > 0 ? .5f : 1.f;
            z.slowTime = std::max(0.f, z.slowTime - dt);
            if (z.type == ZombieType::Fast)
                z.runCycle = std::fmod(z.runCycle + z.speed * factor * dt / 128.f, 1.f);
            z.y -= z.speed * factor * dt; z.x += z.velocityX * factor * dt;
            // Босс остаётся в зоне боя и периодически сближается с машиной.
            if (z.type == ZombieType::Boss) z.x = std::clamp(z.x, 210.f, 590.f);
            if (z.type == ZombieType::Boss && z.y < 175) {
                z.y = 175; z.x += std::clamp(carX-z.x, -85.f*dt, 85.f*dt);
                if (std::abs(z.x-carX) < 45 && z.attackCooldown <= 0) {
                    --carHP; ++crashes; carDamageFlash = .35f; shakeTime = .3f; z.attackCooldown = 2;
                }
            }
            if (z.burnTime > 0) {
                z.burnTick -= std::min(dt,z.burnTime);
                z.burnTime = std::max(0.f,z.burnTime-dt);
                if (z.burnTick <= 0) { z.hp -= z.burnDamage; z.burnTick += .5f; }
            }
            if (defeated(z)) { ++score; grantCoins(z.type == ZombieType::Boss ? 10 : 1); it = zombies.erase(it); }
            else ++it;
        }

        // Бронебойная пуля запоминает первую цель, чтобы не нанести ей урон дважды.
        for (auto bullet = bullets.begin(); bullet != bullets.end();) {
            bool consumed = false;
            for (auto zombie = zombies.begin(); zombie != zombies.end();) {
                if (zombie->phaseShield > 0) { ++zombie; continue; }
                if (bullet->firstHit != 0 && zombie->id == bullet->firstHit) { ++zombie; continue; }
                if (std::abs(bullet->x - zombie->x) < (zombie->type == ZombieType::Boss ? 80 : 17) &&
                    bullet->previousY <= zombie->y + (zombie->type == ZombieType::Boss ? 85 : 27) && bullet->y >= zombie->y - (zombie->type == ZombieType::Boss ? 85 : 27)) {
                    ++hits;
                    zombie->hitTime = 0.22f;
                    unsigned long long hitId = zombie->id;
                    if (bullet->weapon == Weapon::Flamethrower) zombie->ignite(3.2f,2);
                    else if (bullet->weapon == Weapon::Basic && machineSkills[7] > 0) zombie->ignite(1.f+machineSkills[7]);
                    else if (bullet->ammo == Ammo::Fire) zombie->ignite(2.f);
                    if (bullet->ammo == Ammo::Slow || (bullet->weapon == Weapon::Basic && machineSkills[8] > 0)) zombie->slowTime = bullet->weapon == Weapon::Basic && machineSkills[8] > 0 ? 1.f + machineSkills[8] : 2.f;
                    int damage = bullet->weapon == Weapon::Flamethrower
                        ? flameDamage() : bulletDamage() * (bullet->weapon == Weapon::Rocket ? 2 : 1);
                    bool critical = false;
                    if (bullet->weapon == Weapon::Basic) {
                        damage += machineSkills[3];
                        std::uniform_int_distribution<int> chance(1, 100);
                        if (chance(random) <= machineSkills[0] * 10) { critical = true; damage *= 2 + machineSkills[1]; }
                    }
                    damageTexts.push_back({zombie->x, zombie->y, .8f, damage, critical});
                    zombie->hp -= damage;
                    float impactX = zombie->x, impactY = zombie->y;
                    if (bullet->weapon == Weapon::Rocket) {
                        shakeTime = .22f; hitStop = .04f;
                        for (auto &other : zombies) if (other.id != hitId && other.phaseShield <= 0 && std::hypot(other.x-impactX, other.y-impactY) < 90) other.hp -= bulletDamage() * 2;
                    }
                    const bool fatal = defeated(*zombie);
                    recordImpact(impactX, impactY, fatal, zombie->type == ZombieType::Boss);
                    if (fatal) { ++score; grantCoins((zombie->type == ZombieType::Boss ? 10 : 1) + (bullet->weapon == Weapon::Basic ? machineSkills[9] : 0)); zombie = zombies.erase(zombie); }
                    else ++zombie;
                    if (bullet->firstHit == 0) {
                        bool ricochet = bullet->weapon == Weapon::Basic && machineSkills[2] > 0;
                        Zombie *target = nullptr;
                        float best = 150.f + 75.f * machineSkills[2];
                        if (ricochet) for (auto &other : zombies) {
                            float dy = other.y - impactY;
                            float dist = std::hypot(other.x-impactX, dy);
                            if (other.id != hitId && dy > 10 && dist < best) { target = &other; best = dist; }
                        }
                        if (target) {
                            bullet->x = impactX; bullet->y = impactY;
                            bullet->vx = std::clamp((target->x-impactX) / (target->y-impactY) * bullet->speed, -bullet->speed, bullet->speed);
                            bullet->firstHit = hitId;
                            break; // Рикошет продолжается со следующего кадра.
                        }
                        if (bullet->piercing) { bullet->firstHit = hitId; continue; }
                    }
                    consumed = true; break;
                } else ++zombie;
            }
            if (consumed || bullet->life <= 0 || bullet->y > RoadDepth::shotLimit || bullet->x < 0 || bullet->x > 800) bullet = bullets.erase(bullet);
            else ++bullet;
        }
        for (auto it = zombies.begin(); it != zombies.end();) {
            if (it->type != ZombieType::Boss && std::abs(it->x - carX) < 35 && std::abs(it->y - 105) < 52) {
                --carHP;
                ++crashes; carDamageFlash = .35f; shakeTime = .3f;
                leaveBody(*it);
                it = zombies.erase(it);
                if (carHP <= 0) break;
            } else if (it->type != ZombieType::Boss && (it->y < -40 || it->x < -50 || it->x > 850)) it = zombies.erase(it);
            else ++it;
        }
        // Волна завершается, когда все враги уничтожены либо ушли за экран.
        if (carHP > 0 && remainingToSpawn == 0 && zombies.empty()) nextWave();
    }
