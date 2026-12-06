#include "Game.hpp"
#include "RoadDepth.hpp"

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
    dt = std::min(dt,.05f);

    advanceRoadAndEffects(dt);
    updateSpawnsAndRoadObjects(dt);
    if (carHP <= 0) return;

    advanceShots(dt);
    updateZombies(dt);
    resolveProjectileHits();
    resolveZombieCollisions();
    if (carHP > 0 && remainingToSpawn == 0 && zombies.empty()) nextWave();
}

void Game::advanceRoadAndEffects(float dt) {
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
}

void Game::updateSpawnsAndRoadObjects(float dt) {
    spawn -= dt;
    if (spawn <= 0 && remainingToSpawn > 0) {
        bool boss = wave % 3 == 0 && remainingToSpawn == 1;
        zombies.push_back(createZombie(boss));
        if (boss) bossWarning = 2;
        --remainingToSpawn;
        spawn += spawnInterval;
    }
    rapidFireTime = std::max(0.f, rapidFireTime - dt);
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
}

void Game::updateZombies(float dt) {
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
            if (z.burnTick <= 0) { --z.hp; z.burnTick += .5f; }
        }
        if (defeated(z)) { ++score; grantCoins(z.type == ZombieType::Boss ? 10 : 1); it = zombies.erase(it); }
        else ++it;
    }
}

void Game::resolveZombieCollisions() {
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
}
