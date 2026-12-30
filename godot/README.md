# Expedition Seven: путешествие в Godot

Первая глава целиком, от Северной Палаты Дорог до границы края, и шоукейс «Ветреный перевал»: движок 4.8, renderer Compatibility, GDScript с типами. [Состояние и ограничения](../docs/GODOT-STATUS.md) · [Где что менять](../PROJECT-INDEX.md#карта-модулей)

## Запуск
1. Откройте Godot 4.8 (обычную версию, не .NET), нажмите «Импорт» и выберите `project.godot`.
2. Первое открытие занимает около минуты: движок готовит картинки.
3. F5 запускает главу. Для шоукейса откройте `scenes/main.tscn` и нажмите F6.

В обеих сценах карту можно перетаскивать, колесо и щипок меняют масштаб. В главе ×1, ×3 и ×10 задают темп дороги, на развилке дорога выбирается в карточке или касанием на карте. С клавиатуры цифры нажимают кнопки карточки по порядку. Поход записывается сам после каждого решения. В шоукейсе пробел останавливает отряд, касание во время пейзажа возвращает к карте.

## Три уровня показа в шоукейсе
| Уровень | Когда | В данных |
|---|---|---|
| Вид сверху | Вся дорога | сам файл нода |
| Пейзаж сбоку | Заметное место, 2–4 на нод | `vistas`, `"type": "side"` |
| Раскрытие взглядом вверх | Главное место нода, обычно одно | `vistas`, `"type": "gaze"` |

Оба раскрытия описаны в `data/regions/region_01_pass.json`. Ещё один пейзаж сбоку добавляется записью в `vistas` и картинками, код менять не нужно. Второе раскрытие в том же регионе пока требует правки `map_view.gd`: подробная земля хранится в одном экземпляре.

## Файлы
| Папка | Что внутри |
|---|---|
| `data` | Края, поход, герои, встречи, враги, [описание форматов](data/README.md) |
| `scripts/journey` | Поход и сцена главы, [описание модуля](scripts/journey/README.md) |
| `scripts/party` | Герои и отряд, [описание](scripts/party/README.md) |
| `scripts/encounters` | Встречи, [описание](scripts/encounters/README.md) |
| `scripts/battle` | Временный автобой, [описание](scripts/battle/README.md) |
| `scripts/cards` | Карточки и кнопки, [описание](scripts/cards/README.md) |
| `scripts/camp`, `chronicle`, `saves` | Привал, Летопись, записи: по одному файлу |
| `scripts/dice.gd`, `words.gd` | Случайность с зерном, числа и время по-русски |
| `scripts/scenery` | Картины встреч, привала и боя, [описание](scripts/scenery/README.md) |
| `scripts/samples` | Образцы рисунков без прохождения, временная сцена `scenes/samples.tscn` |
| `art/looks`, `art/backs`, `art/foes`, `art/folk` | Фигурки 13 подклассов, они же со спины, 11 врагов и встречные: перо и акварель |
| `art/scenery` | Земля, дали и предметы для картин |
| `art/chapter_one` | Рисунки главы. Горы и часть предметов общие с `region_01` |
| `tools/regions` | Сборка большого края из данных одной командой |
| `art/region_01/map` | Рисунки карты в краске |
| `art/region_01/sketch` | Те же рисунки чернилами: яркость — это чернила |
| `art/region_01/vista` | Крупные рисунки для пейзажей |
| `art/heroes` | Листы героев: шаг, стойка, шаг со спины, стойка со спины; `_big` для крупного плана |
| `scripts/region.gd` | Читает файл нода |
| `scripts/map_view.gd` | Вид сверху |
| `scripts/war_fog.gd` | Туман войны: что открыто и что видно сейчас |
| `scripts/daylight.gd` | Свет по часам |
| `scripts/vista_side.gd` | Пейзаж сбоку |
| `scripts/vista_gaze.gd` | Раскрытие взглядом вверх: сам пейзаж |
| `scripts/vista_show.gd` | Полёт камеры с карты к пейзажу и обратно, общий для главы и шоукейса |
| `scripts/map_camera.gd`, `road_path.gd`, `screen_quality.gd`, `ui_look.gd`, `quad_mesh_2d.gd` | Общие части обеих сцен: камера, дорога, чёткость, вид кнопок, лес одной сеткой |
| `scripts/main.gd` | Шоукейс: ход пробы и переходы между видами |
| `scripts/hud.gd` | Кнопки и титры шоукейса |
| `scripts/sound_scape.gd` | Музыка, ветер, костёр, бой и короткие звуки |
| `shaders/ink.gdshaderinc` | Пергамент, растекание краски, бледнеющая память, свет |
| `tools` | Рисовальщик гор, листы героев, музыка и звуки, запись походов демки, сборка для браузера. В игру не входит |
| `tools/source` | Исходные рисунки в краске и чернилах и данные HTML-пробы |
| `tests` | Проверки |

## Как устроено раскрытие
1. Камера карты падает к отряду (`dive_seconds`), пока в кадре не останется одна земля.
2. В этот момент карта подменяется сценой с тем же куском земли, поэтому шва не видно.
3. Камера идёт по ключам `camera`: положение, наклон, угол обзора. Краска поднимается вслед за взглядом по ключам `wash`.
4. Всё в сцене нарисовано: плоские листы стоят на разном расстоянии, объём создаёт перспектива.
5. После возврата гора и стан остаются раскрашенными на карте (`reveal`).

Подмена происходит на ходу: камера карты заканчивает спуск с той скоростью, с которой начинает камера пейзажа (`VistaGaze.SWAP_SPEED`). Это проверяет `tests/vista_flight.gd`.

Вокруг места раскрытия на карте не должно быть деревьев и камней, иначе подмена станет заметна. В главе их убирает поле `clear`, в файле шоукейса лишнее убирают из `trees` и `massifs` вручную.

## Проверки
Глава:
```
godot --headless --path . -s tests/chapter_data.gd             # карта и поход согласованы, рисунки на месте
godot --headless --path . -s tests/demo_trips.gd               # те же решения, что в HTML-демке, дают тот же поход
godot --headless --path . -s tests/chapter_cases.gd            # караван, четвёртый в отряд, одиночка, преемник, гибель, загрузка
godot --headless --path . -s tests/play_cards.gd -- 12 1       # 12 походов кнопками карточек без карты
godot --headless --path . -s tests/chapter_walk.gd -- rules    # все маршруты и правила пути
godot --headless --path . -s tests/chapter_walk.gd -- map x1   # вся игра на карте до выхода x1, так же x2
godot --headless --path . -s tests/chapter_vista.gd             # Белый Старец в главе: один раз, часы стоят, загрузка; -- 0, 1, 2 — по третям
godot --headless --path . -s tests/vista_flight.gd              # камера летит к месту без остановки
godot --headless --path . -s tests/bench.gd -- chapter         # время расчётов на кадр
godot --path . -s tests/shoot_chapter.gd -- папка 1280x760 f:e0:pick=e1a n:e3a:at=.5:hour=22:camp b:e3a:heroes=3:fight=6   # снимки
```
Каждая занимает от секунды до четверти минуты, их можно запускать одновременно. Параметры снимков описаны в начале `shoot_chapter.gd`.

Записи для сверки лежат в `tests/data/demo_trips.json`. Больше походов: `node tools/demo/record_trips.js 100 походы.json 500`, затем `tests/demo_trips.gd -- походы.json`. Нужен Playwright с Chromium.

Шоукейс:
```
godot --headless --path . -s tests/region_check.gd     # файл нода без ошибок
godot --headless --path . -s tests/journey.gd          # весь путь, оба вида, пропуск, повтор
godot --headless --path . -s tests/bench.gd            # время расчётов на кадр
godot --path . -s tests/shoot.gd -- папка 1280x760 a:walk:900 b:gaze:17 c:side:9   # снимки
godot --path . --disable-vsync -s tests/profile.gd     # сколько стоит каждая часть картинки
godot --path . --write-movie ролик.avi --fixed-fps 24 -s tests/film.gd -- elder 30    # ролик особого места
```
После свежего клонирования сначала выполните `godot --headless --path . --import`. Папка для снимков должна существовать.

## Сборка
Нужны шаблоны экспорта 4.8. Папку `build` движок сам не создаёт. Для браузера:
```
mkdir -p build/web build/web_showcase build/windows && touch build/.gdignore
godot --headless --path . --export-release Web && python3 tools/build_web.py
godot --headless --path . --export-release "Web showcase" && python3 tools/build_web.py showcase
```
Получатся страница с файлами в `build/page` и один автономный файл `build/expedition-seven_chapter.html`, для шоукейса — такие же с пометкой `showcase`.

Для Windows: `godot --headless --path . --export-release Windows build/windows/expedition-seven.exe`

## Пересборка картинок
Для игры не нужна: готовые картинки уже в `art`. Землю, лес и предметы главы собирает одна команда, она описана в [данных](data/README.md). Для новых крупных гор и героев одной команды пока нет, шаги разделены:

1. `tools/painter` на C++ рисует горы, землю и предметы. `run.sh` собирает и запускает `mount`, `ground`, `props` для карты. Крупные рисунки раскрытия (`mount_vista`, `props_vista`, `field near`, `field vale`) собираются теми же ключами `g++` вручную.
2. `node tools/heroes/render.js <папка>` рисует листы героев, нужен Playwright с Chromium.
3. `python3 tools/pack_art.py tools/source <out рисовальщика> <папка героев>` раскладывает всё в `art`, нужны numpy и Pillow.
4. `python3 tools/make_audio.py <временная папка>` собирает музыку и ветер, `tools/make_sounds.py` — костёр, гул боя и короткие звуки. Нужны numpy и ffmpeg.
5. `node tools/heroes/looks.js <папка>`, затем `python3 tools/heroes/pack_looks.py <папка>` — фигурки подклассов и врагов, лицом и со спины.
6. `python3 tools/painter/pack_scenes.py [имя]` — земля, дали и предметы для картин. Нужны g++, numpy и Pillow.

`tools/make_region_01.py` один раз перевёл данные из HTML-пробы. Повторный запуск сотрёт ручные правки файла региона, поэтому правьте сам файл.

Шрифты Kurale и PT Serif распространяются по лицензии OFL, тексты лежат рядом с ними.
