#include "Game.hpp"
#include "RoadDepth.hpp"

void Game::shoot() {
    if (carHP <= 0 || upgradeMenu || cooldown > 0) return;
    if (weapon == Weapon::Double) { shootTwin(); return; }
    if (weapon == Weapon::Shotgun) { shootShotgun(); return; }
    Bullet bullet{carX,RoadDepth::projectileStart,bulletSpeed()*(1.f+.25f*machineSkills[5]),
                  ammo == Ammo::Piercing || machineSkills[6] > 0};
    bullet.ammo = ammo;
    bullet.previousY = bullet.y;
    bullets.push_back(bullet);
    ++shotsFired;
    recoilTime = .09f;
    cooldown = shotInterval()/(1.f+.2f*machineSkills[4]);
    flashTime = .12f;
}

void Game::shootTwin() {
    const int damage = twinDamage();
    for (float offset : {-12.f,12.f}) {
        traceShot(offset,0,RoadDepth::shotLimit,damage,false);
        casings.push_back({carX+offset*1.6f,distance+112.f,animationTime,offset < 0 ? -1.f : 1.f});
    }
    ++shotsFired;
    recoilTime = .09f;
    cooldown = std::max(.35f,4.f*shotInterval());
}

void Game::shootShotgun() {
    // Лучи раскрываются примерно на 68° и проходят только ближний участок.
    constexpr float end = RoadDepth::projectileStart + 440.f;
    for (int i=-7; i<=7; ++i)
        traceShot(0,i*.097f,end,pelletDamage(),true);
    casings.push_back({carX+10,distance+112.f,animationTime,1});
    ++shotsFired;
    recoilTime = .14f;
    flashTime = .14f;
    cooldown = std::max(.32f,3.8f*shotInterval());
}

void Game::traceShot(float offset, float slope, float rangeEnd, int damage, bool pellet) {
    constexpr float startY = RoadDepth::projectileStart;
    const float lane = carX+offset;
    float endY = rangeEnd;
    bool hit = false;
    const int penetrations = ammo == Ammo::Piercing ? 2 : 1;
    size_t previous = zombies.size();
    for (int pass=0; pass<penetrations; ++pass) {
        size_t closest = zombies.size();
        float entry = rangeEnd, exit = rangeEnd;
        for (size_t i=0; i<zombies.size(); ++i) {
            const auto &z = zombies[i];
            if (i == previous || z.phaseShield > 0) continue;
            const float halfWidth = z.type == ZombieType::Boss ? 80 : 17;
            const float halfDepth = z.type == ZombieType::Boss ? 85 : 27;
            float nearY = std::max(startY,z.y-halfDepth);
            float farY = std::min(rangeEnd,z.y+halfDepth);
            if (slope == 0) {
                if (std::abs(lane-z.x) >= halfWidth) continue;
            } else {
                float a = startY+(z.x-halfWidth-lane)/slope;
                float b = startY+(z.x+halfWidth-lane)/slope;
                nearY = std::max(nearY,std::min(a,b));
                farY = std::min(farY,std::max(a,b));
            }
            if (nearY <= farY && nearY < entry) { closest=i; entry=nearY; exit=farY; }
        }
        if (closest == zombies.size()) { endY=rangeEnd; hit=false; break; }
        auto &target = zombies[closest];
        ++hits;
        target.hitTime = .22f;
        if (ammo == Ammo::Fire) target.ignite(2.f);
        if (ammo == Ammo::Slow) target.slowTime = 2;
        damageTexts.push_back({target.x,target.y,.8f,damage});
        target.hp -= damage;
        endY = std::clamp(target.y,entry,exit);
        hit = true;
        const bool fatal = defeated(target);
        recordImpact(lane+slope*(endY-startY),endY,fatal,target.type == ZombieType::Boss);
        if (fatal) {
            ++score;
            grantCoins(target.type == ZombieType::Boss ? 10 : 1);
            zombies.erase(zombies.begin()+closest);
            previous = zombies.size();
        } else previous = closest;
    }
    tracers.push_back({carX,offset,endY,hit,Tracer::duration,slope,pellet});
}

void Game::advanceShots(float dt) {
    cooldown -= dt;
    flashTime = std::max(0.f, flashTime - dt);
    if (firing) shoot();
    for (auto &bullet : bullets) {
        bullet.previousY = bullet.y;
        bullet.y += bullet.speed * dt;
        bullet.x += bullet.vx * dt;
        bullet.life -= dt;
    }
}

void Game::resolveProjectileHits() {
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
                if (bullet->weapon == Weapon::Basic && machineSkills[7] > 0) zombie->ignite(1.f+machineSkills[7]);
                else if (bullet->ammo == Ammo::Fire) zombie->ignite(2.f);
                if (bullet->ammo == Ammo::Slow || (bullet->weapon == Weapon::Basic && machineSkills[8] > 0)) zombie->slowTime = bullet->weapon == Weapon::Basic && machineSkills[8] > 0 ? 1.f + machineSkills[8] : 2.f;
                int damage = bulletDamage();
                bool critical = false;
                if (bullet->weapon == Weapon::Basic) {
                    damage += machineSkills[3];
                    std::uniform_int_distribution<int> chance(1, 100);
                    if (chance(random) <= machineSkills[0] * 10) { critical = true; damage *= 2 + machineSkills[1]; }
                }
                damageTexts.push_back({zombie->x, zombie->y, .8f, damage, critical});
                zombie->hp -= damage;
                float impactX = zombie->x, impactY = zombie->y;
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
}
