#pragma once
#include <algorithm>
#include <cmath>
#include <random>
#include <vector>

// Игровой мир и правила написаны на C++; Cocoa нужен только для окна и рисования.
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
};
struct Bullet { float x, y; float speed = 520; bool piercing = false; unsigned long long firstHit = 0; float vx = 0, life = 2; Weapon weapon = Weapon::Basic; Ammo ammo = Ammo::Normal; float previousY = 0; };
struct Impact { float x, y, time; };
struct DamageText { float x, y, time; int amount; };
struct Obstacle { float x, y; };
enum class PickupType { Repair, RapidFire, Coins };
struct Pickup { float x, y; PickupType type; };
struct Game {
    float carX = 400, distance = 0, spawn = 0, cooldown = 0, flashTime = 0;
    int score = 0, carHP = 3;
    int coins = 0, damageLevel = 1, speedLevel = 1, fireRateLevel = 1;
    int armorLevel = 1;
    // Отдельные очки и уровни ветки пулемёта; доступны с начала забега.
    int skillPoints = 5;
    int machineSkills[10] = {};
    static int machineSkillMax(int index) { return index == 6 ? 1 : 3; }
    bool upgradeMachineSkill(int index) {
        if (!upgradeMenu || index < 0 || index >= 10 || skillPoints <= 0 || machineSkills[index] >= machineSkillMax(index)) return false;
        --skillPoints; ++machineSkills[index]; return true;
    }
    Weapon weapon = Weapon::Basic;
    Ammo ammo = Ammo::Normal;
    bool ownedWeapons[6] = {true, false, false, false, false, false};
    bool ownedAmmo[4] = {true, false, false, false};
    static int weaponCost(Weapon w) { const int costs[] = {0, 12, 12, 16, 20, 24}; return costs[(int)w]; }
    static int ammoCost(Ammo a) { const int costs[] = {0, 15, 14, 14}; return costs[(int)a]; }
    unsigned long long nextZombieId = 1;
    bool upgradeMenu = false;
    int wave = 1, remainingToSpawn = 8;
    float obstacleTimer = 8, pickupTimer = 11, rapidFireTime = 0, laserHeat = 0, laserLock = 0, laserBeamTime = 0, laserBeamX = 400;
    float waveNotice = 3, carDamageFlash = 0;
    int maxCarHP() const { return 3 + 2 * (armorLevel - 1); }
    int armorCost() const { return armorLevel * 4; }
    static constexpr int doubleGunCost = 12;
    static constexpr int piercingCost = 15;
    static constexpr int repairCost = 3;
    static constexpr int maxLevel = 5;
    int damageCost() const { return damageLevel * 2; }
    int speedCost() const { return speedLevel * 2; }
    int fireRateCost() const { return fireRateLevel * 2; }
    float shotInterval() const { return (rapidFireTime > 0 ? 0.65f : 1.f) * 0.2f / (1.f + 0.7f * (fireRateLevel - 1)); }
    int bulletDamage() const { return 1 + 2 * (damageLevel - 1); }
    float bulletSpeed() const { return 520.f + (speedLevel - 1) * 250.f; }

