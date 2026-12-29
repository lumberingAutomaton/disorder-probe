-- Quests: facts for a quest log grouped by destination, where clicking a map pin shows its quest.
--   1. Can a click on a map pin be tied to its quest without touching Blizzard's map, in and out of combat?
--   2. Where does the game place each quest, and does that become the turn-in zone once it's finished?
-- It only listens to events and reads fields; no hooks and no calls that change the map or quest log.
-- Log kinds: click, blocked, changed, turnin. db.quests is each character's quest log as last read, by GUID.

local _, ns = ...

local QUIET_SECONDS = 1 -- read the quest log once its events have settled
local FOCUS_SECONDS = 0.2 -- after a click, until the game's focused quest is read again

local last = {} -- by quest ID, this session
local pressed -- the click between mouse down and up
local clickedID
local reading

local function mapName(mapID)
	local info = mapID and mapID ~= 0 and C_Map.GetMapInfo(mapID)
	return info and info.name or nil
end

-- The quest icon under the cursor. Blizzard's pins have pinTemplate and GetQuestID; Questie's icons carry data.Id.
local function iconUnderMouse()
	for _, frame in ipairs(GetMouseFoci()) do
		if not frame:IsForbidden() then
			if type(frame.data) == "table" and frame.data.Id then
				return { owner = "Questie", questID = frame.data.Id, kind = frame.data.Type }
			end
			local questID = frame.pinTemplate and frame.GetQuestID and frame:GetQuestID()
			if questID then
				return { owner = "Blizzard", questID = questID, kind = frame.pinTemplate }
			end
		end
	end
end

local function onMouseDown(probe, button)
	pressed = nil
	if not WorldMapFrame or not WorldMapFrame:IsShown() then
		return
	end
	local icon = iconUnderMouse()
	if not icon then
		return
	end
	icon.title = C_QuestLog.GetTitleForQuestID(icon.questID)
	icon.button = button
	icon.mapID = WorldMapFrame:GetMapID()
	icon.focusBefore = C_SuperTrack.GetSuperTrackedQuestID()
	pressed = probe:Log("click", icon)
end

local function onMouseUp(probe, button)
	local click = pressed
	pressed = nil
	if not click or click.button ~= button then
		return
	end
	if button == "LeftButton" then
		clickedID = click.questID
	end
	probe:After(FOCUS_SECONDS, function()
		click.focusAfter = C_SuperTrack.GetSuperTrackedQuestID()
		probe:Refresh()
	end)
end

