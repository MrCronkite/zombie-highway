#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
clang++ -std=c++17 -fobjc-arc -framework Cocoa -framework QuartzCore -framework AVFoundation -framework ImageIO src/main.mm src/Game.cpp src/GameCombat.cpp src/GameWorld.cpp src/GameView.mm src/SpriteLoader.mm src/Audio.mm -o build/ZombieHighway
printf 'Готово! Запуск: ./build/ZombieHighway\n'
