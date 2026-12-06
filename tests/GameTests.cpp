#include "../src/Game.hpp"
#include <cassert>
#include <iostream>

static void testBossPhasesAndReward() {
    Game g; g.spawn = g.obstacleTimer = g.pickupTimer = 100;
    g.weapon = Weapon::Double;
    Zombie boss = g.createZombie(true);
    boss.hp = boss.maxHP = g.twinDamage();
    boss.x = g.carX; boss.y = 400; boss.velocityX = boss.speed = 0;
    g.zombies.push_back(boss);
    for (int phase = 3; phase >= 1; --phase) {
        g.cooldown = 0;
        g.shoot();
        if (phase > 1) {
            assert(g.zombies.size() == 1 && g.zombies[0].bossPhase == phase-1);
            assert(g.fallenZombies.empty());
            assert(g.zombies[0].hp == g.zombies[0].maxHP);
            g.cooldown = 0; g.shoot(); // Щит не позволяет снять несколько фаз сразу.
            assert(g.zombies[0].bossPhase == phase-1);
            for (int i=0; i<10; ++i) g.update(.05f);
        }
    }
    assert(g.zombies.empty() && g.bossWins == 1 && g.score == 1);
    assert(g.coins == 10 && g.earnedCoins == 10);
    assert(g.fallenZombies.size() == 1 && g.fallenZombies[0].type == ZombieType::Boss);
}

static void testWaveAndUnlocks() {
    Game g; g.score = 4; g.waveStartScore = 1; g.wave = 2;
    g.nextWave();
    assert(g.wave == 3 && g.lastWaveKills == 3 && g.earnedCoins == 3);
    assert(g.bossWarning > 0 && g.remainingToSpawn == 23);
    g.upgradeMenu = true;
    assert(!g.upgradeMachineSkill(1));
    assert(g.upgradeMachineSkill(0) && g.upgradeMachineSkill(1));
    assert(g.machineSkillUnlocked(4) && g.machineSkillUnlocked(7));
    assert(!g.machineSkillUnlocked(5) && !g.machineSkillUnlocked(8));
    g.skillsLocked = true; assert(!g.upgradeMachineSkill(2));
    g.reset();
    assert(g.machineSkills[0] == 1 && g.machineSkills[1] == 1);
    assert(g.skillPoints == Game::initialSkillPoints - 2 && !g.skillsLocked);
}

static void testBossAttackAndReset() {
    Game g; g.spawn = g.obstacleTimer = g.pickupTimer = 100;
    Zombie boss = g.createZombie(true);
    boss.x = g.carX; boss.y = 174; boss.velocityX = boss.speed = 0; boss.attackCooldown = 0;
    g.zombies.push_back(boss);
    g.update(.01f);
    assert(g.carHP == 2 && g.zombies.size() == 1);
    g.update(.01f); assert(g.carHP == 2);
    g.reset(); assert(g.carHP == 3 && g.earnedCoins == 0 && g.bossWins == 0);
}

static void testOrdinaryEnemyAndBossCannotEscape() {
    Game g; g.spawn = g.obstacleTimer = g.pickupTimer = 100;
    g.remainingToSpawn = 0; g.weapon = Weapon::Double;
    Zombie ordinary = g.createZombie(); ordinary.x = g.carX; ordinary.y = 400; ordinary.hp = g.twinDamage();
    g.zombies.push_back(ordinary); g.shoot();
    assert(g.zombies.empty() && g.score == 1);
    Zombie boss = g.createZombie(true); boss.x = 220; boss.y = 150; boss.velocityX = -100; boss.attackCooldown = 100;
    g.zombies.push_back(boss);
    for (int i=0; i<20; ++i) g.update(.05f);
    assert(g.zombies.size() == 1 && g.zombies[0].y >= 175 && g.wave == 1);
}

static void testOpeningPressure() {
    Game g;
    assert(g.remainingToSpawn == 16);
    for (int i=0; i<17; ++i) g.update(.05f);
    assert(g.zombies.size() == 4 && g.remainingToSpawn == 12);
    assert(g.zombies.front().y < g.zombies.back().y);
    for (const auto &z : g.zombies) assert(z.speed >= 145.f);
    assert(g.createZombie(true).speed == 115.f);
}

static void testAvailableWeapons() {
    Game g;
    assert(!g.selectWeapon(Weapon::Shotgun));
    g.upgradeMenu = true;
    for (int i=0; i<weaponCount; ++i) assert(g.selectWeapon(static_cast<Weapon>(i)));
    assert(!g.selectWeapon(static_cast<Weapon>(weaponCount)));
    assert(g.weapon == Weapon::Shotgun && g.coins == 0);
    g.upgradeMenu = false;
    g.zombies = {{338,330,0,10}, {400,330,0,10}, {463,330,0,10},
                 {400,680,0,10}, {560,300,0,10}};
    g.shoot();
    assert(g.bullets.empty() && g.tracers.size() == 15);
    assert(g.score == 3 && g.zombies.size() == 2);
    assert(g.zombies[0].hp == 10 && g.zombies[1].hp == 10);
    g.reset();
    g.upgradeMenu = true;
    assert(g.selectWeapon(Weapon::Basic));
    g.upgradeMenu = false;
    g.shoot();
    assert(g.bullets.size() == 1);
}

int main() {
    Game loadout;
    loadout.reset();
    assert(loadout.weapon == Weapon::Double);
    loadout.score = 80;
    const int normalHP = loadout.normalZombieHP();
    const int armoredHP = 2 * normalHP;
    loadout.zombies = {{388, 420, 0, armoredHP}, {388, 310, 0, normalHP},
                       {412, 310, 0, normalHP - 1}};
    loadout.shoot();
    assert(loadout.bullets.empty() && loadout.tracers.size() == 2);
    assert(loadout.score == 82 && loadout.zombies.size() == 1 && loadout.zombies[0].hp == armoredHP);
    assert(loadout.casings.size() == 2 && loadout.casings[0].side == -loadout.casings[1].side);
    assert(loadout.fallenZombies.size() == 2);
    assert(loadout.fallenZombies[0].roadY == 310.f);
    assert(loadout.tracers[0].endY == 310 && loadout.tracers[0].hit && loadout.tracers[1].hit);
    assert(loadout.cooldown >= .79f);
    loadout.shoot();
    assert(loadout.shotsFired == 1);
    loadout.cooldown = 0;
    loadout.ammo = Ammo::Piercing;
    loadout.zombies.push_back({388, 310, 0, normalHP});
    const int damage = loadout.twinDamage();
    loadout.shoot();
    assert(loadout.zombies.size() == 1 && loadout.zombies[0].hp == armoredHP - damage);
    for (int i=0; i<4; ++i) loadout.update(.05f);
    assert(loadout.tracers.empty());
    assert(loadout.bloodStains.size() == 4);
    assert(loadout.bloodStains.front().roadY == 310.f && loadout.distance > 0);
    loadout.distance = 1000.f;
    loadout.update(.05f);
    assert(loadout.bloodStains.empty() && loadout.casings.empty() && loadout.fallenZombies.empty());
    testAvailableWeapons();
    testOpeningPressure();
    testBossPhasesAndReward();
    testWaveAndUnlocks();
    testBossAttackAndReset();
    testOrdinaryEnemyAndBossCannotEscape();
    std::cout << "Game tests passed\n";
}
