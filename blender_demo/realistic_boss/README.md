# Модель босса

`zombie_boss_game.blend` содержит упрощённую сетку, скелет и цикл походки. Откройте сцену и включите воспроизведение на шкале времени. `export_model.py` сохраняет 12 объёмных поз в `assets/boss_3d/boss.mesh`, который загружает игра.

Исходный этап реконструкции хранится в `zombie_boss_high.glb`, а изображение для цвета — в `boss_front_reference.png`. Скрипт `prepare_rig.py` выравнивает сетку и создаёт сцену `zombie_boss_rigged.blend`. Скрипт `prepare_game_boss.py` открывают внутри Blender с загруженной сценой `zombie_boss_rigged.blend`, чтобы подготовить упрощённую версию.
