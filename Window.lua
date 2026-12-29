-- The window: /probe opens and closes it. Tabs on the left, one per probe; the rest belongs to the probe.
-- Escape doesn't close it, so it can stay open beside the map.

local _, ns = ...

local WIDTH, HEIGHT = 900, 600
local TAB_WIDTH, TAB_HEIGHT = 150, 26
local ROW_HEIGHT = 18

local frame, current

-- A scrolling table for probes. columns: { { title, width }, ... }. SetRows takes a list of rows, each a list of texts;
-- a row with selected = true is lit and scrolled to.
function ns.Table(parent, columns)
	local view = CreateFrame("Frame", nil, parent)
	local width = 0
	local function cells(owner, font)
		local list, x = {}, 0
		for i, column in ipairs(columns) do
			local text = owner:CreateFontString(nil, "OVERLAY", font)
			text:SetPoint("LEFT", x + 4, 0)
			text:SetWidth(column[2] - 8)
			text:SetJustifyH("LEFT")
			text:SetWordWrap(false)
			list[i] = text
			x = x + column[2]
		end
		width = x
		return list
	end
	local head = CreateFrame("Frame", nil, view)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(ROW_HEIGHT)
	for i, text in ipairs(cells(head, "GameFontNormalSmall")) do
		text:SetText(columns[i][1])
	end
	local scroll = CreateFrame("ScrollFrame", nil, view, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, -ROW_HEIGHT)
	scroll:SetPoint("BOTTOMRIGHT", -24, 0)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(width, ROW_HEIGHT)
	scroll:SetScrollChild(child)
	local drawn = {}
	function view:SetRows(rows)
		child:SetHeight(math.max(1, #rows) * ROW_HEIGHT)
		for i, data in ipairs(rows) do
			local row = drawn[i]
			if not row then
				row = CreateFrame("Frame", nil, child)
				row:SetSize(width, ROW_HEIGHT)
				row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
				row.lit = row:CreateTexture(nil, "BACKGROUND")
				row.lit:SetAllPoints()
				row.lit:SetColorTexture(1, 0.82, 0, 0.25)
				row.cells = cells(row, "GameFontHighlightSmall")
				drawn[i] = row
			end
			for c, text in ipairs(row.cells) do
				text:SetText(data[c] or "")
			end
			row.lit:SetShown(data.selected == true)
			row:Show()
			if data.selected then
				local most = math.max(0, #rows * ROW_HEIGHT - scroll:GetHeight())
				scroll:SetVerticalScroll(math.min(most, (i - 1) * ROW_HEIGHT))
			end
		end
		for i = #rows + 1, #drawn do
			drawn[i]:Hide()
		end
	end
	return view
end

local function status(probe)
	if probe.running then
		return ns.IsOn(probe) and "Running" or "Stops on /reload"
	end
	return ns.IsOn(probe) and "Starts on /reload" or "Off"
end

function ns.RefreshProbe(probe)
	if frame and frame:IsShown() and probe == current and probe.running and probe.panel and probe.refresh
		and not probe.error then
		probe:Guard(probe.refresh, probe)
	end
end

function ns.RefreshWindow()
	if not frame or not frame:IsShown() or not current then
		return
	end
	for _, probe in ipairs(ns.probes) do
		probe.tab.selected:SetShown(probe == current)
		if probe.panel then
			probe.panel:SetShown(probe == current and not probe.error)
		end
	end
	frame.switch:SetChecked(ns.IsOn(current))
	frame.status:SetText(status(current))
	frame.error:SetText(current.error or "")
end

local function choose(probe)
	current = probe
	ns.db.tab = probe.id
	if probe.running and probe.build and not probe.panel then
		probe.panel = CreateFrame("Frame", nil, frame)
		probe.panel:SetPoint("TOPLEFT", TAB_WIDTH + 28, -72)
		probe.panel:SetPoint("BOTTOMRIGHT", -14, 14)
		probe:Guard(probe.build, probe, probe.panel)
	end
	ns.RefreshWindow()
	ns.RefreshProbe(probe)
end

local function addTab(i, probe)
	local tab = CreateFrame("Button", nil, frame)
	tab:SetSize(TAB_WIDTH, TAB_HEIGHT)
	tab:SetPoint("TOPLEFT", 14, -40 - (i - 1) * (TAB_HEIGHT + 2))
	tab.bg = tab:CreateTexture(nil, "BACKGROUND")
	tab.bg:SetAllPoints()
	tab.bg:SetColorTexture(1, 1, 1, 0.06)
	tab.selected = tab:CreateTexture(nil, "BORDER")
	tab.selected:SetAllPoints()
	tab.selected:SetColorTexture(1, 0.82, 0, 0.25)
	tab.label = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	tab.label:SetPoint("LEFT", 8, 0)
	tab.label:SetText(probe.title)
	tab:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	tab:SetScript("OnClick", function()
		choose(probe)
	end)
	probe.tab = tab
end

local function build()
	frame = CreateFrame("Frame", "DisorderProbeWindow", UIParent, "BackdropTemplate")
	frame:Hide()
	frame:SetSize(WIDTH, HEIGHT)
	local pos = ns.db.windowPos
	if pos then
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
	else
		frame:SetPoint("CENTER")
	end
	frame:SetFrameStrata("HIGH")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		ns.db.windowPos = { x = self:GetLeft(), y = self:GetTop() }
	end)
	-- The same look as the other Disorder windows.
	frame:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	frame:SetBackdropColor(0.05, 0.05, 0.05, 1)

	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 14, -12)
	title:SetText("Disorder - Probe")
	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	frame.switch = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
	frame.switch:SetSize(26, 26)
	frame.switch:SetPoint("TOPLEFT", TAB_WIDTH + 24, -38)
	frame.switch:SetScript("OnClick", function(self)
		ns.SetOn(current, self:GetChecked())
		ns.RefreshWindow()
	end)
	local label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", frame.switch, "RIGHT", 2, 0)
	label:SetText("On")
	frame.status = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	frame.status:SetPoint("LEFT", label, "RIGHT", 16, 0)
	frame.error = frame:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
	frame.error:SetPoint("TOPLEFT", TAB_WIDTH + 28, -72)
	frame.error:SetPoint("RIGHT", -14, 0)
	frame.error:SetJustifyH("LEFT")

	for i, probe in ipairs(ns.probes) do
		addTab(i, probe)
	end
end

function ns.ToggleWindow()
	if not frame then
		build()
	end
	if frame:IsShown() then
		frame:Hide()
		return
	end
	frame:Show()
	local open = current or ns.probes[1]
	for _, probe in ipairs(ns.probes) do
		if not current and probe.id == ns.db.tab then
			open = probe
		end
	end
	if open then
		choose(open)
	end
end

SLASH_DISORDERPROBE1 = "/probe"
SlashCmdList.DISORDERPROBE = function()
	ns.ToggleWindow()
end