    // Покупка сначала проверяет все условия, затем меняет баланс и уровень.
    bool upgradeDamage() {
        if (!upgradeMenu || damageLevel >= maxLevel || coins < damageCost()) return false;
        coins -= damageCost(); ++damageLevel; return true;
    }
    bool upgradeSpeed() {
        if (!upgradeMenu || speedLevel >= maxLevel || coins < speedCost()) return false;
        coins -= speedCost(); ++speedLevel; return true;
    }
    bool upgradeFireRate() {
        if (!upgradeMenu || fireRateLevel >= maxLevel || coins < fireRateCost()) return false;
        coins -= fireRateCost(); ++fireRateLevel; return true;
    }
    bool upgradeArmor() {
        if (!upgradeMenu || armorLevel >= maxLevel || coins < armorCost()) return false;
        coins -= armorCost(); ++armorLevel; carHP += 2; return true;
    }
    bool selectWeapon(Weapon choice) {
        if (!upgradeMenu) return false;
        int i = (int)choice, price = weaponCost(choice);
        if (!ownedWeapons[i]) { if (coins < price) return false; coins -= price; ownedWeapons[i] = true; }
        weapon = choice; return true;
    }
    bool selectAmmo(Ammo choice) {
        if (!upgradeMenu) return false;
        int i = (int)choice, price = ammoCost(choice);
        if (!ownedAmmo[i]) { if (coins < price) return false; coins -= price; ownedAmmo[i] = true; }
        ammo = choice; return true;
    }
    bool repair() {
        if (!upgradeMenu || carHP >= maxCarHP() || coins < repairCost) return false;
        coins -= repairCost; ++carHP; return true;
    }
    void nextWave() {
        ++wave; waveNotice = 3; ++skillPoints;
        remainingToSpawn = 8 + (wave - 1) * 2 + (wave % 5 == 0 ? 1 : 0);
        coins += 3; // Награда за пройденную волну.
        // Мастерская открывается только по желанию игрока.
        bullets.clear(); obstacles.clear(); pickups.clear();
    }
    void toggleUpgradeMenu() {
        if (carHP <= 0) return;
        upgradeMenu = !upgradeMenu;
        left = right = firing = false;
    }
    // Счётчики событий позволяют аудиослою реагировать без зависимости C++ от Cocoa.
    unsigned shotsFired = 0, hits = 0, crashes = 0;
    bool left = false, right = false, firing = false;
    std::vector<Zombie> zombies;
    std::vector<Bullet> bullets;
    std::vector<Impact> impacts;
    std::vector<DamageText> damageTexts;
    std::vector<Obstacle> obstacles;
    std::vector<Pickup> pickups;
    float animationTime = 0;
    std::mt19937 random{std::random_device{}()};

    void reset() {
        carX = 400; distance = 0; spawn = 0; cooldown = 0; flashTime = 0;
        score = 0; carHP = 3; coins = 0; damageLevel = speedLevel = fireRateLevel = armorLevel = 1; weapon = Weapon::Basic; ammo = Ammo::Normal;
        for (int i=0; i<6; ++i) ownedWeapons[i] = (i==0);
        for (int i=0; i<4; ++i) ownedAmmo[i] = (i==0);
        nextZombieId = 1; upgradeMenu = false; skillPoints = 5;
        for (int &level : machineSkills) level = 0;
        left = right = firing = false;
        zombies.clear(); bullets.clear(); impacts.clear(); damageTexts.clear(); obstacles.clear(); pickups.clear(); animationTime = 0; waveNotice = 3; carDamageFlash = 0;
        wave = 1; remainingToSpawn = 8; obstacleTimer = 8; pickupTimer = 11; rapidFireTime = 0; laserHeat = laserLock = laserBeamTime = 0; laserBeamX = 400;
    }

