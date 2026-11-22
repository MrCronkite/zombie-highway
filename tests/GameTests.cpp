#include "../src/Game.hpp"
#include <cassert>
#include <iostream>

static void testBossPhasesAndReward() {
    Game g; g.spawn = g.obstacleTimer = g.pickupTimer = 100;
    g.weapon = Weapon::Laser;
    Zombie boss = g.createZombie(true);
    boss.x = g.carX; boss.y = 400; boss.velocityX = boss.speed = 0;
    g.zombies.push_back(boss);
    for (int phase = 3; phase >= 1; --phase) {
        g.cooldown = 0; g.laserLock = 0;
        g.shoot();
        if (phase > 1) {
            assert(g.zombies.size() == 1 && g.zombies[0].bossPhase == phase-1);
            assert(g.zombies[0].hp == g.zombies[0].maxHP);
            g.cooldown = 0; g.shoot(); // Щит не позволяет снять несколько фаз сразу.
            assert(g.zombies[0].bossPhase == phase-1);
            for (int i=0; i<10; ++i) g.update(.05f);
        }
    }
    assert(g.zombies.empty() && g.bossWins == 1 && g.score == 1);
    assert(g.coins == 10 && g.earnedCoins == 10);
}

static void testWaveAndUnlocks() {
    Game g; g.score = 4; g.waveStartScore = 1; g.wave = 2;
    g.nextWave();
    assert(g.wave == 3 && g.lastWaveKills == 3 && g.earnedCoins == 3);
    assert(g.bossWarning > 0 && g.remainingToSpawn == 13);
    g.upgradeMenu = true;
    assert(!g.upgradeMachineSkill(1));
    assert(g.upgradeMachineSkill(0) && g.upgradeMachineSkill(1));
    g.skillsLocked = true; assert(!g.upgradeMachineSkill(2));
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
    g.remainingToSpawn = 0; g.weapon = Weapon::Laser;
    Zombie ordinary = g.createZombie(); ordinary.x = g.carX; ordinary.y = 400; ordinary.hp = 10000;
    g.zombies.push_back(ordinary); g.shoot();
    assert(g.zombies.empty() && g.score == 1);
    Zombie boss = g.createZombie(true); boss.x = 220; boss.y = 150; boss.velocityX = -100; boss.attackCooldown = 100;
    g.zombies.push_back(boss);
    for (int i=0; i<20; ++i) g.update(.05f);
    assert(g.zombies.size() == 1 && g.zombies[0].y >= 175 && g.wave == 1);
}

int main() {
    testBossPhasesAndReward();
    testWaveAndUnlocks();
    testBossAttackAndReset();
    testOrdinaryEnemyAndBossCannotEscape();
    std::cout << "Game tests passed\n";
}
