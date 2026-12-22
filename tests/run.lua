-- LibForeverQuests' tests: the library and its data over a stand-in of the game's API, in a client
-- language; every record against dataset/forever-quests.json; and embedded in several addons at once (an
-- older, the same and a newer copy).
--
--   lua5.1 tests/run.lua [locale]      (enUS by default; ruRU checks the names in Russian)
local locale = arg[1] or "enUS"
local root = (arg[0]:match("^(.*)[/\\]tests[/\\][^/\\]*$") or ".") .. "/"

local failures = 0
local function Check(ok, what)
	if not ok then
		failures = failures + 1
		if failures <= 50 then
			print("FAIL " .. what)
		end
	end
end

local function Read(path)
	local f = assert(io.open(root .. path, "rb"))
	local text = f:read("*a")
	f:close()
	return text
end

-- the game's API the library uses: a quest and a zone the client knows, in its language, and the quests
-- the character has done
local QUESTS = { [7] = { enUS = "Kobold Camp Cleanup", ruRU = "Очистка лагеря кобольдов" } }
local AREAS = { [12] = { enUS = "Elwynn Forest", ruRU = "Элвиннский лес" } }
local done = {}
strmatch = string.match
function GetLocale()
	return locale
end
C_QuestLog = {
	GetTitleForQuestID = function(id)
		local q = QUESTS[id]
		return q and (q[locale] or q.enUS)
	end,
	IsQuestFlaggedCompleted = function(id)
		return done[id] == true
	end,
}
C_Map = {
	GetAreaInfo = function(id)
		local a = AREAS[id]
		return a and (a[locale] or a.enUS)
	end,
}

local function Run(path, source)
	local chunk = assert(loadstring(source or Read(path), "@" .. path))
	chunk("SomeAddon", {})
end

