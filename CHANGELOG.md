# Changelog

Workshop: [3822159719](https://steamcommunity.com/sharedfiles/filedetails/?id=3822159719) ·
bugs: [Ability Draft Bugs](https://github.com/maksdk87/Ability-Draft-Civilization-VI/discussions/1)

## 0.2.0 — 2026-12-31

### Added
- Draft in single player (main Create Game and Advanced Setup) and hot seat, in addition to LAN/internet multiplayer.
- In-game draft picks viewer: a round button under each met player's ribbon stats opens a list of their picks; click a row to read leader or civilization abilities and item descriptions, in an auto-sized box (visible only after meeting players).
- Draft ban menu: a "Bans" row right after "List of leaders 2" on the Game Setup tab opens one window with 6 checkbox tabs (only the host edits bans in multiplayer).
- BBG and BBG Expanded leaders, civilizations and unique items in draft menus, random rolls and ban lists (Bolivar's Comandante General and BBG Austria's Great Diplomat stay their own mechanics).
- Multiplayer Helper compatibility: draft menus run inside MPH's lobby alongside its own buttons.

### Changed
- "Stock binding" option removed.
- Start biases work with BBS and BBM (in BBM sea units do not pull starts to the coast and Menelik's hills are not added); Maya and Lady Six Sky keep "away from the sea".
- Uniform draft button size and spacing; ban tab counters show available (unbanned) item counts.
- Leader hover tooltip shows only the leader's ability description, without civilization ability and unique items.
- Buttons and menus are labeled "Bans" and "Choose" ("Баны" / "Выбрать").

### Fixed
- Game start database failure with BBG 7.5.1 and BBG Expanded 2.1 (Swahili Al Hasan and Vercingetorix gameplay files missing when BBGE skips them).
- Ability Draft rules not applying after BBG overrides; rules now run after BBG's final overrides.
- Map generation crash on Gathering Storm map scripts (missing reef feature constant).
- BBM falling back to unbalanced Firaxis starts when draft picks added secondary coastal rules.
- Missing, inactive or drifting draft buttons in single player; draft menus work for the human and AI rows in both single player screens and multiplayer.
- Owl's "Lord of the West" trade route and enclave production bonuses now come from her leader ability instead of her agenda trait, and her enclave trade route bonus works with Tolteca's enclave district.
- Tolteca Enclave governor point belongs only to the player who drafted the enclave.
- Long freezes when pressing Ready, and a local random leader not resolved in time before countdown bits were written (could leave the player outside the draft).


## 0.1.3 — 2026-10-22

### Changed
- Comandante General is Simón Bolívar's own mechanic: no longer in the unique unit menu; Bolívar always gets it, other players never.
- Dido can move her capital to any city with a harbor (Harbor, Cothon or Royal Navy Dockyard); other players with a Cothon no longer see this project.

## 0.1.2 — 2026-10-18

### Fixed
- Ability bonuses for districts and buildings no longer stack 2–3 times (Brazil campus +9, Sundiata's Sukiennice 4 writing slots).
- Players who got the mod while joining a lobby now get a draft: the host rolls their items, their civilization is their leader's.
- Better Balanced Starts no longer fails with a civilization nobody picked in the menu (e.g. Mongolia).

### Added
- Host chat note for players without the draft menus: rejoin the lobby.
- Stock binding state and host rolls in the host's Lua.log.

## 0.1.1 — 2026-10-18

- First public version: lobby draft of leader, civilization and four unique items for Gathering Storm multiplayer, secret Random picks, Stock binding option, BBS start biases, up to 12 players.

---

## Кратко на русском

- **0.2.0:** драфт также в одиночной игре и хотсите; баны всех шести категорий в одном окне по одной кнопке (с галочками); пул и стартовые бонусы с BBG, BBGE и BBM; работает вместе с MPH в одном лобби без потери кнопок MPH; «Стоковая привязка» убрана (Боливар и Австрия всегда сохраняют свои механики); майя и Леди Шесть Небес сохраняют удалённость от моря.
- **0.1.3:** главнокомандующий — только механика Боливара (не в меню, у Боливара всегда); Дидона переносит столицу в любой город с гаванью или её аналогом, другим игрокам с котоном проект не виден.
- **0.1.2:** бонусы способностей к районам и зданиям больше не удваиваются; игроки, скачавшие мод при входе в лобби, получают драфт от хоста; BBS не отказывает из-за невыбранных цивилизаций; хост пишет таким игрокам «перезайдите в лобби».
- **0.1.1:** первая публичная версия.
