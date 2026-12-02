#include "Game.hpp"

int Game::machineSkillMax(int index) { return index == 6 ? 1 : 3; }

bool Game::machineSkillUnlocked(int index) const {
        return index >= 0 && index < 10 && (index == 0 || machineSkills[index - 1] > 0);
    }

bool Game::upgradeMachineSkill(int index) {
        if (!upgradeMenu || skillsLocked || index < 0 || index >= 10 || !machineSkillUnlocked(index) || skillPoints <= 0 || machineSkills[index] >= machineSkillMax(index)) return false;
        --skillPoints; ++machineSkills[index]; return true;
    }

int Game::weaponCost(Weapon w) { const int costs[] = {0, 12, 12, 16, 20, 24}; return costs[(int)w]; }

int Game::ammoCost(Ammo a) { const int costs[] = {0, 15, 14, 14}; return costs[(int)a]; }

void Game::grantCoins(int amount) { coins += amount; earnedCoins += amount; }

bool Game::defeated(Zombie &z) {
        if (z.hp > 0) return false;
        if (z.type == ZombieType::Boss && z.bossPhase > 1) {
            --z.bossPhase; z.hp = z.maxHP; z.phaseShield = .45f;
            z.burnTime = 0; z.slowTime = 0; bossWarning = 1.4f; shakeTime = .25f;
            return false;
        }
        if (z.type == ZombieType::Boss) { ++bossWins; bossWinNotice = 3; }
        leaveBody(z);
        return true;
    }

int Game::maxCarHP() const { return 3 + 2 * (armorLevel - 1); }

int Game::armorCost() const { return armorLevel * 4; }

int Game::damageCost() const { return damageLevel * 2; }

int Game::speedCost() const { return speedLevel * 2; }

int Game::fireRateCost() const { return fireRateLevel * 2; }

float Game::shotInterval() const { return (rapidFireTime > 0 ? 0.65f : 1.f) * 0.2f / (1.f + 0.7f * (fireRateLevel - 1)); }

int Game::bulletDamage() const { return 1 + 2 * (damageLevel - 1); }
// Урон одного ствола растёт вместе со здоровьем обычных зомби.
int Game::twinDamage() const { return normalZombieHP() + 1 + bulletDamage(); }
int Game::normalZombieHP() const { return 10 + score / 4; }


float Game::bulletSpeed() const { return 520.f + (speedLevel - 1) * 250.f; }

bool Game::upgradeDamage() {
        if (!upgradeMenu || damageLevel >= maxLevel || coins < damageCost()) return false;
        coins -= damageCost(); ++damageLevel; return true;
    }

bool Game::upgradeSpeed() {
        if (!upgradeMenu || speedLevel >= maxLevel || coins < speedCost()) return false;
        coins -= speedCost(); ++speedLevel; return true;
    }

bool Game::upgradeFireRate() {
        if (!upgradeMenu || fireRateLevel >= maxLevel || coins < fireRateCost()) return false;
        coins -= fireRateCost(); ++fireRateLevel; return true;
    }

bool Game::upgradeArmor() {
        if (!upgradeMenu || armorLevel >= maxLevel || coins < armorCost()) return false;
        coins -= armorCost(); ++armorLevel; carHP += 2; return true;
    }

bool Game::selectWeapon(Weapon choice) {
        if (!upgradeMenu) return false;
        int i = (int)choice, price = weaponCost(choice);
        if (!ownedWeapons[i]) { if (coins < price) return false; coins -= price; ownedWeapons[i] = true; }
        weapon = choice; return true;
    }

bool Game::selectAmmo(Ammo choice) {
        if (!upgradeMenu) return false;
        int i = (int)choice, price = ammoCost(choice);
        if (!ownedAmmo[i]) { if (coins < price) return false; coins -= price; ownedAmmo[i] = true; }
        ammo = choice; return true;
    }

bool Game::repair() {
        if (!upgradeMenu || carHP >= maxCarHP() || coins < repairCost) return false;
        coins -= repairCost; ++carHP; return true;
    }

void Game::nextWave() {
        lastWaveKills = score - waveStartScore; waveStartScore = score;
        ++wave; waveNotice = 3; spawn = 0;
        if (wave % 3 == 0) bossWarning = 3;
        remainingToSpawn = firstWaveZombies + (wave - 1) * 3 + (wave % 3 == 0 ? 1 : 0);
        grantCoins(3); // Награда за пройденную волну.
        // Мастерская открывается только по желанию игрока.
        bullets.clear(); obstacles.clear(); pickups.clear();
    }

void Game::toggleUpgradeMenu() {
        if (carHP <= 0) return;
        upgradeMenu = !upgradeMenu;
        left = right = firing = false;
    }

void Game::reset() {
        carX = 400; distance = 0; spawn = 0; cooldown = 0; flashTime = 0;
        score = 0; carHP = 3; coins = 0; damageLevel = speedLevel = fireRateLevel = armorLevel = 1; weapon = Weapon::Double; ammo = Ammo::Normal;
        for (int i=0; i<6; ++i) ownedWeapons[i] = (i==0 || i==1);
        for (int i=0; i<4; ++i) ownedAmmo[i] = (i==0);
        nextZombieId = 1; upgradeMenu = false; skillsLocked = false;
        left = right = firing = false;
        zombies.clear(); fallenZombies.clear(); bullets.clear(); tracers.clear(); casings.clear(); impacts.clear(); bloodStains.clear(); damageTexts.clear(); obstacles.clear(); pickups.clear(); animationTime = 0; waveNotice = 3; carDamageFlash = bossWarning = bossWinNotice = shakeTime = recoilTime = hitStop = 0; earnedCoins = lastWaveKills = waveStartScore = 0; bossWins = rocketsFired = 0;
        wave = 1; remainingToSpawn = firstWaveZombies; obstacleTimer = 8; pickupTimer = 11; rapidFireTime = 0; laserHeat = laserLock = laserBeamTime = 0; laserBeamX = 400;
    }







void Game::recordImpact(float x, float y, bool fatal, bool boss) {
    impacts.push_back({x, y, fatal, boss});
    constexpr size_t maxStains = 256;
    if (bloodStains.size() == maxStains) bloodStains.erase(bloodStains.begin());
    // Текстура дороги тоже движется на distance, поэтому пятно хранит координату в мире.
    bloodStains.push_back({x, distance + y, animationTime,
                           (fatal ? 1.65f : 1.f) * (boss ? 1.50f : 1.f)});
}

void Game::leaveBody(const Zombie &z) {
    constexpr size_t maxBodies = 192;
    if (fallenZombies.size() == maxBodies) fallenZombies.erase(fallenZombies.begin());
    fallenZombies.push_back({z.type, z.x, distance+z.y, animationTime,
                             z.velocityX < 0 ? -1.f : 1.f});
}