local function readQuests(probe)
	local quests, seen, header = {}, {}, nil
	local viewedMap = WorldMapFrame and WorldMapFrame:IsShown() and WorldMapFrame:GetMapID() or nil
	for i = 1, (C_QuestLog.GetNumQuestLogEntries()) do
		local info = C_QuestLog.GetInfo(i)
		if info and info.isHeader then
			header = info.title
		elseif info and not info.isHidden then
			local id = info.questID
			local nextMap, destMap = GetQuestUiMapID(id), GetQuestUiMapID(id, true)
			local waypointMap = C_QuestLog.GetNextWaypoint(id)
			local quest = {
				questID = id, title = info.title, header = header,
				nextMap = nextMap, nextName = mapName(nextMap),
				destMap = destMap, destName = mapName(destMap),
				waypointMap = waypointMap, waypointText = C_QuestLog.GetNextWaypointText(id),
				complete = C_QuestLog.IsComplete(id), ready = C_QuestLog.ReadyForTurnIn(id),
			}
			quests[#quests + 1] = quest
			seen[id] = quest
			local old = last[id]
			if old and (old.nextMap ~= nextMap or old.destMap ~= destMap or old.complete ~= quest.complete
				or old.ready ~= quest.ready) then
				probe:Log("changed", { from = old, to = quest, viewedMap = viewedMap })
			end
		end
	end
	last = seen
	probe.db.quests[UnitGUID("player")] = quests
	probe:Refresh()
end

local function start(probe)
	if not probe.db.quests or probe.db.quests[1] then -- 0.1.0 kept one list for every character
		probe.db.quests = {}
	end
	local function readSoon()
		if not reading then
			reading = true
			probe:After(QUIET_SECONDS, function()
				reading = nil
				readQuests(probe)
			end)
		end
	end
	probe:On("PLAYER_ENTERING_WORLD", readSoon)
	probe:On("QUEST_LOG_UPDATE", readSoon)
	probe:On("QUEST_POI_UPDATE", readSoon)
	probe:On("WAYPOINT_UPDATE", readSoon)
	probe:On("QUEST_TURNED_IN", function(questID)
		local mapID = C_Map.GetBestMapForUnit("player")
		probe:Log("turnin", {
			questID = questID, quest = last[questID], mapID = mapID, mapName = mapName(mapID), zone = GetRealZoneText(),
		})
	end)
	probe:On("GLOBAL_MOUSE_DOWN", function(button)
		onMouseDown(probe, button)
	end)
	probe:On("GLOBAL_MOUSE_UP", function(button)
		onMouseUp(probe, button)
	end)
	local function blocked(addon, action)
		probe:Log("blocked", { addon = addon, action = action, mapShown = WorldMapFrame and WorldMapFrame:IsShown() })
		probe:Refresh()
	end
	probe:On("ADDON_ACTION_BLOCKED", blocked)
	probe:On("ADDON_ACTION_FORBIDDEN", blocked)
end

local function build(probe, panel)
	probe.clicks = ns.Table(panel, {
		{ "Time", 70 }, { "Clicked", 250 }, { "Icon from", 130 }, { "In combat", 80 }, { "Focused after", 150 },
	})
	probe.clicks:SetPoint("TOPLEFT")
	probe.clicks:SetPoint("TOPRIGHT")
	probe.clicks:SetHeight(150)
	probe.quests = ns.Table(panel, {
		{ "Quest", 220 }, { "Log header", 135 }, { "Next stop", 135 }, { "Destination", 135 }, { "Finished", 55 },
	})
	probe.quests:SetPoint("TOPLEFT", probe.clicks, "BOTTOMLEFT", 0, -12)
	probe.quests:SetPoint("BOTTOMRIGHT")
end

local function refresh(probe)
	local entries = {}
	for _, kind in ipairs({ "click", "blocked" }) do
		for i, entry in ipairs(probe.db.log[kind] or {}) do
			entries[#entries + 1] = { entry = entry, i = i, blocked = kind == "blocked" }
		end
	end
	table.sort(entries, function(a, b)
		if a.entry.time ~= b.entry.time then
			return a.entry.time > b.entry.time
		elseif a.blocked ~= b.blocked then
			return a.blocked
		end
		return a.i > b.i
	end)
	local rows = {}
	for _, item in ipairs(entries) do
		local e = item.entry
		local combat = e.combat and "Yes" or "No"
		if item.blocked then
			rows[#rows + 1] = { date("%H:%M:%S", e.time), "Blocked: " .. tostring(e.action), e.addon, combat }
		else
			local focus = e.focusAfter and e.focusAfter ~= 0 and C_QuestLog.GetTitleForQuestID(e.focusAfter)
			rows[#rows + 1] = { date("%H:%M:%S", e.time), e.title or tostring(e.questID), e.owner, combat, focus or "None" }
		end
	end
	probe.clicks:SetRows(rows)

	rows = {}
	for _, q in ipairs(probe.db.quests[UnitGUID("player")] or {}) do
		rows[#rows + 1] = {
			q.title, q.header, q.nextName or "None", q.destName or "None", (q.ready or q.complete) and "Yes" or "No",
			selected = q.questID == clickedID,
		}
	end
	probe.quests:SetRows(rows)
end

ns.Register({ id = "quests", title = "Quests", start = start, build = build, refresh = refresh })