-- the toc: LibStub, then lib.xml's scripts in their order
local toc = Read("LibForeverQuests.toc")
Check(("\n" .. toc):find("\n## Interface: 16001\n", 1, true), "the toc is WoW Forever's (Interface 16001)")
local files = {}
for line in toc:gmatch("[^\n]+") do
	if not line:find("^#") and line:find("%S") then
		files[#files + 1] = (line:gsub("\\", "/"))
	end
end
Check(files[1] == "LibStub/LibStub.lua" and files[2] == "lib.xml" and #files == 2, "the toc loads LibStub, then lib.xml")
local scripts = {}
for f in Read("lib.xml"):gmatch('<Script file="([^"]+)"/>') do
	scripts[#scripts + 1] = (f:gsub("\\", "/"))
end
Check(scripts[1] == "LibForeverQuests.lua" and scripts[#scripts] == "Loaded.lua", "lib.xml: the library first, Loaded.lua last")

Run("LibStub/LibStub.lua")
for _, f in ipairs(scripts) do
	Run(f)
end
local LFQ = LibStub("LibForeverQuests-1.0")

-- the version: the toc's, and LibStub's minor made of it (YYYY.MM.DD[.N] -> YYYYMMDDNN)
local MINOR = tonumber(Read("LibForeverQuests.lua"):match('"LibForeverQuests%-1%.0", (%d+)'))
local version = toc:match("\n## Version: ([^\n]+)\n")
Check(LFQ.version == version, "the library's version is the toc's: " .. tostring(LFQ.version))
local y, m, d, n = version:match("^(%d%d%d%d)%.(%d%d)%.(%d%d)%.?(%d*)$")
Check(y and MINOR == tonumber(y .. m .. d) * 100 + (tonumber(n) or 1), "LibStub's minor is the version's: " .. tostring(MINOR))
Check(select(2, LibStub("LibForeverQuests-1.0")) == MINOR, "LibStub has that minor")
Check(LFQ.loading == nil, "the data is loaded and the loading is over")

-- dataset/forever-quests.json, read with a JSON reader good enough for it
local function Json(text)
	local pos = 1
	local ESCAPES = { n = "\n", t = "\t", r = "\r", b = "\b", f = "\f" }
	local Value
	local function Skip()
		pos = text:find("%S", pos) or #text + 1
	end
	local function String()
		local out = {}
		pos = pos + 1
		while true do
			local stop = text:find('["\\]', pos)
			out[#out + 1] = text:sub(pos, stop - 1)
			if text:sub(stop, stop) == '"' then
				pos = stop + 1
				return table.concat(out)
			end
			local c = text:sub(stop + 1, stop + 1)
			assert(c ~= "u", "an escaped character this reader doesn't know")
			out[#out + 1] = ESCAPES[c] or c
			pos = stop + 2
		end
	end
	function Value()
		Skip()
		local c = text:sub(pos, pos)
		if c == '"' then
			return String()
		elseif c == "{" or c == "[" then
			local out, stop = {}, c == "{" and "}" or "]"
			pos = pos + 1
			Skip()
			while text:sub(pos, pos) ~= stop do
				if c == "{" then
					Skip()
					local key = String()
					Skip()
					pos = pos + 1
					out[key] = Value()
				else
					out[#out + 1] = Value()
				end
				Skip()
				if text:sub(pos, pos) == "," then
					pos = pos + 1
				end
				Skip()
			end
			pos = pos + 1
			return out
		end
		local word = text:match("^[%w%.%+%-]+", pos)
		pos = pos + #word
		if word == "true" or word == "false" then
			return word == "true"
		end
		return assert(tonumber(word), word)
	end
	return Value()
end
local dataset = Json(Read("dataset/forever-quests.json"))
Check(LFQ.build == dataset.build and LFQ.build:find("^1%.60%."), "the client build it was made from: " .. tostring(LFQ.build))

-- (a dataset's list of lists, flat as the records have it)
local function Same(a, b)
	if type(a) == "table" and type(a[1]) == "table" then
		local flat = {}
		for _, row in ipairs(a) do
			for _, v in ipairs(row) do
				flat[#flat + 1] = v
			end
		end
		a = flat
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for i = 1, math.max(#a, #b) do
		if a[i] ~= b[i] then
			return false
		end
	end
	return true
end
local NAMES = { min_level = "minLevel", ends_told = "endsTold", requires_any = "requiresAny", leads_in = "leadsIn" }
local quests, given, taken, chained, objectives, rewarded = 0, 0, 0, 0, 0, 0
for key, want in pairs(dataset.quests) do
	quests = quests + 1
	local got = LFQ:GetQuest(tonumber(key))
	local where = ("%s (%s)"):format(want.title, key)
	Check(got, "a quest of the dataset's: " .. where)
	local fields = 0
	for field, value in pairs(want) do
		fields = fields + 1
		Check(got and Same(value, got[NAMES[field] or field]), ("%s: its %s as the dataset has it"):format(where, field))
	end
	for _ in pairs(got or {}) do
		fields = fields - 1
	end
	Check(fields == 0, "no field more or less than the dataset's: " .. where)
	given = given + (want.starts and 1 or 0)
	taken = taken + (want.ends and 1 or 0)
	chained = chained + ((want.requires or want.requires_any) and 1 or 0)
	objectives = objectives + (want.objectives and 1 or 0)
	rewarded = rewarded + ((want.rewards or want.choices) and 1 or 0)
end
local iterated = 0
for id in LFQ:IterateQuests() do
	iterated = iterated + 1
	Check(LFQ:HasQuest(id), "IterateQuests gives the data's quests")
end
Check(iterated == quests and quests >= 4800, ("quests %d, iterated %d"):format(quests, iterated))
Check(given >= quests * 0.95 and taken >= quests * 0.6, ("with a giver %d, with a taker %d"):format(given, taken))
Check(chained >= 2200 and objectives >= 3300 and rewarded >= 1500, ("after others %d, with objectives %d, with items %d"):format(chained, objectives, rewarded))
for _, field in ipairs({ "npcs", "objects" }) do
	local rows = 0
	for key, want in pairs(dataset[field]) do
		rows = rows + 1
		local name, uiMap, x, y, instance
		if field == "npcs" then
			name, uiMap, x, y, instance = LFQ:GetNPC(tonumber(key))
		else
			name, uiMap, x, y, instance = LFQ:GetObject(tonumber(key))
		end
		local p = want.place or {}
		Check(name == want.name and uiMap == p[1] and x == p[2] and y == p[3] and instance == want.instance, ("%s %s as the dataset has it"):format(field, key))
		Check(not x or x >= 0 and x <= 1 and y >= 0 and y <= 1, ("%s %s is on its map"):format(field, key))
	end
	Check(rows >= (field == "npcs" and 2300 or 250), field .. ": " .. rows)
end

-- a quest, whole
local hogger = LFQ:GetQuest(176)
Check(hogger.title == 'WANTED: "Hogger"' and hogger.level == 11 and hogger.side == 1 and hogger.kind == "group", "WANTED: Hogger: its title, level, side and kind")
Check(LFQ:GetQuest(176) == hogger, "the same record the next time")
Check(LFQ:GetQuest(1) == nil and not LFQ:HasQuest(1), "nothing for a quest that isn't there")
local starts, ends = LFQ:GetQuestStarts(176), LFQ:GetQuestEnds(176)
Check(starts[1].kind == "object" and starts[1].name and starts[1].uiMap == 1429, "the wanted poster, in Elwynn Forest")
Check(ends[1].kind == "npc" and ends[1].id == 240 and ends[1].name == "Marshal Dughan", "Marshal Dughan takes it")
Check(#LFQ:GetQuestStarts(1) == 0 and #LFQ:GetQuestEnds(1) == 0, "no one for a quest that isn't there")
local function Rows(iterate, id)
	local out = {}
	for a, b, c in iterate(LFQ, id) do
		out[#out + 1] = table.concat({ tostring(a), tostring(b), tostring(c) }, " ")
	end
	return table.concat(out, ", ")
end
Check(Rows(LFQ.IterateObjectives, 7) == "npc 6 10", "Kobold Camp Cleanup asks for 10 Kobold Vermin: " .. Rows(LFQ.IterateObjectives, 7))
Check(Rows(LFQ.IterateRewards, 176):find("^6085 1 true, 6084 1 true"), "Hogger's rewards, to choose from: " .. Rows(LFQ.IterateRewards, 176))
Check(Rows(LFQ.IterateRewards, 1) == "" and Rows(LFQ.IterateObjectives, 1) == "", "nothing for a quest that isn't there")
local both
for id in LFQ:IterateQuests() do
	local q = LFQ:GetQuest(id)
	if q.rewards and q.choices then
		both = both or id
	end
end
local givenItems, chosen = 0, 0
for _, _, choice in LFQ:IterateRewards(both) do
	givenItems, chosen = givenItems + (choice and 0 or 1), chosen + (choice and 1 or 0)
end
Check(givenItems * 2 == #LFQ:GetQuest(both).rewards and chosen * 2 == #LFQ:GetQuest(both).choices, "the items given, then the ones to choose from")

-- looking quests up
local function Has(list, id)
	for _, v in ipairs(list) do
		if v == id then
			return true
		end
	end
	return false
end
local function InOrder(list, what)
	local last = -1
	for _, id in ipairs(list) do
		local level = LFQ:GetQuest(id).level
		Check(level >= last, what .. ": in level order")
		last = level
	end
end
Check(Has(LFQ:GetQuestsFromNPC(197), 7) and Has(LFQ:GetQuestsEndingAtNPC(197), 7), "Marshal McBride gives and takes Kobold Camp Cleanup")
Check(#LFQ:GetQuestsFromNPC(197, 2) == 0, "none of his for the Horde")
Check(Has(LFQ:GetQuestsFromObject(starts[1].id), 176), "the poster's quest")
Check(Has(LFQ:GetQuestsForItem(1931), 176) and Has(LFQ:GetQuestsForNPC(6), 7), "the quests that ask for an item, for a creature")
Check(Has(LFQ:GetQuestsRewarding(6085), 176) and #LFQ:GetQuestsRewarding(1) == 0, "the quests that give an item")
local elwynn, northshire = LFQ:GetQuestsInZone(12), LFQ:GetQuestsInZone(9)
Check(Has(elwynn, 176) and Has(elwynn, 7) and Has(northshire, 7) and not Has(northshire, 176), "a zone's quests, its parts' too")
InOrder(elwynn, "Elwynn Forest's quests")
Check(Has(LFQ:GetQuestsOnMap(1429), 176), "the quests given on a map")
local deadmines = LFQ:GetQuestsForInstance(36)
Check(#deadmines >= 5, "the Deadmines' quests: " .. #deadmines)
Check(#LFQ:GetQuestsForInstance(36, 2) < #deadmines, "fewer of them for the Horde")
local warlock = LFQ:GetQuestsInCategory(61)
Check(#warlock >= 40, "the warlocks' quests: " .. #warlock)
local fromItem, forObject, endObject = 0, 0, 0
for id in LFQ:IterateQuests() do
	local q = LFQ:GetQuest(id)
	for _, s in ipairs(q.starts or {}) do
		if s:sub(1, 1) == "i" then
			fromItem = fromItem + 1
			Check(Has(LFQ:GetQuestsFromItem(tonumber(s:sub(2))), id), "the quest an item starts: " .. id)
		end
	end
	for _, s in ipairs(q.ends or {}) do
		if s:sub(1, 1) == "o" then
			endObject = endObject + 1
			Check(Has(LFQ:GetQuestsEndingAtObject(tonumber(s:sub(2))), id), "the quest an object takes: " .. id)
		end
	end
	for kind, target in LFQ:IterateObjectives(id) do
		if kind == "object" then
			forObject = forObject + 1
			Check(Has(LFQ:GetQuestsForObject(target), id), "the quest that asks for an object: " .. id)
		end
	end
end
Check(fromItem >= 200 and forObject >= 80 and endObject >= 50, ("items that start one %d, objects asked for %d, objects that take one %d"):format(fromItem, forObject, endObject))
local list = LFQ:GetQuestsFromNPC(197)
list[1] = 0
Check(LFQ:GetQuestsFromNPC(197)[1] ~= 0, "a list is the caller's own")

-- chains: every quest comes after those it needs, and once
local longest, of = 0, nil
for id in LFQ:IterateQuests() do
	local chain = LFQ:GetQuestChain(id)
	local at = {}
	for i, q in ipairs(chain) do
		Check(not at[q], "a chain has a quest once: " .. id)
		at[q] = i
	end
	Check(at[id], "a chain has its quest: " .. id)
	for q, i in pairs(at) do
		for _, field in ipairs({ "requires", "requiresAny", "leadsIn" }) do
			for _, before in ipairs(LFQ:GetQuest(q)[field] or {}) do
				Check(not at[before] or at[before] < i, ("quest %d's chain: %d before %d"):format(id, before, q))
			end
		end
	end
	if #chain > longest then
		longest, of = #chain, id
	end
end
Check(longest >= 10 and #LFQ:GetQuestChain(1) == 0, "the longest chain: " .. longest)
local need = LFQ:GetQuest(7).requires
Check(need[1] == 783 and Has(LFQ:GetNextQuests(783), 7), "Kobold Camp Cleanup comes after A Threat Within")
local all, any = LFQ:GetMissingQuests(7)
Check(#all == 1 and all[1] == 783 and #any == 0, "a quest still to do before it")
done[783] = true
Check(#LFQ:GetMissingQuests(7) == 0, "none once it's done")
local anyOf
for id in LFQ:IterateQuests() do
	local q = LFQ:GetQuest(id)
	if q.requiresAny and not q.requires then
		anyOf = anyOf or q
		if anyOf == q then
			local _, missing = LFQ:GetMissingQuests(id)
			Check(#missing == #q.requiresAny and #missing > 1, "one of several quests first")
			done[q.requiresAny[2]] = true
			_, missing = LFQ:GetMissingQuests(id)
			Check(#missing == 0, "one of them done is enough")
		end
	end
end
Check(anyOf, "a quest one of several others opens")

-- who can take it: a Human (1), an Orc (2), Skyborne of either side (95, 96); a warlock (9), a mage (8)
Check(LFQ:IsForCharacter(7, 1, 1) and LFQ:IsForCharacter(7, 95) and not LFQ:IsForCharacter(7, 2) and not LFQ:IsForCharacter(7, 96), "an Alliance quest")
Check(LFQ:IsForCharacter(4736, 1, 9) and not LFQ:IsForCharacter(4736, 1, 8) and LFQ:IsForCharacter(4736), "a warlock's quest")
Check(not LFQ:IsForCharacter(1, 1, 1), "no one can take a quest that isn't there")
local races = 0
for id in LFQ:IterateQuests() do
	local q = LFQ:GetQuest(id)
	if q.races then
		races = races + 1
		for _, race in ipairs({ 1, 2, 3, 4, 5, 6, 7, 8, 95, 96 }) do
			Check(LFQ:IsForCharacter(id, race) == Has(q.races, race), ("quest %d for race %d"):format(id, race))
		end
	end
end
Check(races >= 200, "quests of some races only: " .. races)

-- names in the player's language
local title = LFQ:GetQuestTitle(7)
local seasonal = LFQ:GetCategoryName(22)
local zone, parent = LFQ:GetZoneName(12)
if locale == "ruRU" then
	Check(title == "Очистка лагеря кобольдов" and zone == "Элвиннский лес", "a quest's title and a zone's name, the game's")
	Check(seasonal == "Сезонные", "a category's name in Russian: " .. tostring(seasonal))
elseif locale == "enUS" then
	Check(title == "Kobold Camp Cleanup" and zone == "Elwynn Forest" and seasonal == "Seasonal", "English names")
end
Check(parent == nil and select(2, LFQ:GetZoneName(9)) == 12 and LFQ:GetZoneName(9) == "Northshire Valley", "a zone's part, and a name the game doesn't give: English")
Check(LFQ:GetQuestTitle(176) == hogger.title and LFQ:GetQuestTitle(1) == nil, "a quest the game doesn't know yet: its English title")
Check(LFQ:GetZoneName(99999) == nil and LFQ:GetCategoryName(99999) == nil and LFQ:GetNPC(99999999) == nil, "nothing for what isn't there")

-- embedded in other addons too: a copy loaded later replaces the data only when it is newer
local source = Read("LibForeverQuests.lua")
local function Copy(minor, fake)
	Run("LibForeverQuests.lua", (source:gsub('("LibForeverQuests%-1%.0", )%d+', "%1" .. minor)))
	Run("Data/Fake.lua", [[
		local lib = LibStub and LibStub("LibForeverQuests-1.0", true)
		if not (lib and lib.loading) then return end
		lib.packed = { [7] = "]] .. fake .. [[|l1|sn5" }
	]])
	Run("Loaded.lua")
end
Copy(MINOR - 1, "Older")
Check(LFQ:GetQuest(176) == hogger, "an older copy loaded later: the data stays")
Copy(MINOR, "Same")
Check(LFQ:GetQuest(176) == hogger, "the same copy again: the data stays")
Copy(MINOR + 1, "Newer")
Check(LFQ:GetQuest(7).title == "Newer" and LFQ:GetQuest(176) == nil and #LFQ:GetQuestsFromNPC(5) == 1, "a newer copy: its data, looked up afresh")
Check(LibStub("LibForeverQuests-1.0") == LFQ and LFQ.loading == nil, "the same library table, done loading")

print(("%s: %d quests, %d with a giver, %d with a taker, %d after others; the longest chain %d (%d)"):format(locale, quests, given, taken, chained, longest, of))
if failures > 0 then
	print(failures .. " failed")
	os.exit(1)
end
print("ok")
