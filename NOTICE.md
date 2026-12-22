# Notice

LibForeverQuests' data is made from the sources below by dLootTable's build
(https://github.com/Danpiel/dLootTable, `tools/build_data.py --no-questie --no-needroll --export-quests`)
and this repository's `tools/make_data.py`. Each value in it comes from at least one of them.

## Sources

- **EG Link** output for WoW Forever (https://github.com/JIVESCORP/eg-link-output-wowf): the quests as
  the server described them to players' games (titles, levels, races, kinds, objectives, rewards, money
  and experience, the quest each leads to), who players saw offer and take each, the creatures' and
  objects' names and where players saw them; what players got for the quests they turned in (to check the
  data). Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0
  (https://creativecommons.org/licenses/by/4.0/). Changed: combined per quest with the sources here,
  filtered, rounded. The quests' own texts are not in the data.
- **World of Warcraft: Forever's client tables** (AreaTable, QuestSort, QuestXP, ChrRaces, ItemSparse, Map,
  UiMap and others), read through wago.tools (https://wago.tools), and **the game server's hotfixes** to
  its items, read from the hotfix caches raidbots verifies and keeps
  (https://www.raidbots.com/api/dbcache/verified): the zones and categories with their names in every
  language, the experience a quest's level and difficulty give, the items and those that start quests. The
  names and the game's data are Blizzard Entertainment's.
- **Chain Reaction's players** (the guild Chain Reaction, https://cr.danpiel.net): what they saw in WoW
  Forever themselves, recorded by the addon Chain Reaction Companion
  (https://github.com/Danpiel/ChainReactionCompanion) and gathered by CR Sidekick
  (https://github.com/Danpiel/cr-sidekick) into the guild site's staging database, whose merged export
  (https://cr.danpiel.net/api/gamedata/export.tar.gz) the build reads beside EG Link's: who offers and
  takes each quest, and where creatures and objects are. Only WoW Forever's (its client builds). Their own
  observations, given under the MIT licence. Changed: combined with the sources here, filtered, rounded.
- **OpenMap**'s dungeon floors (https://github.com/openmap-world/openmap), which the build reads to lay out the
  dungeons its quests belong to. MIT licence, copyright (c) 2026 OpenMap contributors (the same terms as
  below).
- **AllTheThings**' WoW Forever database (https://github.com/ATTWoWAddon/AllTheThings,
  `.contrib/.db/forever`): who gives a quest and where, the quests before it, its side and classes,
  whether it repeats, which dungeon it belongs to; the titles and rewards of the few quests EG Link has no
  record of. MIT licence:

      Copyright (c) 2026 AllTheThings WoW Addon

      Permission is hereby granted, free of charge, to any person obtaining a copy
      of this software and associated documentation files (the "Software"), to deal
      in the Software without restriction, including without limitation the rights
      to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
      copies of the Software, and to permit persons to whom the Software is
      furnished to do so, subject to the following conditions:

      The above copyright notice and this permission notice shall be included in all
      copies or substantial portions of the Software.

      THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
      IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
      FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
      AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
      LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
      OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
      SOFTWARE.

## Not used

- Private-server emulators' databases and what is made from them: CMaNGOS, VMaNGOS, TrinityCore
  (ForeverTDB), and so pfQuest's database and forever-db, which carry their values.
- Wowhead, its copies and other fan sites; QuestieDB (no licence); NeedRoll's map pins.
