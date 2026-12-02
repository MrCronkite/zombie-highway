#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
clang++ -std=c++17 -Wall -Wextra -pedantic tests/GameTests.cpp src/Game.cpp src/GameCombat.cpp src/GameWorld.cpp -o build/GameTests
./build/GameTests

clang++ -std=c++17 -fobjc-arc -framework Cocoa -framework ImageIO tests/SpriteTests.mm src/SpriteLoader.mm -o build/SpriteTests
./build/SpriteTests

clang++ -O2 -std=c++17 tests/AnimatedMeshTests.cpp src/AnimatedMesh.cpp -o build/AnimatedMeshTests
./build/AnimatedMeshTests