    void shoot() {
        if (carHP <= 0 || upgradeMenu || cooldown > 0 || (weapon == Weapon::Laser && laserLock > 0)) return;
        if (weapon == Weapon::Laser) { laserHeat += .2f; if (laserHeat >= 1.f) { laserLock = 2.f; laserHeat = 0; } }
        if (weapon == Weapon::Laser) {
            // Луч наносит урон всем целям на линии в момент каждого импульса.
            laserBeamX = carX; laserBeamTime = shotInterval() * 1.5f + .04f;
            for (auto it = zombies.begin(); it != zombies.end();) {
                if (it->y >= 125 && std::abs(it->x-carX) < (it->type == ZombieType::Boss ? 32 : 17)) {
                    ++hits; it->hitTime = .22f;
                    impacts.push_back({it->x, it->y, .32f});
                    if (ammo == Ammo::Fire) { if (it->burnTime <= 0) it->burnTick = .5f; it->burnTime = 2; }
                    if (ammo == Ammo::Slow) it->slowTime = 2;
                    damageTexts.push_back({it->x, it->y, .8f, it->hp});
                    it->hp = 0; // Лазер уничтожает любого врага одним попаданием.
                    if (it->hp <= 0) { ++score; coins += it->type == ZombieType::Boss ? 10 : 1; it = zombies.erase(it); continue; }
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
        cooldown = shotInterval() * (weapon == Weapon::Rocket ? 4.f : weapon == Weapon::Shotgun ? 2.5f : 1.f) / (weapon == Weapon::Basic ? 1.f + .2f * machineSkills[4] : 1.f);
        flashTime = 0.12f;
    }

    // Новый зомби выбирает одну траекторию и больше не меняет её при движении машины.
    Zombie createZombie(bool boss = false) {
        std::uniform_real_distribution<float> spawnX(225.f, 575.f);
        std::uniform_real_distribution<float> targetOffset(-110.f, 110.f);
        std::uniform_int_distribution<int> direction(0, 1);
        float x = spawnX(random);
        float deltaX = carX + targetOffset(random) - x;
        // Даже когда цель прямо под зомби, он идёт по диагонали.
        if (std::abs(deltaX) < 80.f) deltaX = (direction(random) ? 80.f : -80.f);
        float vx = std::clamp(deltaX / (650.f - 105.f) * 120.f, -100.f, 100.f);
        int base = 3 + score / 10;
        std::uniform_int_distribution<int> kind(0, 9);
        int roll = kind(random);
        ZombieType type = boss ? ZombieType::Boss : (roll < 3 ? ZombieType::Fast : (roll < 5 ? ZombieType::Armored : ZombieType::Normal));
        int health = type == ZombieType::Boss ? base * 5 : type == ZombieType::Armored ? base * 2 : type == ZombieType::Fast ? std::max(1, base - 1) : base;
        float speed = type == ZombieType::Boss ? 65.f : type == ZombieType::Fast ? 175.f : type == ZombieType::Armored ? 80.f : 120.f;
        // Горизонтальная скорость сохраняет направление, но учитывает скорость врага.
        vx *= speed / 120.f;
        return {x, 650.f, speed, health, 0.f, health, vx, type, nextZombieId++};
    }

    void update(float dt) {
        if (carHP <= 0 || upgradeMenu) return;
        dt = std::min(dt, 0.05f);
        carX = std::clamp(carX + (right - left) * 320.f * dt, 210.f, 590.f);
        distance += 240.f * dt;
        animationTime += dt;
        waveNotice = std::max(0.f, waveNotice - dt); carDamageFlash = std::max(0.f, carDamageFlash - dt);
        for (auto &d : damageTexts) d.time -= dt;
        damageTexts.erase(std::remove_if(damageTexts.begin(), damageTexts.end(), [](const DamageText &d) { return d.time <= 0; }), damageTexts.end());
        for (auto &impact : impacts) impact.time -= dt;
        impacts.erase(std::remove_if(impacts.begin(), impacts.end(), [](const Impact &i) { return i.time <= 0; }), impacts.end());
        spawn -= dt;
        if (spawn <= 0 && remainingToSpawn > 0) {
            bool boss = wave % 5 == 0 && remainingToSpawn == 1;
            zombies.push_back(createZombie(boss));
            --remainingToSpawn;
            spawn = 0.45f;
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
                --carHP; ++crashes; carDamageFlash = .35f; it = obstacles.erase(it);
                if (carHP <= 0) return;
            } else if (it->y < -50) it = obstacles.erase(it); else ++it;
        }
        for (auto it = pickups.begin(); it != pickups.end();) {
            if (std::abs(it->x - carX) < 35 && std::abs(it->y - 105) < 48) {
                if (it->type == PickupType::Repair) carHP = std::min(maxCarHP(), carHP + 1);
                else if (it->type == PickupType::RapidFire) rapidFireTime = 8;
                else coins += 3;
                it = pickups.erase(it);
            } else if (it->y < -50) it = pickups.erase(it); else ++it;
        }
        cooldown -= dt;
        flashTime = std::max(0.f, flashTime - dt);
        if (firing) shoot();
        for (auto &bullet : bullets) { bullet.previousY=bullet.y; bullet.y += bullet.speed * dt; bullet.x += bullet.vx * dt; bullet.life -= dt; }
        for (auto it = zombies.begin(); it != zombies.end();) {
            auto &z = *it;
            z.hitTime = std::max(0.f, z.hitTime - dt);
            float factor = z.slowTime > 0 ? .5f : 1.f;
            z.slowTime = std::max(0.f, z.slowTime - dt);
            z.y -= z.speed * factor * dt; z.x += z.velocityX * factor * dt;
            if (z.burnTime > 0) {
                z.burnTime -= dt; z.burnTick -= dt;
                if (z.burnTick <= 0) { --z.hp; z.burnTick = .5f; }
            }
            if (z.hp <= 0) { ++score; coins += z.type == ZombieType::Boss ? 10 : 1; it = zombies.erase(it); }
            else ++it;
        }

        // Бронебойная пуля запоминает первую цель, чтобы не нанести ей урон дважды.
        for (auto bullet = bullets.begin(); bullet != bullets.end();) {
            bool consumed = false;
            for (auto zombie = zombies.begin(); zombie != zombies.end();) {
                if (bullet->firstHit != 0 && zombie->id == bullet->firstHit) { ++zombie; continue; }
                if (std::abs(bullet->x - zombie->x) < (zombie->type == ZombieType::Boss ? 32 : 17) &&
                    bullet->previousY <= zombie->y + (zombie->type == ZombieType::Boss ? 42 : 27) && bullet->y >= zombie->y - (zombie->type == ZombieType::Boss ? 42 : 27)) {
                    ++hits;
                    zombie->hitTime = 0.22f;
                    impacts.push_back({zombie->x, zombie->y, 0.32f});
                    unsigned long long hitId = zombie->id;
                    if (bullet->ammo == Ammo::Fire || bullet->weapon == Weapon::Flamethrower || (bullet->weapon == Weapon::Basic && machineSkills[7] > 0)) { if (zombie->burnTime <= 0) zombie->burnTick = .5f; zombie->burnTime = bullet->weapon == Weapon::Basic && machineSkills[7] > 0 ? 1.f + machineSkills[7] : 2.f; }
                    if (bullet->ammo == Ammo::Slow || (bullet->weapon == Weapon::Basic && machineSkills[8] > 0)) zombie->slowTime = bullet->weapon == Weapon::Basic && machineSkills[8] > 0 ? 1.f + machineSkills[8] : 2.f;
                    int damage = bulletDamage() * (bullet->weapon == Weapon::Rocket ? 2 : 1);
                    if (bullet->weapon == Weapon::Basic) {
                        damage += machineSkills[3];
                        std::uniform_int_distribution<int> chance(1, 100);
                        if (chance(random) <= machineSkills[0] * 10) damage *= 2 + machineSkills[1];
                    }
                    damageTexts.push_back({zombie->x, zombie->y, .8f, damage});
                    zombie->hp -= damage;
                    float impactX = zombie->x, impactY = zombie->y;
                    if (bullet->weapon == Weapon::Rocket) {
                        for (auto &other : zombies) if (other.id != hitId && std::hypot(other.x-impactX, other.y-impactY) < 90) other.hp -= bulletDamage() * 2;
                    }
                    if (zombie->hp <= 0) { ++score; coins += (zombie->type == ZombieType::Boss ? 10 : 1) + (bullet->weapon == Weapon::Basic ? machineSkills[9] : 0); zombie = zombies.erase(zombie); }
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
            if (consumed || bullet->life <= 0 || bullet->y > 630 || bullet->x < 0 || bullet->x > 800) bullet = bullets.erase(bullet);
            else ++bullet;
        }
        for (auto it = zombies.begin(); it != zombies.end();) {
            if (std::abs(it->x - carX) < 35 && std::abs(it->y - 105) < 52) {
                --carHP;
                ++crashes; carDamageFlash = .35f;
                it = zombies.erase(it);
                if (carHP <= 0) break;
            } else if (it->y < -40 || it->x < -50 || it->x > 850) it = zombies.erase(it);
            else ++it;
        }
        // Волна завершается, когда все враги уничтожены либо ушли за экран.
        if (carHP > 0 && remainingToSpawn == 0 && zombies.empty()) nextWave();
    }
};

