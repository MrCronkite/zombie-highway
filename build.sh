#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
clang++ -O2 -std=c++17 -fobjc-arc -framework Cocoa -framework QuartzCore -framework AVFoundation -framework ImageIO src/main.mm src/Game.cpp src/GameCombat.cpp src/GameWorld.cpp src/AnimatedMesh.cpp src/BloodImpact.cpp src/CasingVFX.cpp src/FlameVFX.cpp src/ChaseRoad.mm src/GameView.mm src/SkillTreeView.mm src/MenuView.mm src/SpriteLoader.mm src/Audio.mm -o build/ZombieHighway

# Из одного рисунка формируем стандартный набор размеров иконки macOS.
iconset="build/AppIcon.iconset"
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" assets/app_icon.png --out "$iconset/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" assets/app_icon.png --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
python3 packaging/make_icns.py "$iconset" build/AppIcon.icns

# .app — обычная папка-пакет, которую Finder показывает как приложение.
app="Zombie Highway.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources/assets"
cp packaging/Info.plist "$app/Info.plist"
cp build/ZombieHighway "$app/MacOS/ZombieHighway"
cp build/AppIcon.icns "$app/Resources/AppIcon.icns"
rsync -a --delete assets/ "$app/Resources/assets/"
printf 'Готово! Откройте двойным нажатием: Zombie Highway.app\n'
