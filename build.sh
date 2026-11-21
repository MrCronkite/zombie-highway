#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
clang++ -std=c++17 -fobjc-arc -framework Cocoa -framework QuartzCore src/main.mm -o build/ZombieHighway
printf 'Готово! Запуск: ./build/ZombieHighway\n'
