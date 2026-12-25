--[[
LibForeverQuests-1.0: WoW Forever's quests, who gives and takes each and where, the quests before and
after it, what it asks for and what it gives.
https://github.com/Danpiel/LibForeverQuests - MIT licence; where the data comes from: NOTICE.md.

	local LFQ = LibStub("LibForeverQuests-1.0")
	local quest = LFQ:GetQuest(176)                                    -- WANTED: "Hogger"
	print(LFQ:GetQuestTitle(176), quest.level, quest.kind)
	for _, start in ipairs(LFQ:GetQuestStarts(176)) do
		print(start.kind, start.name, start.uiMap, start.x, start.y)
	end
	for itemID, count, choice in LFQ:IterateRewards(176) do
		print(itemID, count, choice and "to choose" or "given")
	end

The data files (Data/*.lua) are rebuilt three times a day by the repository's CI from EG Link (the
server's quest records players' games got, who players saw give and take each), AllTheThings and the
game's own tables; a release is made when they change. README.md documents every function and the
records they return. The records are the library's own tables: read them, don't change them.

What reputation a quest gives is in LibForeverFactions, how a quest's items drop in LibForeverLoot.
]]

local MAJOR, MINOR = "LibForeverQuests-1.0", 2026122502
assert(LibStub, MAJOR .. " needs LibStub")
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then
	return
end

lib.version = "2026.12.25.2"

-- The data files lib.xml loads after this one fill these tables, but only while this copy is
-- loading, which Loaded.lua ends: an older copy, or the same one, embedded in another addon and
-- loaded after this one leaves the data as this copy put it.
lib.loading = true
lib.packed = {}    -- quest -> its record as a string (tools/make_data.py's pack), read when it's asked for
lib.npcs = {}
lib.objects = {}
lib.zones = {}
lib.categories = {}
lib.names = {}
lib.build = nil
lib.index = nil
lib.records = {}   -- the records read so far

local ipairs, pairs, type, tonumber, sort, floor = ipairs, pairs, type, tonumber, table.sort, math.floor
local gmatch, match, sub = string.gmatch, string.match, string.sub
local EMPTY = {}

-- WoW Forever's races (ChrRaces) by side: 1 Alliance, 2 Horde
local SIDE_OF_RACE = { [1] = 1, [3] = 1, [4] = 1, [7] = 1, [95] = 1, [2] = 2, [5] = 2, [6] = 2, [8] = 2, [96] = 2 }

-- Records ---------------------------------------------------------------------------------------------

local KINDS = { g = "group", d = "dungeon", r = "raid", p = "pvp" }
local RESETS = { d = "daily", w = "weekly" }
local TARGETS = { n = "npc", i = "item", o = "object", t = "talk" }

local function Numbers(text)
	local out = {}
	for n in gmatch(text, "%d+") do
		out[#out + 1] = tonumber(n)
	end
	return out
end

local function Words(text)
	local out = {}
	for w in gmatch(text, "[^,]+") do
		out[#out + 1] = w
	end
	return out
end

-- ("6085,6084x2" -> { 6085, 1, 6084, 2 })
local function Counted(text)
	local out = {}
	for id, count in gmatch(text, "(%d+)x?(%d*)") do
		out[#out + 1] = tonumber(id)
		out[#out + 1] = tonumber(count) or 1
	end
	return out
end

-- ("n6x10,i1931" -> { "npc", 6, 10, "item", 1931, 1 })
local function Objectives(text)
	local out = {}
	for kind, id, count in gmatch(text, "(%a)(%d+)x?(%d*)") do
		out[#out + 1] = TARGETS[kind]
		out[#out + 1] = tonumber(id)
		out[#out + 1] = tonumber(count) or 1
	end
	return out
end

-- a field's letter -> its name in the record, and what reads it
local FIELDS = {
	l = { "level", tonumber }, m = { "minLevel", tonumber }, f = { "side", tonumber }, c = { "classes", tonumber },
	r = { "races", Numbers }, z = { "zone", tonumber }, y = { "category", tonumber }, i = { "instances", Numbers },
	s = { "starts", Words }, e = { "ends", Words }, p = { "requires", Numbers }, a = { "requiresAny", Numbers },
	b = { "leadsIn", Numbers }, o = { "objectives", Objectives }, g = { "rewards", Counted }, h = { "choices", Counted },
	q = { "spells", Numbers }, ["$"] = { "money", tonumber }, C = { "cost", tonumber }, x = { "xp", tonumber },
	k = { "kind", function(v) return KINDS[v] end },
	E = { "endsTold", function() return true end },
}

local function Unpack(text)
	local title, rest = match(text, "^([^|]*)(.*)$")
	local quest = { title = title }
	for key, value in gmatch(rest, "|(.)([^|]*)") do
		if key == "R" then
			quest.repeatable, quest.reset = true, RESETS[value]
		else
			local field = FIELDS[key]
			if field then
				quest[field[1]] = field[2](value)
			end
		end
	end
	quest.level = quest.level or 0
	return quest
end

--- A quest: { title (English), level (0: it goes by the character's, or isn't known), minLevel, side (1
--- Alliance, 2 Horde, nil both), races, classes (bits), kind ("group", "dungeon", "raid", "pvp"),
--- repeatable, reset ("daily", "weekly"), zone or category, instances, starts, ends, endsTold, requires,
--- requiresAny, leadsIn, objectives, rewards, choices, spells, money, cost, xp }: README.md describes each.
--- @param questID number
--- @return table|nil quest
function lib:GetQuest(questID)
	local quest = lib.records[questID]
	if not quest then
		local text = lib.packed[questID]
		if not text then
			return nil
		end
		quest = Unpack(text)
		lib.records[questID] = quest
	end
	return quest
end

--- Whether the data has a quest.
--- @param questID number
--- @return boolean
function lib:HasQuest(questID)
	return lib.packed[questID] ~= nil
end

--- Every quest's ID: for questID in LFQ:IterateQuests(), in no order.
function lib:IterateQuests()
	local packed, id = lib.packed, nil
	return function()
		id = next(packed, id)
		return id
	end
end

-- Lookups ---------------------------------------------------------------------------------------------

local function Add(map, key, value)
	local list = map[key]
	if not list then
		list = {}
		map[key] = list
	end
	-- (a quest's rows come together: the same key twice in a row is the same quest)
	if list[#list] ~= value then
		list[#list + 1] = value
	end
end

local function Place(key)
	local kind, id = sub(key, 1, 1), tonumber(sub(key, 2))
	return kind == "n" and lib.npcs[id] or kind == "o" and lib.objects[id] or nil
end

-- (built on first use, again after a newer copy loaded: the quests by who gives and takes them, by what
-- they ask for and give, by zone (a zone's parts are its own too), map, instance and category, and those
-- after each; every list in level order. The records are read for it and let go.)
local function Index()
	local index = lib.index
	if index then
		return index
	end
	index = { starts = {}, ends = {}, goals = {}, rewards = {}, zones = {}, maps = {}, instances = {}, categories = {}, after = {} }
	local order, level = {}, {}
	local quests = {}
	for questID, text in pairs(lib.packed) do
		local quest = lib.records[questID] or Unpack(text)
		order[#order + 1], level[questID], quests[questID] = questID, quest.level, quest
	end
	sort(order, function(a, b)
		if level[a] ~= level[b] then
			return level[a] < level[b]
		end
		return a < b
	end)
	for _, questID in ipairs(order) do
		local quest = quests[questID]
		for _, key in ipairs(quest.starts or EMPTY) do
			Add(index.starts, key, questID)
			local place = Place(key)
			if place and place[2] then
				Add(index.maps, place[2], questID)
			end
		end
		for _, key in ipairs(quest.ends or EMPTY) do
			Add(index.ends, key, questID)
		end
		local goals = quest.objectives or EMPTY
		for i = 1, #goals, 3 do
			local kind = goals[i] == "talk" and "npc" or goals[i]
			Add(index.goals, kind .. goals[i + 1], questID)
		end
		for _, list in ipairs({ quest.rewards or EMPTY, quest.choices or EMPTY }) do
			for i = 1, #list, 2 do
				Add(index.rewards, list[i], questID)
			end
		end
		local zone, steps = quest.zone, 0
		while zone and steps < 10 do
			Add(index.zones, zone, questID)
			zone, steps = lib.zones[zone] and lib.zones[zone][2], steps + 1
		end
		for _, map in ipairs(quest.instances or EMPTY) do
			Add(index.instances, map, questID)
		end
		if quest.category then
			Add(index.categories, quest.category, questID)
		end
		for _, before in ipairs({ quest.requires or EMPTY, quest.requiresAny or EMPTY, quest.leadsIn or EMPTY }) do
			for _, id in ipairs(before) do
				Add(index.after, id, questID)
			end
		end
	end
	lib.index = index
	return index
end

-- (a list of the index's as a new table, of one side's characters when side is given)
local function Of(list, side)
	local out = {}
	for _, questID in ipairs(list or EMPTY) do
		local its = side and lib:GetQuest(questID).side
		if not its or its == side then
			out[#out + 1] = questID
		end
	end
	return out
end

--- The quests a creature gives, in level order (as every list here); of one side's characters when side is
--- given (1 Alliance, 2 Horde: theirs and both sides').
--- @param npcID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsFromNPC(npcID, side)
	return Of(Index().starts["n" .. npcID], side)
end

--- The quests a creature takes.
--- @param npcID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsEndingAtNPC(npcID, side)
	return Of(Index().ends["n" .. npcID], side)
end

--- The quests an object gives (a wanted poster, a book).
--- @param objectID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsFromObject(objectID, side)
	return Of(Index().starts["o" .. objectID], side)
end

--- The quests an object takes.
--- @param objectID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsEndingAtObject(objectID, side)
	return Of(Index().ends["o" .. objectID], side)
end

--- The quests an item starts.
--- @param itemID number
--- @return number[] questIDs (a new table)
function lib:GetQuestsFromItem(itemID)
	return Of(Index().starts["i" .. itemID])
end

--- The quests that ask for an item.
--- @param itemID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsForItem(itemID, side)
	return Of(Index().goals["item" .. itemID], side)
end

--- The quests that ask to kill a creature or to talk to it.
--- @param npcID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsForNPC(npcID, side)
	return Of(Index().goals["npc" .. npcID], side)
end

--- The quests that ask to use an object.
--- @param objectID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsForObject(objectID, side)
	return Of(Index().goals["object" .. objectID], side)
end

--- The quests that give an item, or let one choose it.
--- @param itemID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsRewarding(itemID, side)
	return Of(Index().rewards[itemID], side)
end

--- The quests of a zone as the quest log sorts them (AreaTable ID: 12 Elwynn Forest), those of its parts too
--- (9 Northshire Valley).
--- @param areaID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsInZone(areaID, side)
	return Of(Index().zones[areaID], side)
end

--- The quests given on a map (uiMap ID, C_Map.GetBestMapForUnit("player")).
--- @param uiMapID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsOnMap(uiMapID, side)
	return Of(Index().maps[uiMapID], side)
end

--- The quests for a dungeon or raid (GetInstanceInfo()'s 8th value).
--- @param mapID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsForInstance(mapID, side)
	return Of(Index().instances[mapID], side)
end

--- The quests of a category that isn't a zone (QuestSort ID: 61 Warlock, 22 Seasonal, 364 Darkmoon Faire).
--- @param categoryID number
--- @param side number|nil
--- @return number[] questIDs (a new table)
function lib:GetQuestsInCategory(categoryID, side)
	return Of(Index().categories[categoryID], side)
end

-- Chains ----------------------------------------------------------------------------------------------

--- The quests right after one: those that need it (it alone or with others) or that it leads to.
--- @param questID number
--- @return number[] questIDs (a new table)
function lib:GetNextQuests(questID)
	return Of(Index().after[questID])
end

local BEFORE = { "requires", "requiresAny", "leadsIn" }

--- A quest's chain: every quest before it, it, and every quest after it, each after those it needs.
--- @param questID number
--- @return number[] questIDs (a new table; empty for a quest the data hasn't)
function lib:GetQuestChain(questID)
	if not lib.packed[questID] then
		return {}
	end
	local after = Index().after
	local set = { [questID] = true }
	local function Walk(start, nexts)
		local queue, i = { start }, 1
		while queue[i] do
			for _, id in ipairs(nexts(queue[i])) do
				if not set[id] and lib.packed[id] then
					set[id] = true
					queue[#queue + 1] = id
				end
			end
			i = i + 1
		end
	end
	Walk(questID, function(id)
		local quest, out = lib:GetQuest(id), {}
		for _, field in ipairs(BEFORE) do
			for _, before in ipairs(quest[field] or EMPTY) do
				out[#out + 1] = before
			end
		end
		return out
	end)
	Walk(questID, function(id)
		return after[id] or EMPTY
	end)
	-- (in level order, each quest once those it needs are out)
	local ids, out, done = {}, {}, {}
	for id in pairs(set) do
		ids[#ids + 1] = id
	end
	sort(ids, function(a, b)
		local la, lb = lib:GetQuest(a).level, lib:GetQuest(b).level
		if la ~= lb then
			return la < lb
		end
		return a < b
	end)
	local function Put(id)
		if done[id] or not set[id] then
			return
		end
		done[id] = true
		local quest = lib:GetQuest(id)
		for _, field in ipairs(BEFORE) do
			for _, before in ipairs(quest[field] or EMPTY) do
				Put(before)
			end
		end
		out[#out + 1] = id
	end
	for _, id in ipairs(ids) do
		Put(id)
	end
	return out
end

-- (whether this character has done a quest, by the game's word)
local function Done(questID)
	local C = C_QuestLog
	if C and C.IsQuestFlaggedCompleted then
		local ok, done = pcall(C.IsQuestFlaggedCompleted, questID)
		return ok and done == true
	end
	return false
end

--- The quests this character still has to do before one: all of the first list, and one of the second (empty
--- when one of them is done, or none is needed).
--- @param questID number
--- @return number[] all, number[] any (new tables)
function lib:GetMissingQuests(questID)
	local quest = lib:GetQuest(questID)
	local all, any = {}, {}
	for _, id in ipairs(quest and quest.requires or EMPTY) do
		if not Done(id) then
			all[#all + 1] = id
		end
	end
	for _, id in ipairs(quest and quest.requiresAny or EMPTY) do
		if Done(id) then
			return all, {}
		end
		any[#any + 1] = id
	end
	return all, any
end

--- Whether a character of a race and class can ever take a quest: its side, races and classes (race and
--- class: the game's IDs, select(3, UnitRace("player")) and select(3, UnitClass("player"))).
--- @param questID number
--- @param race number|nil
--- @param class number|nil
--- @return boolean
function lib:IsForCharacter(questID, race, class)
	local quest = lib:GetQuest(questID)
	if not quest then
		return false
	end
	if race and quest.side and SIDE_OF_RACE[race] ~= quest.side then
		return false
	end
	if race and quest.races then
		local found = false
		for _, id in ipairs(quest.races) do
			found = found or id == race
		end
		if not found then
			return false
		end
	end
	return not (class and quest.classes) or floor(quest.classes / 2 ^ (class - 1)) % 2 == 1
end

-- What a quest asks for and gives ---------------------------------------------------------------------

--- What a quest asks for: for kind, id, count in LFQ:IterateObjectives(questID); kind "npc" (kill), "talk" (to a
--- creature), "item" or "object".
--- @param questID number
function lib:IterateObjectives(questID)
	local quest = lib:GetQuest(questID)
	local goals, i = quest and quest.objectives or EMPTY, -2
	return function()
		i = i + 3
		if goals[i] then
			return goals[i], goals[i + 1], goals[i + 2]
		end
	end
end

--- The items a quest gives: for itemID, count, choice in LFQ:IterateRewards(questID); choice is true for the
--- ones one of which is chosen.
--- @param questID number
function lib:IterateRewards(questID)
	local quest = lib:GetQuest(questID)
	local list, choice, i = quest and quest.rewards or EMPTY, false, -1
	return function()
		i = i + 2
		if not list[i] and not choice then
			list, choice, i = quest and quest.choices or EMPTY, true, 1
		end
		if list[i] then
			return list[i], list[i + 1], choice
		end
	end
end

local START_KINDS = { n = "npc", o = "object", i = "item" }

local function Who(keys)
	local out = {}
	for _, key in ipairs(keys or EMPTY) do
		local who = { kind = START_KINDS[sub(key, 1, 1)], id = tonumber(sub(key, 2)) }
		local place = Place(key)
		if place then
			who.name, who.uiMap, who.x, who.y, who.instance = place[1], place[2], place[3], place[4], place.instance
		end
		out[#out + 1] = who
	end
	return out
end

--- Who gives a quest: { kind ("npc", "object", "item"), id, name (English), uiMap, x, y (0..1), instance (the
--- map of a creature found only inside) }, the name and place nil where not known.
--- @param questID number
--- @return table[] (new tables; empty where no one is known)
function lib:GetQuestStarts(questID)
	local quest = lib:GetQuest(questID)
	return Who(quest and quest.starts)
end

--- Who takes a quest, as GetQuestStarts gives them.
--- @param questID number
--- @return table[] (new tables; empty where no one is known)
function lib:GetQuestEnds(questID)
	local quest = lib:GetQuest(questID)
	return Who(quest and quest.ends)
end

-- Names and places ------------------------------------------------------------------------------------

--- A quest's title in the game's language (the game's own, where it knows the quest yet), else English.
--- @param questID number
--- @return string|nil
function lib:GetQuestTitle(questID)
	local C = C_QuestLog
	if C and C.GetTitleForQuestID then
		local ok, title = pcall(C.GetTitleForQuestID, questID)
		if ok and type(title) == "string" and title ~= "" then
			return title
		end
	end
	local text = lib.packed[questID]
	return text and match(text, "^[^|]*")
end

--- A zone's name in the game's language (English where the game gives none), and the zone it is part of.
--- @param areaID number
--- @return string|nil name, number|nil parentAreaID
function lib:GetZoneName(areaID)
	local zone = lib.zones[areaID]
	local C = C_Map
	if C and C.GetAreaInfo then
		local ok, name = pcall(C.GetAreaInfo, areaID)
		if ok and type(name) == "string" and name ~= "" then
			return name, zone and zone[2]
		end
	end
	if zone then
		return zone[1], zone[2]
	end
	return nil
end

--- A category's name (QuestSort: a class, a profession, a holiday) in the game's language.
--- @param categoryID number
--- @return string|nil
function lib:GetCategoryName(categoryID)
	return lib.names[categoryID] or lib.categories[categoryID]
end

local function Where(rec)
	if rec then
		return rec[1], rec[2], rec[3], rec[4], rec.instance
	end
	return nil
end

--- A creature the data names: its English name, where it is in the open world (uiMap, x, y 0..1), and the
--- instance's map for one found only inside; what isn't known is nil.
--- @param npcID number
--- @return string|nil name, number|nil uiMap, number|nil x, number|nil y, number|nil instance
function lib:GetNPC(npcID)
	return Where(lib.npcs[npcID])
end

--- An object the data names: its English name and where it is.
--- @param objectID number
--- @return string|nil name, number|nil uiMap, number|nil x, number|nil y
function lib:GetObject(objectID)
	return Where(lib.objects[objectID])
end
