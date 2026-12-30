# Expedition Seven · Где искать изменения

**Область данных.** Код `region_01` обозначает только демонстрационный перевал. В каноне [А — Союз народов](docs/wiki/A/README.md), [01 — Песчаный край](docs/wiki/01/README.md). Старая привязка в заметке о размерах JSON ниже отменена. Для обоих нодов географию определяет геймдиректор отдельно.

Начни с одной строки по задаче. Открывай документы и код по необходимости.

| Задача | Точка входа |
|---|---|
| Новый чат и восстановление контекста | [Порядок чтения](AGENTS.md#новый-чат) · [Статус](STATUS.md) · [Обзор документов](README.md) |
| Новый модуль или ревью | [Семь правил архитектуры](AGENTS.md#семь-правил-архитектуры) · [Описание компонента](docs/architecture/MODULE.md) |
| План и открытые вопросы | [План](docs/PLAN.md) · [Реестр](docs/backlog/README.md) |
| Мир и исследования | [Библия Кайроса](docs/WORLD-BIBLE.md) · [Исследования](research/README.md) |
| Передача работы между моделями | [Роли и подготовка пакета](ai/README.md) |
| Первая публикация, ветки, локальная копия | [Порядок работы](docs/GODOT.md) |
| Версия Godot, запуск, управление, последний результат | [Журнал карты](docs/GODOT-STATUS.md) в рабочей ветке |
| Карта, редактор и рельеф | [Карта модулей ниже](#карта-модулей) |
| Решение о правилах игры | Поиск по теме в [GDD](docs/GDD.md) и последней записи [журнала решений](docs/DECISIONS.md) |
| Генератор или профессии | [Персонажи](docs/CHARACTERS.md) или [классы](docs/CLASSES.md) |
| География и содержание региона | [Указатель нодов](docs/wiki/README.md) → страница нужного нода |
| Текущий приоритет или вопрос | [Статус](STATUS.md) или поиск номера в [реестре](docs/backlog/README.md) |
| Перенос путешествия в Godot | [Оригинал HTML-демки](prototypes/chapter-one/expedition-seven.html) · [Задание Claude](ai/briefs/CLAUDE-JOURNEY.md) |
| Эксперимент HTML | [Прототипы](prototypes/README.md) |

## Карта модулей

Проект карты — [`godot/project.godot`](godot/project.godot), Godot 4.8. Пути ниже считаем от `godot/`. Сцен две, остальное они создают из кода. F5 запускает поход по главе, `scenes/journey.tscn`. Шоукейс перевала — `scenes/main.tscn`, открой её и нажми F6. Состояние и ограничения — в [журнале](docs/GODOT-STATUS.md), слабые места кода — в [обзоре архитектуры](docs/architecture/GODOT-REVIEW.md).

Проверки в таблицах: **данные** — `tests/region_check.gd`, **путь** — `tests/journey.gd`, **снимок** — `tests/shoot.gd`, все три для шоукейса. Для главы: **данные главы** — `tests/chapter_data.gd`, **сверка** с HTML-демкой — `tests/demo_trips.gd`, **случаи** — `tests/chapter_cases.gd`, **карточки** — `tests/play_cards.gd`, **поход** — `tests/chapter_walk.gd`, **снимок главы** — `tests/shoot_chapter.gd`. [Команды](godot/README.md#проверки).

### Поход по главе

Правила не знают о картинке, карта и карточки обращаются к ним через `Session`. Описания: [поход](godot/scripts/journey/README.md), [герои](godot/scripts/party/README.md), [встречи](godot/scripts/encounters/README.md), [бой](godot/scripts/battle/README.md), [карточки](godot/scripts/cards/README.md).

| Задача | Файл и функция | Связь для проверки | Минимальная проверка |
|---|---|---|---|
| Правила пути, время, ночлег, возврат на развилку | `scripts/journey/journey_state.gd` | Сигналы слушают `session.gd` и `journey.gd` | Поход, `-- rules`, сверка |
| Тексты мест, дорог и реплики, часы дорог, лавка и найм в местах | `data/journeys/chapter_one.json` | Имена мест и дорог совпадают с картой | Данные главы |
| Текст встречи, цена, награда, новая сцена | `data/encounters/chapter_one_events.json`, ищи по имени сцены | Имя сцены в `chapter_one.json` | Данные главы |
| Где и как часто случается встреча, отклики, строки итога | `data/encounters/chapter_one.json` | Отметки `flags` в сценах | Данные главы, карточки |
| Имена, подклассы, характеры, реплики героев | `data/heroes/heroes.json` | Порядок записей влияет на генератор | Данные главы, сверка |
| Состав, припасы, голод, усталость, найм, преемник | `scripts/party/party.gd`, `hero.gd` | Встречи, лагерь, бой | Случаи, сверка |
| Временный бой и оценка опасности | `scripts/battle/battle.gd`, `battle_unit.gd`, `battle_forecast.gd`, враги в `data/battle/foes.json` | Отчёт `battle_report.gd` | Сверка, случаи |
| Как бой выглядит | `scripts/battle/battle_stage.gd`, фон — [картина](godot/scripts/scenery/README.md) | Читает `Battle.events` | Снимок главы, `fight=6` |
| Рисунок встречи, привала, фон боя | `data/scenery/grounds.json`, `props.json`, `scripts/scenery/scenery.gd`, привал — `scripts/camp/camp_picture.gd` | `ground` и `props` сцены | Данные главы, снимок главы `scene=`, `camp`, `hour=22` |
| Белый Старец в походе | `scripts/journey/journey_vista.gd`, место — `vistas` в `data/regions/chapter_one.json` | Полёт `vista_show.gd`, пейзаж `vista_gaze.gd` общие с шоукейсом | `tests/chapter_vista.gd`, снимок главы `vista=gaze,17` |
| Образцы рисунков для просмотра | `scripts/samples/samples.gd` → `SHOWN` | Временная сцена, поход о ней не знает | Кнопка на заставке |
| Лечение, разговоры, сон, особые вечера | `scripts/camp/camp.gd`, `data/camp/evenings.json` | Карточки привала | Карточки, сверка |
| Летопись, отметки о решениях | `scripts/chronicle/chronicle.gd`, вид — `scripts/cards/chronicle_cards.gd` | Отметки читают встречи и лагерь | Карточки |
| Записи и загрузка | `scripts/saves/save_store.gd`, состав записи — `journey_state.gd` → `save`, `from` | Номер `FORMAT` | Поход, `-- map x1`, случаи |
| Текст и кнопки любой карточки | [Таблица карточек](godot/scripts/cards/README.md) | Проверки нажимают кнопки по подписи | Карточки, снимок главы `card=` |
| Часы, припасы, верхние кнопки, реплики на экране | `scripts/journey/journey_hud.gd` → `refresh` | Читает `Session` | Снимок главы, широкий и узкий экран |
| Выбор дороги на карте | `scripts/journey/road_signs.gd` | Касания приходят из `map_camera.gd` | Снимок главы `f:e0:pick=e1a` |
| Камера похода, следы спутников, встречный, лагерь на карте | `scripts/journey/journey.gd` → `_camera`, `behind`, `_meet`, `_sync_camp` | Место для лагеря ищет `region.gd` → `free_spot` | Поход, `-- map x1` |
| Подключить новую игровую систему | Своя папка в `scripts`, объект внутри `JourneyState`, место — дорога и доля пути, а не координаты | Состояние не знает о картинке, система сама умеет `save` и `restore` | Поход |

### Общие модули карты

Ими пользуются обе сцены. После правки запускай проверки и главы, и шоукейса.

| Задача | Файл |
|---|---|
| Кривая дороги: точка, направление, расстояние | `scripts/road_path.gd` |
| Масштаб, перетаскивание, щипок, касание | `scripts/map_camera.gd` |
| Чёткость и плотность экрана | `scripts/screen_quality.gd` |
| Цвета, шрифты и вид кнопок | `scripts/ui_look.gd` |
| Много рисунков одной сеткой: лес, тени | `scripts/quad_mesh_2d.gd` |

### Поведение карты и шоукейса

| Задача | Файл и функция | Связь для проверки | Минимальная проверка |
|---|---|---|---|
| Ход отряда, остановка, конец пути | `scripts/main.gd` → `advance`, `_advance_map`, `toggle_go` | Время суток, туман войны | Путь |
| Камера карты: масштаб, следование, края | `scripts/map_camera.gd`, цель камеры в `scripts/main.gd` → `_camera` | Нырок к отряду начинается с этой камеры | F5: приблизить, отдалить, утащить карту к краю |
| Переход с карты к раскрытию и обратно | `scripts/vista_show.gd` → `_fly`, скорость на стыке — `VistaGaze.SWAP_SPEED`, ключи камеры в данных | Общий для главы и шоукейса. Первый кадр сцены должен совпасть с последним кадром карты | `tests/vista_flight.gd`, путь, кнопка «К Белому Старцу» |
| Раскрытие взглядом вверх | `scripts/vista_gaze.gd`, ключи камеры и краски в данных: `vistas` → `elder` | Титр в `scripts/hud.gd`, тема в `scripts/sound_scape.gd` | Снимок `gaze:17` |
| Пейзаж сбоку | `scripts/vista_side.gd`, слои в данных: `vistas` → `gorge` | Туманная завеса `veil` в `scripts/main.gd` | Снимок `side:9` |
| Туман войны: дальность, скорость, что закрывает обзор | `scripts/war_fog.gd` → `look`, `_cast`, `_step_rows` | Высоты гор и `elevation` в данных | Путь, снимок `walk:900` |
| Растекание краски, пергамент, бледнеющая память | `shaders/ink.gdshaderinc` → `bleed`, `paper`, `memory` | Все шейдеры карты и раскрытия | Снимки карты и раскрытия |
| Смена суток, цвет, длина теней | `scripts/daylight.gd` → `KEYS`, `set_hour` | Общие параметры шейдеров `g_tint`, `g_haze`, `g_night`, `g_sun` | «Ещё» → ползунок времени |
| Горы, деревья, тени, облака, птицы, дым на карте | `scripts/map_view.gd` → `_build_mountains`, `_build_trees`, `_build_props`, `_build_air`, `animate` | `shaders/stand.gdshaderinc`, `map_shadow.gdshader` | Снимок `walk:900` |
| Размер и шаг героев | `scripts/map_view.gd` → `HERO_H`, `HERO_GAP`, `pose_hero` | Пейзаж сбоку берёт те же размеры | F5, «Ещё» → размер героев |
| Кнопки, часы, титры | `scripts/hud.gd` | Читает состояние `main.gd` напрямую | F5, узкое и широкое окно |
| Музыка, ветер, костёр, бой, короткие звуки | `scripts/sound_scape.gd`, файлы в `audio/`, сборка `tools/make_audio.py` и `make_sounds.py` | Режим и близость особого места из `main.gd`, `around` и `play` из `journey.gd` | На слух |

### Данные и ресурсы

[Форматы файлов](godot/data/README.md).

| Задача | Где менять | Связь для проверки | Минимальная проверка |
|---|---|---|---|
| Карта главы: дороги, реки, горы, дома, вид местности | `data/regions/chapter_one.json`, затем `python3 tools/regions/build_region.py chapter_one` | Дорога рисуется по тем же точкам, по которым идёт отряд | Команда пишет «ничего» в обеих строках «закрыто», данные главы, снимок |
| Вид дорог, рек, берегов, травы на карте главы | `shaders/map_land.gdshader` | Поля расстояний из сборщика | Снимок главы |
| Цвет земли, густота леса, малые холмы | `tools/painter/land.cpp`, `tools/regions/build_region.py` | Картинки `art/chapter_one` пересобираются | Снимок главы |
| Новые предметы главы | `tools/painter/props_chapter.cpp` | Атлас `art/chapter_one/map/atlas.webp` | Снимок главы |
| Шоукейс: передвинуть гору, дерево, надпись, туман, облако | `data/regions/region_01_pass.json` → `massifs`, `trees`, `labels`, `mist`, `clouds` | Обзор отряда, вид у места раскрытия | Данные, F5 |
| Шоукейс: изменить дорогу | `road` в том же файле **и** рисунок земли `art/region_01/map/gr.webp` | Дорога нарисована на земле, данные ведут только отряд | Данные, путь, глазами вся дорога |
| Шоукейс: добавить особое место | Новая запись в `vistas` (`side` или `gaze`) и картинки в `art/region_01/vista`. Второе раскрытие `gaze` пока требует правки `_build_ground` | Порядок мест по дороге | Данные, кнопка места |
| Как читается регион | `scripts/region.gd`. Имя шоукейса задано в `scripts/main.gd` → `_ready`, имя края главы — в файле похода | Все виды карты | Данные, путь |
| Заменить рисунок горы | Одинаковые имя и размер в `art/region_01/map` (краска) и `sketch` (чернила) | Размеры в `data/regions/region_01_art.json` | Данные, снимок |
| Нарисовать новые горы программой | `tools/painter`, упаковка `tools/pack_art.py`, исходники `tools/source` | [Пересборка картинок](godot/README.md#пересборка-картинок) | Снимок |
| Листы героев шоукейса | `tools/heroes/render.js` → `art/heroes` | 12 кадров в строке, 4 строки | Снимок |
| Фигурки подклассов, врагов и встречных в главе | `tools/heroes/looks.js` (вид — `figure.js`, `foe.js`, `folk.js`, спина — `back.js`) и `pack_looks.py` → `art/looks`, `art/backs`, `art/foes`, `art/folk` | Кадры читает `scripts/look_sheet.gd`, имя листа даёт `Hero.look()` | Данные главы, снимок главы |
| Земля, дали, повозки, шатры для картин | `tools/painter/scene_land.cpp`, `scene_props.cpp`, затем `python3 tools/painter/pack_scenes.py [имя]` → `art/scenery` | Имена в `data/scenery` | Данные главы, снимок главы |
| Сборка для браузера и Windows | `export_presets.cfg`, `web/shell.html`, `tools/build_web.py` | [Команды](godot/README.md#сборка) | Полный экспорт |

`chapter_one_scatter.json` весит 280 КБ, его пишет программа, открывать не нужно. `chapter_one_events.json` весит 87 КБ, ищи сцену по имени. `tests/data/demo_trips.json` — записи для сверки, руками не править. `region_01_pass.json` весит 60 КБ, из них 43 КБ занимает одна строка `trees`. Ищи нужный раздел по ключу и не открывай файл целиком. Регион в файлах назван `region_01`, но это регион [А](docs/wiki/A/README.md), а не 01 «Песчаный край».

**Поправка к предыдущему абзацу.** Указание на принадлежность `region_01` к А устарело. Пользуйся [статусом шоукейса](docs/GODOT-STATUS.md).

Для самостоятельных компонентов используй [шаблон](docs/architecture/MODULE.md). Подробности держи рядом с компонентом. Изменение путей, владельца данных или запуска сопровождай исправлением соответствующей строки. История правок хранится в Git.
