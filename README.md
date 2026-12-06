# Zombie Highway

Учебная 2.5D-игра для macOS на C++17. Управляй машиной, отбивайся от волн зомби и улучшай оружие. Игровая логика и рендерер написаны на C++, окно, ввод и звук используют Objective-C++ и API macOS.

![Машина, зомби и босс на дороге](docs/screenshots/gameplay.png)

| Главное меню | Дерево навыков | Мастерская |
| --- | --- | --- |
| ![Главное меню](docs/screenshots/main-menu.png) | ![Три ветки навыков пулемёта](docs/screenshots/skill-tree.png) | ![Мастерская во время забега](docs/screenshots/workshop.png) |

## Сборка

Нужны macOS, Python 3 и инструменты командной строки Xcode (`xcode-select --install`).

```sh
git clone https://github.com/MrCronkite/zombie-highway.git
cd zombie-highway
./build.sh
./tests/run.sh
```

Открой `Zombie Highway.app` в Finder. **A/D или ←/→** — движение, **пробел** — огонь, **Tab/Esc** — мастерская, **M** — звук. **Control + Command + F** переключает полноэкранный режим.

## Где читать код

- [GameWorld.cpp](src/GameWorld.cpp) — игровой цикл, волны и движение.
- [GameCombat.cpp](src/GameCombat.cpp) — оружие, попадания и урон.
- [AnimatedMesh.cpp](src/AnimatedMesh.cpp) — отрисовка 3D-моделей.
- [Документация](docs/DEVELOPMENT.md) · [Модели Blender](blender_demo/README.md)

## Дальше

1. Добавить финал забега после второго босса и экран победы.
2. Проверить баланс трёх пушек и удобство мастерской в полном прохождении.
3. Подготовить релиз `v0.1.0` с архивом приложения для macOS.
