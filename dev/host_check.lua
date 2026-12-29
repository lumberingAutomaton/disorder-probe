-- Runs the host and the quest probe against a small mock of the game. Usage: lua dev/host_check.lua (from the addon
-- folder).
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) end end

local W = {}
W.__index = function(_, k) return W[k] or (type(k) == "string" and k:match("^[A-Z]") and function() end) or nil end
local frames
local function widget() return setmetatable({ shown = true, scripts = {}, events = {} }, W) end
function W:SetScript(n, f) self.scripts[n] = f end
function W:RegisterEvent(e) self.events[e] = true end
function W:UnregisterEvent(e) self.events[e] = nil end
function W:Show() self.shown = true end
function W:Hide() self.shown = false end
function W:SetShown(s) self.shown = s and true or false end
function W:IsShown() return self.shown end
function W:SetText(t) self.text = t end
function W:SetChecked(c) self.checked = c end
function W:GetChecked() return self.checked end
function W:GetHeight() return 100 end
function W:CreateFontString() return widget() end
function W:CreateTexture() return widget() end
function CreateFrame() local w = widget(); frames[#frames + 1] = w; return w end
local function fire(event, ...)
	for _, f in ipairs({ table.unpack(frames) }) do
		if f.events[event] then f.scripts.OnEvent(f, event, ...) end
	end
end
local timers = {}
C_Timer = { After = function(_, f) timers[#timers + 1] = f end }
local function runTimers() local t = timers; timers = {}; for _, f in ipairs(t) do f() end end
time, date = os.time, os.date
function debugstack() return "" end
local combat = false
local me = "Player-1"
function UnitGUID() return me end
function InCombatLockdown() return combat end
function GetRealZoneText() return "Silithus" end
SlashCmdList = {}
UIParent = widget()
WorldMapFrame = widget()
function WorldMapFrame:GetMapID() return 1 end
local foci = {}
function GetMouseFoci() return foci end
local maps = { [1] = "Teldrassil", [2] = "Darkshore", [3] = "Silithus", [4] = "Darnassus" }
C_Map = { GetMapInfo = function(id) return maps[id] and { name = maps[id] } end, GetBestMapForUnit = function() return 4 end }
local focus
C_SuperTrack = { GetSuperTrackedQuestID = function() return focus end }
local complete = false
function GetQuestUiMapID(id, ignoreWaypoints)
	if id == 20 then return 0 end
	return complete and 4 or ignoreWaypoints and 3 or 2
end
local entries = {
	{ isHeader = true, title = "Darnassus" }, { questID = 10, title = "Far Away" }, { questID = 20, title = "Dungeon" },
	{ questID = 30, title = "Hidden", isHidden = true },
}
C_QuestLog = {
	GetNumQuestLogEntries = function() return #entries, 2 end,
	GetInfo = function(i) return entries[i] end,
	GetTitleForQuestID = function(id) return "Quest " .. id end,
	GetNextWaypoint = function() end, GetNextWaypointText = function() end,
	IsComplete = function(id) return id == 10 and complete end,
	ReadyForTurnIn = function(id) return id == 10 and complete end,
}

local broken = { id = "broken", title = "Broken", start = function() error("boom") end }
local function reload()
	frames, timers = {}, {}
	local ns = {}
	for _, file in ipairs({ "Host.lua", "Window.lua", "Probes/Quests.lua" }) do
		assert(loadfile(file))("Disorder_Probe", ns)
	end
	broken = { id = "broken", title = "Broken", start = broken.start }
	ns.Register(broken)
	fire("ADDON_LOADED", "Disorder_Probe")
	return ns, ns.probes[1]
end

-- Off by default, and off means no events.
local ns, quests = reload()
local before = #frames
check(not quests.running and not quests.frame, "a new probe is off with no events")
check(next(ns.db.probes) == nil, "an off probe saves nothing")
SlashCmdList.DISORDERPROBE()
check(#frames > before, "the window opens")
ns.SetOn(quests, true); ns.SetOn(broken, true)
check(not quests.running, "switching on waits for a reload")

-- A broken probe stays in its tab.
ns, quests = reload()
check(quests.running and not quests.error, "the quest probe runs")
check(broken.error and broken.error:find("boom"), "the broken probe keeps its error")
check(#ns.db.probes.broken.log.error == 1, "the error is logged")

-- Quest log.
fire("QUEST_LOG_UPDATE"); fire("QUEST_LOG_UPDATE")
check(#timers == 1, "a burst of events is read once")
runTimers()
local q = quests.db.quests[me]
check(#q == 2, "hidden quests and headers are left out")
check(q[1].header == "Darnassus" and q[1].nextName == "Darkshore" and q[1].destName == "Silithus", "places are read")
check(q[2].destName == nil, "a quest without a map has no place")
SlashCmdList.DISORDERPROBE()
check(quests.clicks and not quests.error, "the tab draws: " .. tostring(quests.error))

-- Clicks.
local pin = { pinTemplate = "QuestPinTemplate", IsForbidden = function() return false end, GetQuestID = function() return 10 end }
combat = true
foci = { pin }
fire("GLOBAL_MOUSE_DOWN", "LeftButton"); focus = 10; fire("GLOBAL_MOUSE_UP", "LeftButton"); runTimers()
local click = quests.db.log.click[1]
check(click.owner == "Blizzard" and click.questID == 10 and click.combat and click.focusAfter == 10, "a pin click is logged")
foci = { { data = { Id = 20, Type = "complete" }, IsForbidden = function() return false end } }
fire("GLOBAL_MOUSE_DOWN", "LeftButton"); fire("GLOBAL_MOUSE_UP", "LeftButton"); runTimers()
check(quests.db.log.click[2].owner == "Questie", "a Questie click is told apart")
foci = { { IsForbidden = function() return true end }, { IsForbidden = function() return false end } }
fire("GLOBAL_MOUSE_DOWN", "LeftButton")
WorldMapFrame:Hide(); foci = { pin }; fire("GLOBAL_MOUSE_DOWN", "LeftButton"); WorldMapFrame:Show()
check(#quests.db.log.click == 2, "other clicks aren't logged")
fire("ADDON_ACTION_BLOCKED", "Disorder_Probe", "SetPassThroughButtons()")
check(#quests.db.log.blocked == 1, "a blocked action is logged")

-- Finished, then turned in.
complete = true; fire("QUEST_LOG_UPDATE"); runTimers()
local changed = quests.db.log.changed
check(#changed == 1 and changed[1].from.destName == "Silithus" and changed[1].to.destName == "Darnassus", "a move is logged")
fire("QUEST_TURNED_IN", 10)
check(quests.db.log.turnin[1].quest.destName == "Darnassus" and quests.db.log.turnin[1].mapName == "Darnassus", "a turn-in is logged")

-- Another character's list doesn't replace this one's.
me = "Player-2"; fire("QUEST_LOG_UPDATE"); runTimers()
check(quests.db.quests["Player-1"] and quests.db.quests["Player-2"], "each character keeps its own list")
check(quests.db.log.click[1].char == "Player-1", "entries say whose they are")

-- The cap is per kind.
for i = 1, 400 do quests:Log("noise", { i = i }) end
check(#quests.db.log.noise == 300 and quests.db.log.noise[300].i == 400, "a kind is capped, newest kept")
check(#quests.db.log.click == 2, "noise doesn't push out clicks")
check(not quests.error, "no errors: " .. tostring(quests.error))

print(fails == 0 and "host OK" or fails .. " failed")
os.exit(fails == 0 and 0 or 1)
