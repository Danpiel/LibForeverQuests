# LibForeverQuests

A library for World of Warcraft: Forever addons: the game's quests, who gives and takes each and
where, the quests before and after it, what it asks for and what it gives. Free to use in any addon
and by AI agents (MIT), updated three times a day by CI as the game and its players' data change.

- **What's in it:** about 5300 quests with their level, side, races and classes, kind (group, dungeon,
  raid, PvP), zone or category, and whether they repeat; who gives nearly every one of them (creatures,
  objects, items) and who takes about 3800, with some 3000 creatures and objects by name and place; the
  quests needed before about 2650; objectives, items given and to choose from, money and experience.
- **Where it comes from:** EG Link (the quests as the server described them to players' games, and who
  players saw give and take them), AllTheThings (who gives a quest and the quests before it), Chain
  Reaction's players (quest givers and places, recorded in game and gathered at cr.danpiel.net) and the
  game itself (its client tables and its server's hotfixes). No data from private-server emulators
  (CMaNGOS, VMaNGOS, TrinityCore), Wowhead, other sites or QuestieDB: see [NOTICE.md](NOTICE.md).
- **How fresh:** [a workflow](.github/workflows/update.yml) rebuilds the data three times a day (13:47,
  21:47 and 5:47 UTC) and releases a new version when anything changed. Versions are dates
  (`2026.12.22`, `2026.12.22.2` for a second one that day).
- **Checked against the game:** before a release, every item, zone, category, spell, race and map the
  data names is checked against WoW Forever's own data: the client build's tables and the server's
  hotfixes ([verify_export.py](https://github.com/Danpiel/dLootTable/blob/main/tools/verify_export.py)).
  The client has no table of quests, so who gives them and their order rest on the sources above. A
  difference the last release didn't have stops the release.
- **Light:** a quest is kept as a short string and read when it's asked for: about 1.7 MB in memory for
  all of them, and 2.7 MB more once an addon looks quests up by zone, creature or item.

The data is also in [dataset/forever-quests.json](dataset/forever-quests.json), for programs other than
addons. What reputation a quest gives is in
[LibForeverFactions](https://github.com/Danpiel/LibForeverFactions), what drops an item it asks for in
[LibForeverLoot](https://github.com/Danpiel/LibForeverLoot): the IDs are the same.

**Public API and MCP server.** The same data, always its newest release, is open to everybody at
**[foreverdata.danpiel.net](https://foreverdata.danpiel.net)**: people, programs and AI agents, with no key or
sign-up. It has a JSON API (search by name, a quest with its givers, chain and rewards, a zone's or dungeon's
quests), the whole dataset as JSON, and an MCP server for AI assistants:

```
claude mcp add --transport http forever-data https://foreverdata.danpiel.net/mcp
```

A new release reaches it within minutes.

## Using it

LibForeverQuests is a [LibStub](https://www.wowace.com/projects/libstub) library. Embed it in your
addon, LibStub first:

```
## Interface: 16001
Libs\LibStub\LibStub.lua
Libs\LibForeverQuests\lib.xml
```

With the BigWigs packager, through `.pkgmeta` (a release tag, or `main` for the newest data):

```yaml
externals:
  Libs/LibForeverQuests:
    url: https://github.com/Danpiel/LibForeverQuests.git
    tag: latest
```

Or copy the `LibForeverQuests` folder from a
[release](https://github.com/Danpiel/LibForeverQuests/releases) zip. The zip also works as an addon of
its own (`Interface\AddOns\LibForeverQuests`). When several addons carry copies, the newest one loaded
wins: its data is the one everybody sees.

```lua
local LFQ = LibStub("LibForeverQuests-1.0")
local race, class = select(3, UnitRace("player")), select(3, UnitClass("player"))
local side = UnitFactionGroup("player") == "Alliance" and 1 or 2

-- the quests given on this map that the character can take now
for _, questID in ipairs(LFQ:GetQuestsOnMap(C_Map.GetBestMapForUnit("player"), side)) do
	local quest = LFQ:GetQuest(questID)
	local all, any = LFQ:GetMissingQuests(questID)
	if LFQ:IsForCharacter(questID, race, class) and (quest.minLevel or 1) <= UnitLevel("player")
		and #all == 0 and #any == 0 and not C_QuestLog.IsQuestFlaggedCompleted(questID) then
		local giver = LFQ:GetQuestStarts(questID)[1]
		print(quest.level, LFQ:GetQuestTitle(questID), giver.name, giver.x, giver.y)
	end
end

-- an item in a tooltip: the quests that ask for it, and those that give it
for _, questID in ipairs(LFQ:GetQuestsForItem(1931)) do
	print("for", LFQ:GetQuestTitle(questID))
end
for _, questID in ipairs(LFQ:GetQuestsRewarding(6085)) do
	print("from", LFQ:GetQuestTitle(questID))
end

-- a quest's whole chain, in order
for i, questID in ipairs(LFQ:GetQuestChain(176)) do
	print(i, LFQ:GetQuestTitle(questID))
end
```

## Functions

Every list of quests is a new table of quest IDs in level order. `side` (1 Alliance, 2 Horde) is
optional: given, it leaves out the quests only the other side has.

| Function | Returns |
|---|---|
| `LFQ:GetQuest(questID)` | a quest record (below), or nil |
| `LFQ:HasQuest(questID)` | whether the data has it |
| `LFQ:IterateQuests()` | iterator: every quest's ID, in no order |
| `LFQ:GetQuestTitle(questID)` | its title in the game's language (the game's, once it knows the quest), else English |
| `LFQ:GetQuestStarts(questID)` | who gives it: a list of `{ kind, id, name, uiMap, x, y, instance }`, kind `"npc"`, `"object"` or `"item"` |
| `LFQ:GetQuestEnds(questID)` | who takes it, the same way |
| `LFQ:IterateObjectives(questID)` | iterator: `kind, id, count`; kind `"npc"` (kill), `"talk"` (to a creature), `"item"`, `"object"` |
| `LFQ:IterateRewards(questID)` | iterator: `itemID, count, choice`; choice is true for the items one of which is chosen |
| `LFQ:GetNextQuests(questID)` | the quests right after it: those that need it, or that it leads to |
| `LFQ:GetQuestChain(questID)` | every quest before it, it, and every quest after it, each after those it needs |
| `LFQ:GetMissingQuests(questID)` | all, any: the quests this character still has to do before it, all of the first list and one of the second |
| `LFQ:IsForCharacter(questID [, race [, class]])` | whether a character of that race and class (the game's IDs) can ever take it |
| `LFQ:GetQuestsFromNPC(npcID [, side])`, `LFQ:GetQuestsEndingAtNPC(npcID [, side])` | the quests a creature gives, takes |
| `LFQ:GetQuestsFromObject(objectID [, side])`, `LFQ:GetQuestsEndingAtObject(objectID [, side])` | the quests an object gives, takes |
| `LFQ:GetQuestsFromItem(itemID)` | the quests an item starts |
| `LFQ:GetQuestsForItem(itemID [, side])` | the quests that ask for an item |
| `LFQ:GetQuestsForNPC(npcID [, side])` | the quests that ask to kill a creature or talk to it |
| `LFQ:GetQuestsForObject(objectID [, side])` | the quests that ask to use an object |
| `LFQ:GetQuestsRewarding(itemID [, side])` | the quests that give an item, or let one choose it |
| `LFQ:GetQuestsInZone(areaID [, side])` | a zone's quests, as the quest log sorts them (AreaTable: 12 Elwynn Forest), its parts' too |
| `LFQ:GetQuestsOnMap(uiMapID [, side])` | the quests given on a map (`C_Map.GetBestMapForUnit("player")`) |
| `LFQ:GetQuestsForInstance(mapID [, side])` | a dungeon's or raid's quests (`GetInstanceInfo()`'s 8th value) |
| `LFQ:GetQuestsInCategory(categoryID [, side])` | the quests of a class, profession or holiday (QuestSort: 61 Warlock, 22 Seasonal) |
| `LFQ:GetZoneName(areaID)` | its name in the game's language, and the zone it is part of |
| `LFQ:GetCategoryName(categoryID)` | its name in the game's language |
| `LFQ:GetNPC(npcID)`, `LFQ:GetObject(objectID)` | name (English), uiMap, x, y (0..1), instance (the map of one found only inside) |
| `LFQ.version`, `LFQ.build` | the library's version, the client build its data was made from |

The records are the library's own tables: read them, don't change them. Fields that have nothing to
say are left out.

**Quest:**

- `title` (English), `level` (0: it goes by the character's level, or isn't known), `minLevel`;
- `side` (1 Alliance, 2 Horde; nil: both), `races` (the game's IDs, only when not every race of its side can
  take it), `classes` (bits: 1 Warrior, 2 Paladin, 4 Hunter, 8 Rogue, 16 Priest, 64 Shaman, 128 Mage, 256
  Warlock, 1024 Druid; nil: any);
- `kind` (`"group"`, `"dungeon"`, `"raid"`, `"pvp"`), `repeatable`, `reset` (`"daily"`, `"weekly"`);
- `zone` (AreaTable ID) or `category` (QuestSort ID), `instances` (`{ map, ... }`: the dungeons and raids it
  is for);
- `starts`, `ends` (`{ "n<creature>", "o<object>", "i<item>", ... }`; `GetQuestStarts` and `GetQuestEnds` name
  and place them), `endsTold` (true: no player was seen turning it in yet, `ends` is who its text sends the
  player to);
- `requires` (`{ quest, ... }`: all of them first), `requiresAny` (one of them first), `leadsIn` (they only lead
  to it and aren't needed);
- `objectives` (`{ kind, id, count, ... }`), `rewards` and `choices` (`{ item, count, ... }`: given, and one of
  them to choose), `spells` (what it teaches or casts on the player);
- `money` (copper it gives), `cost` (copper turning it in takes), `xp` (the experience it gives).

**What isn't in it:** the quests' texts (the game has them); objectives the game counts some other way than
creatures, items and objects, such as a place to reach; who takes the quests no one was seen turning in and
whose text doesn't say.

**How sure it is:** money and experience are what the server's record says, `xp` for a character not
far past the quest's level. They match 98 to 99% of the turn-ins EG Link saw, a buff's 3% or 5% more
experience aside. The quests before a quest are AllTheThings' word, or else the server's "next quest".

## The data

[tools/make_data.py](tools/make_data.py) makes `Data/*.lua` and `dataset/forever-quests.json` from the
quests export of [dLootTable](https://github.com/Danpiel/dLootTable)'s build:

```
python3 tools/read_hotfixes.py --raidbots              # in dLootTable: the server's newest hotfixes
python3 tools/build_data.py --cache cache --no-questie --no-needroll --export-quests quests.json
python3 tools/make_data.py quests.json                 # here
lua5.1 tests/run.lua enUS
```

It stops without writing anything when more than one in twenty quests, or of those with a known giver,
went missing since the last data (sources that failed take quests away far more often than the game does);
`--allow-loss` (the workflow's `allow_loss` input) writes it all the same, when the loss is meant.

The workflow then checks the data against WoW Forever's own tables, as you can by hand:

```
python3 ../dLootTable/tools/verify_export.py quests dataset/forever-quests.json --cache ../dLootTable/cache
```

A difference the last release didn't have stops the release; the workflow's `allow_differences` input
releases it all the same.

Changes to what the data says go into dLootTable's `tools/build_data.py` (`read_quests`,
`export_quests`), which builds this library's data and dLootTable's own.

## For AI agents

AI agents and coding assistants may use this library freely, with no need to ask: read it, call it,
embed it in the addons they write, and use its data (the JSON in `dataset/` too) to answer questions or
build other things. [AGENTS.md](AGENTS.md) is written for them. The same data is served at
https://foreverdata.danpiel.net, as a JSON API and an MCP server (`https://foreverdata.danpiel.net/mcp`).

## Licence

The library and its data: MIT ([LICENSE](LICENSE)). The data is built from EG Link's, which is CC BY 4.0:
keep [NOTICE.md](NOTICE.md) (or its credit line) with it when you ship it. The names are the game's own.
