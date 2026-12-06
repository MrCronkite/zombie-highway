#pragma once
#include <algorithm>
#include <cmath>
#include <random>
#include <vector>

// Игровой мир и правила написаны на C++; Cocoa нужен только для окна и рисования.
#include "GameEntities.hpp"

struct Game {
    float carX = 400, distance = 0, spawn = 0, cooldown = 0, flashTime = 0;
    int score = 0, carHP = 3;
    int coins = 0, damageLevel = 1, speedLevel = 1, fireRateLevel = 1;
    int armorLevel = 1;
    // Отдельные очки и уровни ветки пулемёта; доступны с начала забега.
    static constexpr int initialSkillPoints = 28; // Девять навыков по три уровня и один одноуровневый.
    int skillPoints = initialSkillPoints;
    bool skillsLocked = false;
    static constexpr int machineSkillCount = 10;
    int machineSkills[machineSkillCount] = {};
    static int machineSkillPrerequisite(int index);
    static int machineSkillMax(int index);
    bool machineSkillUnlocked(int index) const;
    bool upgradeMachineSkill(int index);
    Weapon weapon = Weapon::Double;
    Ammo ammo = Ammo::Normal;
    bool ownedAmmo[4] = {true, false, false, false};
    static int ammoCost(Ammo a);
    unsigned long long nextZombieId = 1;
    bool upgradeMenu = false;
    static constexpr int firstWaveZombies = 16;
    static constexpr float spawnInterval = .25f;
    int wave = 1, remainingToSpawn = firstWaveZombies;
    float obstacleTimer = 8, pickupTimer = 11, rapidFireTime = 0;
    float waveNotice = 3, carDamageFlash = 0, bossWarning = 0, bossWinNotice = 0, shakeTime = 0, recoilTime = 0;
    int earnedCoins = 0, lastWaveKills = 0, waveStartScore = 0;
    unsigned bossWins = 0;
    void grantCoins(int amount);
    // Каждая фаза босса требует отдельного смертельного попадания.
    bool defeated(Zombie &z);
    int maxCarHP() const;
    int armorCost() const;
    static constexpr int piercingCost = 15;
    static constexpr int repairCost = 3;
    static constexpr int maxLevel = 5;
    int damageCost() const;
    int speedCost() const;
    int fireRateCost() const;
    float shotInterval() const;
    int bulletDamage() const;
    int twinDamage() const;
    int pelletDamage() const;
    int normalZombieHP() const;
    float bulletSpeed() const;

    // Покупка сначала проверяет все условия, затем меняет баланс и уровень.
    bool upgradeDamage();
    bool upgradeSpeed();
    bool upgradeFireRate();
    bool upgradeArmor();
    bool selectWeapon(Weapon choice);
    bool selectAmmo(Ammo choice);
    bool repair();
    void nextWave();
    void toggleUpgradeMenu();
    // Счётчики событий позволяют аудиослою реагировать без зависимости C++ от Cocoa.
    unsigned shotsFired = 0, hits = 0, crashes = 0;
    bool left = false, right = false, firing = false;
    std::vector<Zombie> zombies;
    std::vector<FallenZombie> fallenZombies;
    std::vector<Bullet> bullets;
    std::vector<Tracer> tracers;
    std::vector<Casing> casings;
    std::vector<Impact> impacts;
    std::vector<BloodStain> bloodStains;
    std::vector<DamageText> damageTexts;
    std::vector<Obstacle> obstacles;
    std::vector<Pickup> pickups;
    float animationTime = 0;
    std::mt19937 random{std::random_device{}()};

    void reset();

    void shoot();

    // Новый зомби выбирает одну траекторию и больше не меняет её при движении машины.
    Zombie createZombie(bool boss = false);

    void update(float dt);

private:
    void advanceRoadAndEffects(float dt);
    void updateSpawnsAndRoadObjects(float dt);
    void advanceShots(float dt);
    void updateZombies(float dt);
    void resolveProjectileHits();
    void resolveZombieCollisions();

    void shootTwin();
    void shootShotgun();
    void traceShot(float offset, float slope, float rangeEnd, int damage, bool pellet);
    void leaveBody(const Zombie &z);
    void recordImpact(float x, float y, bool fatal, bool boss);
};

