-- Host: keeps the probes, their on/off switches, saved data and logs. A probe that's off is only a name in the list:
-- its start function never runs, so it has no events or hooks. Switches apply on /reload.
-- docs/NOTES.md has how to add a probe.

local ADDON, ns = ...

-- Each kind of log entry has its own list and cap, so a noisy kind can't push the others out.
local MAX_PER_KIND = 300

ns.probes = {} -- in the order they're listed in the .toc

local Probe = {}
Probe.__index = Probe

-- Run a probe's own code. An error is kept for its tab and goes no further.
function Probe:Guard(f, ...)
	local ok, result = xpcall(f, function(err)
		return tostring(err) .. "\n" .. debugstack(2)
	end, ...)
	if ok then
		return result
	end
	self.error = self.error or result
	self:Log("error", { text = result })
	ns.RefreshWindow()
end

-- Call handler(...) with the event's payload.
function Probe:On(event, handler)
	if not self.frame then
		self.frame = CreateFrame("Frame")
		self.handlers = {}
		self.frame:SetScript("OnEvent", function(_, name, ...)
			self:Guard(self.handlers[name], ...)
		end)
	end
	self.handlers[event] = handler
	self.frame:RegisterEvent(event)
end

function Probe:After(seconds, f)
	C_Timer.After(seconds, function()
		self:Guard(f)
	end)
end

-- Adds the time, the character's GUID and whether they're in combat. Returns the entry, so a probe can add to it later.
function Probe:Log(kind, entry)
	entry.time = time()
	entry.char = UnitGUID("player")
	entry.combat = InCombatLockdown()
	local list = self.db.log[kind]
	if not list then
		list = {}
		self.db.log[kind] = list
	end
	list[#list + 1] = entry
	while #list > (self.maxLog or MAX_PER_KIND) do
		table.remove(list, 1)
	end
	return entry
end

-- Redraw the probe's tab, if it's the one on show.
function Probe:Refresh()
	ns.RefreshProbe(self)
end

-- probe: id (its key in the save), title (its tab), start(probe), build(probe, panel), refresh(probe), maxLog.
-- Only id, title and start are needed.
function ns.Register(probe)
	ns.probes[#ns.probes + 1] = setmetatable(probe, Probe)
end

function ns.IsOn(probe)
	return ns.db.on[probe.id] == true
end

function ns.SetOn(probe, on)
	ns.db.on[probe.id] = on or nil
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
	if name ~= ADDON then
		return
	end
	self:UnregisterEvent("ADDON_LOADED")
	Disorder_ProbeDB = Disorder_ProbeDB or {}
	ns.db = Disorder_ProbeDB
	ns.db.on = ns.db.on or {}
	ns.db.probes = ns.db.probes or {}
	for _, probe in ipairs(ns.probes) do
		if ns.IsOn(probe) then
			local saved = ns.db.probes[probe.id] or {}
			ns.db.probes[probe.id] = saved
			saved.log = saved.log or {}
			probe.db = saved
			probe.running = true
			probe:Guard(probe.start, probe)
		end
	end
end)
