# Ability Draft (Civilization VI)

A draft for **Civilization VI: Gathering Storm** — in multiplayer (LAN or internet), hot seat and single player.
Instead of picking a ready-made leader with their civilization, every player builds their own combination:
a **leader**, a **civilization** and four **unique items** are picked separately, each from its own menu.

Version 0.2.0 · [changelog](CHANGELOG.md) · author: enjoymyragga ([github.com/maksdk87](https://github.com/maksdk87)) · license: MIT (see below)

## What it does

- Menus for **leader**, **civilization**, **unique district**, **unique building**, **unique improvement** and **unique unit**.
  The leader brings only the leader ability, the civilization only the civilization ability; the picked unique
  items become the player's own (the game itself handles costs, placement rules, the replaced base item,
  techs and civics, repairs and the Civilopedia).
- Leaders are unique per game; civilizations and items may repeat between players.
- Any menu can be **Random**: it is rolled when the player readies up and stays secret until the game starts.
  The host rolls the AI slots too (also AI slots added after the host readied up) and rolls the four items of
  any player whose draft menus stayed "Random".
- **Bans**: one "Bans" row after "List of leaders 2" on the Game Setup settings tab (label + "Choose" button) opens one window with six tabs (leaders, civilizations, districts, buildings,
  improvements, units), each a checkbox list (like banning natural wonders). Checked = available. Banned
  entries are removed from menus and excluded from random rolls. In multiplayer only the host can edit bans.
- Leaders and civilizations from **BBG** and **BBG Expanded** (and other installed leader/civilization packs
  present in the pool index) can be drafted; civilizations and items follow the current game database. Bolívar
  always keeps Comandante General and BBG Austria always keeps Great Diplomat — these mechanics are not menu items.
- An ability that names a district or building works with every district or building of that kind — a unique
  one or the one it replaces (Gaul's campus bonus works with a Seowon, Lincoln's industrial zone with a Hansa,
  and so on). Leader agenda abilities are also matched to the kind.
- Korea and the Maya: the mine/farm bonus next to the Seowon/Observatory belongs to the civilization ability,
  +1 for each adjacent district of the kind. The Tolteca (Pochteca) Enclave governor point belongs to the
  player with the enclave, not to every player in a Teotihuacan game.
- Game option **Stock binding** has been removed.
- Start biases from the draft work with **Better Balanced Starts (BBS)** and **Better Balanced Map (BBM)**
  (the mod detects which algorithm is placing starts). Sea-related picks pull to the coast; the Open-Air Museum
  acts like "King of the North"; Lady Six Sky has "away from the sea" and Maya keeps its own bias. With BBM,
  naval units and Menelik's hills do not add extra start preferences and preferences set in BBM for civilizations
  stay BBM's own.
- Works alongside **Multiplayer Helper (MPH)**: Ability Draft does not replace the lobby screen, so MPH's
  Mod Check button, map bans/votes and lobby controls stay visible and functional. Full integration with
  MPH's tournament ban/pick phases is not guaranteed in this version.
- Lobby and ban texts in all 12 languages of the game (English and Russian checked, others not reviewed by
  native speakers).

## Requirements and limits

- Gathering Storm rules only. With other rules the draft menus are hidden and the game starts as usual.
- Up to 12 multiplayer players (14 draft bit slots exist in the database layer).
- All players need the same version of the mod. Subscribe in the Workshop before joining a lobby when possible.
- If the mod was downloaded automatically while joining a multiplayer lobby, draft menus appear after leaving
  and rejoining the lobby (no game restart needed); players who stay without menus get their four items rolled
  by the host at random.

## Installation

Subscribe in the Steam Workshop ([item 3822159719](https://steamcommunity.com/sharedfiles/filedetails/?id=3822159719)), or copy the folder `PoC_DraftTransport` from this repository
into

```
Documents\My Games\Sid Meier's Civilization VI\Mods
```

If testing a local copy next to the Workshop subscription, disable the Workshop copy of Ability Draft in
Additional Content (both have the same mod id). After changing mod files on disk, restart the game completely.

The folder name and the mod id are kept from the prototype ("PoC Draft Transport"), so saves and subscriptions
stay valid.

## How it works

1. **Lobby (`Lua/PlayerSetupLogic.lua`)**: our file is included by the game's (or MPH's) `StagingRoom.lua` and
   `AdvancedSetup.lua`. It adds the five menus as player parameters and leader/civilization filters, and loads
   `Lua/POCD_Bootstrap.lua`.
2. **External UI layer (`UI/POCD_LobbyLayer.xml/.lua`, loaded dynamically via `LoadNewContext`)**:
   `StagingRoom.lua` and `StagingRoom.xml` are **not replaced** — vanilla or MPH lobby runs with all its own
   controls. `POCD_Bootstrap.lua` wraps a few global lobby functions (`GetPlayerEntry`, `UpdatePlayerEntry`,
   `SetLocalReady`, `StartLaunchCountdown`) and `Network.LaunchGame`/`Network.HostGame`, and talks to our layer
   over per-screen `LuaEvents` channels (`POCD_*_StagingRoom` / `POCD_*_AdvancedSetup`). The layer draws the
   five menu buttons into player rows and hosts the picker, tooltips and the 6-tab ban window.
3. **Picks to the database**: before launch the host resolves remaining Random picks and writes pick numbers
   as bits `POCD_S<slot>_<L|C|D|B|I|U>_B<bit> = 1` in `GameConfiguration` (all-or-nothing per slot: a slot never
   writes civilization/item bits without a leader bit). For every bit `.modinfo` has a `ConfigurationValueMatches`
   criterion and a tiny `UpdateDatabase` action (`Data/S/*.sql`) that inserts one row into `POCD_SlotBits`.
4. **Gameplay SQL**: `Data/POCD_Apply.sql` turns bits into traits and applies leader/civilization mechanics;
   `Data/POCD_Abilities.sql` makes abilities work with drafted items; `Data/POCD_StartBias.sql` and
   `Maps/Utility/MapEnums.lua` hook BBS (`__FindBias`, `IsTundraCiv`) and BBM (`CivilizationAssignSpawn.GetBiases`).

Nothing is changed in a game without the draft (all changes depend on drafted slots).

## Repository layout

| Path | What |
|---|---|
| `PoC_DraftTransport/` | the mod, exactly as it is uploaded to the Workshop |
| `tools/build_mod.py` | generator of the per-slot files (see below) |
| `CHANGELOG.md` | changes by version |
| `AbilityDraft_0.2.0_change_notes.txt` | Steam Workshop change summary for 0.2.0 |

## Generator (`tools/build_mod.py`)

Regenerates only the generated parts of the mod: `Data/S/*.sql`, the `C_POCD_S*` criteria, `A_POCD_S*` actions and
the `Data/S/` file list in the `.modinfo`, the pick index (`POCD_Index`) in `Data/POCD_Schema.sql` and
`Config/POCD_Config.sql`, the bits per menu and the number of slots. Everything else in the `.modinfo` is edited by
hand.

With `--pool-db` it keeps the existing `POCD_Index` numbers and appends new pool entities at the end of their
category (indices do not shift). Item categories are read from the gameplay tables (`Districts`, `Buildings`,
`Improvements`, `Units`), not from name prefixes. Run `--pool-db` against a database generated with the mod pool
you want as the union (for 0.2.0 the index is the union of vanilla GS and BBG + BBG Expanded: 89 leaders,
57 civilizations, 19 districts, 20 buildings, 26 improvements, 71 units).

```
python tools/build_mod.py PoC_DraftTransport --check          # report what would change
python tools/build_mod.py PoC_DraftTransport                  # keep the index, regenerate the rest
python tools/build_mod.py PoC_DraftTransport --pool-db DebugConfiguration.sqlite --gameplay-db DebugGameplay.sqlite
```

## Bug reports

Please use the discussion [**Ability Draft Bugs**](https://github.com/maksdk87/Ability-Draft-Civilization-VI/discussions/1). Helpful to attach:

- the logs from `%LOCALAPPDATA%\Firaxis Games\Sid Meier's Civilization VI\Logs`: `Lua.log`, `Database.log`,
  `Modding.log` (they are overwritten at every game start, so copy them right after the problem);
- the list of enabled mods, the map type and size, the number of players;
- the picks of the affected player and what you expected to happen. In `Lua.log` look for lines with
  `[POCD]` (`LoadNewContext`, `Layer`, `POCD_SB`).

## Credits

Thanks to:

- the Better Balanced Game team ([github.com/CivilizationVIBetterBalancedGame](https://github.com/CivilizationVIBetterBalancedGame))
  and the BBG Expanded authors;
- 57F@n and D. / Jack The Narrator — Better Balanced Starts ([github.com/57fan/Civ6-BBS-2](https://github.com/57fan/Civ6-BBS-2));
- BaNiPouZ and Talasta — Better Balanced Map;
- Cisco and D. / Jack The Narrator — Multiplayer Helper;
- Lee "LeeS" Shipp — Civilization 6 Modding Guide;
- the editors of the Civilization Wiki (Fandom);
- Firaxis Games.

Initial releases made with the help of Claude Opus 5.5 by Anthropic; 0.2.0 built with Kimi Code.

## License

The mod's own code is under the MIT license (see `LICENSE`).
`Lua/PlayerSetupLogic.lua` and `Maps/Utility/MapEnums.lua` are modified copies of Civilization VI files;
those parts remain the property of Firaxis Games / 2K and are not covered by the MIT license. Civilization,
Firaxis and 2K are trademarks of their respective owners.

---

## Кратко на русском

Драфт для Civilization VI: Gathering Storm — в сетевой игре (LAN / интернет), хотсите и одиночной игре. Лидер,
цивилизация и 4 уникальных объекта выбираются отдельно; лидер даёт только способность лидера, цивилизация — только
свою. Есть тайный «Случайный» бросок при нажатии «Готов» и меню банов: одна кнопка открывает окно с 6 вкладками
(лидеры, цивилизации, районы, здания, улучшения, юниты) и галочками доступности. «Стоковая привязка» убрана;
Боливар всегда получает главнокомандующего, Австрия (BBG Expanded) — великого дипломата. Пул поддерживает лидеров,
цивилизации и объекты BBG и BBG Expanded; предпочтения старта работают и с BBS, и с BBM. Мод не заменяет экран лобби:
меню драфта работают рядом с кнопками Multiplayer Helper (полная связка с турнирным баном/пиком MPH в этой версии
не гарантируется). Только правила GS. Установка — подписка в Мастерской или папка `PoC_DraftTransport` в
`Документы\My Games\Sid Meier's Civilization VI\Mods` (при тесте локальной копии отключите подписанную в Мастерской,
т.к. id совпадает). Изменения — в [CHANGELOG.md](CHANGELOG.md), ошибки — в [Ability Draft Bugs](https://github.com/maksdk87/Ability-Draft-Civilization-VI/discussions/1).
