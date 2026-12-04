# Исходники моделей Blender

| Файл | Содержимое |
|---|---|
| `vehicle/car.blend` | Кузов, упакованная текстура и крепление `WeaponSocket`. |
| `vehicle/interceptor_twin.blend`, `vehicle/interceptor_flame.blend` | Кузов с двойной пушкой или огнемётом. |
| `vehicle/{machine_gun,twin,scatter,flame,rocket,laser}.blend` | Сменные модули оружия. |
| `fast_zombie/fast_zombie.blend` | Бегун, анимация бега и поза попадания. |
| `realistic_boss/zombie_boss_game.blend` | Игровой босс со скелетом. |

Команды из корня проекта, если Blender расположен рядом с игрой

```sh
./Blender.app/Contents/MacOS/Blender -b --python blender_demo/vehicle/build_vehicle.py
./Blender.app/Contents/MacOS/Blender -b --python blender_demo/fast_zombie/create_runner.py
./Blender.app/Contents/MacOS/Blender -b blender_demo/realistic_boss/zombie_boss_game.blend --python blender_demo/realistic_boss/export_model.py
```

Команды обновляют ресурсы в `assets/`. После экспорта запустите `./build.sh`. Требуется Blender 5.3. Файл `Blender.app` устанавливается отдельно.

`addons/local_triposr/` содержит панель импорта сеток из изображений. Для её работы нужно отдельное локальное окружение TripoSR с весами модели. Сборка игры использует уже экспортированные сетки.
