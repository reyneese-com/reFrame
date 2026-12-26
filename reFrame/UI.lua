-- Widgets: photo HUD, quick-shot button, pose palette, countdown, ESC catcher, options panel.
local _, ns = ...

local hud, quick, palette, countdown, keycatcher, stampFrame, watermarkFrame
local hudButtons = {}

-- Built-in Warcraft fonts only (guaranteed across Retail, Forever, and Classic).
ns.WATERMARK_FONTS = {
	{ key = "morpheus", label = "Morpheus",      path = "Fonts\\MORPHEUS.TTF" },
	{ key = "frizqt",   label = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
	{ key = "skurri",   label = "Skurri",        path = "Fonts\\SKURRI.TTF" },
	{ key = "arialn",   label = "Arial Narrow",  path = "Fonts\\ARIALN.TTF" },
}
local WATERMARK_SIZES = { 14, 18, 24, 32, 42, 54, 64 }

function ns:GetWatermarkFontInfo(key)
	key = key or (ns.db and ns.db.watermarkFont) or "morpheus"
	for _, f in ipairs(ns.WATERMARK_FONTS) do
		if f.key == key then return f end
	end
	return ns.WATERMARK_FONTS[1]
end

function ns:GetWatermarkFontLabel()
	return ns:GetWatermarkFontInfo().label
end

function ns:SetWatermarkFont(key)
	for _, f in ipairs(ns.WATERMARK_FONTS) do
		if f.key == key then
			ns.db.watermarkFont = key
			return true
		end
	end
	return false
end

function ns:CycleWatermarkFont()
	local cur = ns.db.watermarkFont or "morpheus"
	local nxt = ns.WATERMARK_FONTS[1].key
	for i, f in ipairs(ns.WATERMARK_FONTS) do
		if f.key == cur then
			nxt = ns.WATERMARK_FONTS[(i % #ns.WATERMARK_FONTS) + 1].key
			break
		end
	end
	ns.db.watermarkFont = nxt
	ns.Print("watermark font: " .. ns:GetWatermarkFontLabel())
	if ns.UpdateHUD then ns:UpdateHUD() end
end

function ns:SetWatermarkSize(sz)
	sz = math.floor(tonumber(sz) or 24)
	ns.db.watermarkSize = math.max(12, math.min(72, sz))
	if ns.UpdateHUD then ns:UpdateHUD() end
	return ns.db.watermarkSize
end

function ns:CycleWatermarkSize()
	local cur = ns.db.watermarkSize or 24
	local nxt = WATERMARK_SIZES[1]
	for _, s in ipairs(WATERMARK_SIZES) do
		if s > cur then nxt = s break end
	end
	return ns:SetWatermarkSize(nxt)
end

local function uiScale()
	return (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
end

-- Soothing slate-mist & sage palette designed to blend calmly with scenic photography.
local THEME = {
	panelBg     = { 0.06, 0.09, 0.11, 0.74 },
	panelBorder = { 0.56, 0.69, 0.72, 0.38 },
	btnNormal   = { 0.14, 0.21, 0.24, 0.90 },
	btnHover    = { 0.21, 0.31, 0.35, 0.96 },
	btnDown     = { 0.10, 0.15, 0.18, 0.96 },
	btnBorder   = { 0.48, 0.64, 0.67, 0.48 },
	btnBorderHi = { 0.68, 0.85, 0.84, 0.82 },
	shotNormal  = { 0.17, 0.31, 0.30, 0.95 },
	shotHover   = { 0.23, 0.41, 0.39, 0.98 },
	shotBorder  = { 0.62, 0.86, 0.80, 0.80 },
	exitNormal  = { 0.24, 0.18, 0.20, 0.90 },
	exitHover   = { 0.34, 0.24, 0.27, 0.96 },
	exitBorder  = { 0.66, 0.50, 0.54, 0.55 },
	text        = { 0.91, 0.95, 0.94, 1.00 },
	tipText     = { 0.76, 0.89, 0.86, 1.00 },
}

local function setColor(tex, c)
	tex:SetColorTexture(c[1], c[2], c[3], c[4])
end

local function addBorder(frame, c)
	local edges = {}
	local top = frame:CreateTexture(nil, "BORDER")
	top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	top:SetHeight(1)
	edges[1] = top

	local bottom = frame:CreateTexture(nil, "BORDER")
	bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
	bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	bottom:SetHeight(1)
	edges[2] = bottom

	local left = frame:CreateTexture(nil, "BORDER")
	left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
	left:SetWidth(1)
	edges[3] = left

	local right = frame:CreateTexture(nil, "BORDER")
	right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	right:SetWidth(1)
	edges[4] = right

	for _, e in ipairs(edges) do setColor(e, c) end
	frame._border = edges
	return edges
end

local function setBorderColor(frame, c)
	if not frame._border then return end
	for _, e in ipairs(frame._border) do setColor(e, c) end
end

local function styleButton(b, variant)
	local normal = variant == "shot" and THEME.shotNormal or (variant == "exit" and THEME.exitNormal or THEME.btnNormal)
	local hover  = variant == "shot" and THEME.shotHover  or (variant == "exit" and THEME.exitHover  or THEME.btnHover)
	local border = variant == "shot" and THEME.shotBorder or (variant == "exit" and THEME.exitBorder or THEME.btnBorder)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	setColor(bg, normal)
	addBorder(b, border)
	b._bg = bg
	b._palette = { normal = normal, hover = hover, down = THEME.btnDown, border = border, borderHi = THEME.btnBorderHi }
	b:SetScript("OnEnter", function(self)
		setColor(self._bg, self._palette.hover)
		setBorderColor(self, self._palette.borderHi)
		if self._onEnter then self._onEnter(self) end
	end)
	b:SetScript("OnLeave", function(self)
		setColor(self._bg, self._palette.normal)
		setBorderColor(self, self._palette.border)
		if self._onLeave then self._onLeave(self) end
	end)
	b:HookScript("OnMouseDown", function(self) setColor(self._bg, self._palette.down) end)
	b:HookScript("OnMouseUp", function(self)
		setColor(self._bg, self:IsMouseOver() and self._palette.hover or self._palette.normal)
	end)
	return b
end

local function makeButton(parent, text, w, h, variant)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w or 60, h or 24)
	styleButton(b, variant)
	local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	fs:SetPoint("CENTER", b, "CENTER", 0, 0)
	if fs.SetTextColor then fs:SetTextColor(unpack(THEME.text)) end
	if b.SetFontString then b:SetFontString(fs) end
	b:SetText(text)
	return b
end

local function makeIconButton(parent, iconPath, w, h, variant)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w or 44, h or 24)
	styleButton(b, variant or "shot")
	b:SetText("")
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize((h or 24) - 6, (h or 24) - 6)
	icon:SetPoint("CENTER", b, "CENTER", 0, 0)
	icon:SetTexture(iconPath)
	if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	b.icon = icon
	return b
end

local function savePos(f, key)
	local point, _, relPoint, x, y = f:GetPoint(1)
	ns.db[key] = { point, relPoint, x, y }
end

local function restorePos(f, key, default)
	local p = ns.db[key]
	f:ClearAllPoints()
	if type(p) == "table" and p[1] then
		f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		f:SetPoint(unpack(default))
	end
end

local function makeDraggable(f, key)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetClampedToScreen(true)
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		savePos(self, key)
	end)
end

-- Hold-to-move buttons (orbit/pitch/zoom).
local function holdButton(parent, text, onDown, onUp, w)
	local b = makeButton(parent, text, w or 36, 24)
	b:HookScript("OnMouseDown", onDown)
	b:HookScript("OnMouseUp", onUp)
	b:SetScript("OnHide", onUp)
	return b
end

-- Photo HUD -----------------------------------------------------------------

local function buildHUD()
	if hud then return end
	-- No parent so it stays visible while UIParent is hidden.
	hud = CreateFrame("Frame", "reFrameHUD", nil)
	hud:SetFrameStrata("DIALOG")
	hud:SetSize(420, 152)
	hud:SetScale(uiScale())
	restorePos(hud, "hudPos", { "BOTTOM", UIParent, "BOTTOM", 0, 40 })
	makeDraggable(hud, "hudPos")
	local bg = hud:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	setColor(bg, THEME.panelBg)
	addBorder(hud, THEME.panelBorder)
	local title = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	title:SetPoint("TOPLEFT", 10, -7)
	hud.title = title
	hud.buttons = hudButtons

	local row1 = 26
	local function at(b, x, y) b:SetPoint("TOPLEFT", hud, "TOPLEFT", x, -y) return b end

	hudButtons.shot = at(makeIconButton(hud, "Interface\\Icons\\INV_Misc_Spyglass_03", 44, 24, "shot"), 10, row1)
	hudButtons.shot:SetScript("OnClick", function() ns:QuickShot({ source = "hud" }) end)
	hudButtons.shot._onEnter = function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Shoot")
		GameTooltip:AddLine("Take a screenshot (uses timer if set).", 1, 1, 1, true)
		GameTooltip:AddLine("Saves to WoW Screenshots & copies to clipboard via reframe-companion.", 0.75, 0.9, 1, true)
		GameTooltip:Show()
	end
	hudButtons.shot._onLeave = function() if GameTooltip then GameTooltip:Hide() end end

	hudButtons.burst = at(makeButton(hud, "Burst", 66), 60, row1)
	hudButtons.burst:SetScript("OnClick", function() ns:Burst() end)
	hudButtons.timer = at(makeButton(hud, "Timer", 68), 132, row1)
	hudButtons.timer:SetScript("OnClick", function() ns:CycleCountdown() end)
	hudButtons.grid = at(makeButton(hud, "Grid", 64), 206, row1)
	hudButtons.grid:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	hudButtons.grid:SetScript("OnClick", function(_, btn)
		ns:CycleOverlay(btn == "RightButton" and -1 or 1)
		if hudButtons.grid._onEnter and GameTooltip and GameTooltip:IsShown() then
			hudButtons.grid._onEnter(hudButtons.grid)
		end
	end)
	hudButtons.grid._onEnter = function(self)
		if not GameTooltip then return end
		local mode = ns.db.overlay or "thirds"
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Grid: " .. (ns.OVERLAY_LABELS[mode] or mode))
		local tip = ns.OVERLAY_TIPS and ns.OVERLAY_TIPS[mode]
		if tip then GameTooltip:AddLine(tip, 0.76, 0.92, 0.86, true) end
		GameTooltip:AddLine("Left-click: next grid | Right-click: previous grid", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end
	hudButtons.grid._onLeave = function() if GameTooltip then GameTooltip:Hide() end end

	hudButtons.poses = at(makeButton(hud, "Poses", 68), 276, row1)
	hudButtons.poses:SetScript("OnClick", function() ns:TogglePosePalette() end)
	hudButtons.exit = at(makeButton(hud, "Exit", 60, 24, "exit"), 350, row1)
	hudButtons.exit:SetScript("OnClick", function() ns:ExitPhotoMode() end)

	local row2 = 56
	at(holdButton(hud, "<", function() ns:Orbit("left", true) end, function() ns:Orbit("left", false) end, 36), 10, row2)
	at(holdButton(hud, ">", function() ns:Orbit("right", true) end, function() ns:Orbit("right", false) end, 36), 50, row2)
	at(holdButton(hud, "^", function() ns:Pitch("up", true) end, function() ns:Pitch("up", false) end, 36), 92, row2)
	at(holdButton(hud, "v", function() ns:Pitch("down", true) end, function() ns:Pitch("down", false) end, 36), 132, row2)
	at(holdButton(hud, "+", function() ns:Zoom("in", true) end, function() ns:Zoom("in", false) end, 36), 174, row2)
	at(holdButton(hud, "-", function() ns:Zoom("out", true) end, function() ns:Zoom("out", false) end, 36), 214, row2)
	hudButtons.pan = at(makeButton(hud, "Pan", 72), 258, row2)
	hudButtons.pan:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	hudButtons.pan:SetScript("OnClick", function(_, btn) ns:TogglePan(btn == "RightButton" and "left" or "right") end)
	hudButtons.ac = at(makeButton(hud, "Offset", 74), 336, row2)
	hudButtons.ac:SetScript("OnClick", function() ns:SetActionCamOption(not ns.db.actionCam) end)
	hudButtons.ac._onEnter = function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Shoulder Offset (ActionCam)")
		GameTooltip:AddLine("Moves character off-center (third-person view) and adds dynamic vertical pitch.", 1, 1, 1, true)
		GameTooltip:AddLine("Current status: " .. (ns.db.actionCam and "|cff00ff00Active|r" or "|cffff2020Off|r"), 1, 1, 1, true)
		GameTooltip:AddLine("Offset distance: " .. tostring(ns.db.shoulder or 1.2) .. " (adjust via /rf shoulder <-5..5> or Options)", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end
	hudButtons.ac._onLeave = function() if GameTooltip then GameTooltip:Hide() end end

	local row3 = 86
	local fovm = at(makeButton(hud, "FOV-", 44), 10, row3)
	fovm:SetScript("OnClick", function() ns:FOVStep(-5) end)
	local fovp = at(makeButton(hud, "FOV+", 44), 58, row3)
	fovp:SetScript("OnClick", function() ns:FOVStep(5) end)
	for i = 1, 3 do
		local b = at(makeButton(hud, "P" .. i, 30), 108 + (i - 1) * 33, row3)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetScript("OnClick", function(_, btn)
			if btn == "RightButton" or IsShiftKeyDown() then ns:SavePreset(i) else ns:LoadPreset(i) end
		end)
	end
	hudButtons.stamp = at(makeButton(hud, "Stamp", 52), 210, row3)
	hudButtons.stamp:SetScript("OnClick", function()
		ns.db.timestampInShot = not ns.db.timestampInShot
		ns.Print(ns.db.timestampInShot and ("capture timestamp on (" .. ns.FormatCaptureTimestamp() .. ")") or "capture timestamp off.")
		ns:UpdateHUD()
		if hudButtons.stamp._onEnter and GameTooltip and GameTooltip:IsShown() then
			hudButtons.stamp._onEnter(hudButtons.stamp)
		end
	end)
	hudButtons.stamp._onEnter = function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Capture Timestamp")
		GameTooltip:AddLine("Imprints local date, time and timezone in the bottom-right corner of screenshots.", 1, 1, 1, true)
		GameTooltip:AddLine("Status: " .. (ns.db.timestampInShot and "|cff8fd3c8On|r" or "|cff9aa5a8Off|r"), 1, 1, 1, true)
		GameTooltip:AddLine("Preview: " .. ns.FormatCaptureTimestamp(), 0.76, 0.92, 0.86, true)
		GameTooltip:Show()
	end
	hudButtons.stamp._onLeave = function() if GameTooltip then GameTooltip:Hide() end end

	hudButtons.wm = at(makeButton(hud, "WM", 44), 266, row3)
	hudButtons.wm:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	hudButtons.wm:SetScript("OnClick", function(_, btn)
		if btn == "RightButton" then
			ns:CycleWatermarkSize()
			ns.Print("watermark size: " .. tostring(ns.db.watermarkSize) .. "pt")
		elseif IsShiftKeyDown() then
			ns:CycleWatermarkFont()
		else
			ns.db.watermarkInShot = not ns.db.watermarkInShot
			ns.Print(ns.db.watermarkInShot and ("watermark on: " .. tostring(ns.db.watermarkText)) or "watermark off.")
			ns:UpdateHUD()
		end
		if hudButtons.wm._onEnter and GameTooltip and GameTooltip:IsShown() then
			hudButtons.wm._onEnter(hudButtons.wm)
		end
	end)
	hudButtons.wm._onEnter = function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Logo Watermark (Warcraft Font)")
		GameTooltip:AddLine("Status: " .. (ns.db.watermarkInShot and "|cff8fd3c8On|r" or "|cff9aa5a8Off|r"), 1, 1, 1, true)
		GameTooltip:AddLine(("Text: %s  |  Font: %s  |  Size: %dpt"):format(
			tostring(ns.db.watermarkText or ""), ns:GetWatermarkFontLabel(), ns.db.watermarkSize or 24), 0.76, 0.92, 0.86, true)
		GameTooltip:AddLine("Left-click: toggle | Right-click: resize font | Shift-click: switch font", 0.7, 0.7, 0.7, true)
		GameTooltip:AddLine("Change text: /rf wm text <your logo>", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end
	hudButtons.wm._onLeave = function() if GameTooltip then GameTooltip:Hide() end end

	local tip = at(makeButton(hud, "Tip", 44), 316, row3)
	tip:SetScript("OnClick", function() ns:ShowTip() end)
	local ui = at(makeButton(hud, "UI", 44), 366, row3)
	ui:SetScript("OnClick", function() ns:TogglePeekUI() end)

	local gridTip = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	gridTip:SetPoint("TOPLEFT", 10, -116)
	gridTip:SetPoint("TOPRIGHT", -10, -116)
	if gridTip.SetJustifyH then gridTip:SetJustifyH("LEFT") end
	if gridTip.SetTextColor then gridTip:SetTextColor(unpack(THEME.tipText)) end
	hud.gridTip = gridTip

	local help = hud:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	help:SetPoint("BOTTOMLEFT", 10, 7)
	help:SetText("Right-drag: orbit | P1-3: click load, right save | Shots save & copy to clipboard")
	hud:Hide()
end

local function syncToggleButton(btn, on)
	if not (btn and btn._bg) then return end
	btn._palette.normal = on and THEME.shotNormal or THEME.btnNormal
	btn._palette.hover  = on and THEME.shotHover  or THEME.btnHover
	btn._palette.border = on and THEME.shotBorder or THEME.btnBorder
	setColor(btn._bg, btn:IsMouseOver() and btn._palette.hover or btn._palette.normal)
	setBorderColor(btn, btn:IsMouseOver() and btn._palette.borderHi or btn._palette.border)
end

function ns:UpdateHUD()
	if not hud then return end
	local db = ns.db
	hud.title:SetText(("|cff8fd3c8reFrame|r  %s  |  timer %s  |  FOV %s%s%s%s%s"):format(
		ns.OVERLAY_LABELS[db.overlay] or db.overlay,
		db.countdown > 0 and (db.countdown .. "s") or "off",
		tostring(ns:GetFOV() or "-"),
		ns.panning and "  |  panning" or "",
		db.actionCam and "  |  AC" or "",
		db.timestampInShot and "  |  stamp" or "",
		db.watermarkInShot and "  |  WM" or ""))
	if hud.gridTip then
		local tip = ns.OVERLAY_TIPS and ns.OVERLAY_TIPS[db.overlay]
		hud.gridTip:SetText(tip and ("Tip: " .. tip) or "")
	end
	syncToggleButton(hudButtons.stamp, db.timestampInShot and true or false)
	syncToggleButton(hudButtons.wm, db.watermarkInShot and true or false)
end

function ns:ShowHUD(show)
	buildHUD()
	if show and ns.db.showHud then
		hud:SetScale(uiScale())
		hud:Show()
		ns:UpdateHUD()
	else
		hud:Hide()
		if palette then palette:Hide() end
	end
end

function ns:ToggleHUD()
	ns.db.showHud = not ns.db.showHud
	if ns.photoActive then ns:ShowHUD(true) end
	ns.Print(ns.db.showHud and "HUD shown." or "HUD hidden (keybinds and /rf still work).")
end

-- Pose palette ------------------------------------------------------------------

local function buildPalette()
	if palette then return end
	palette = CreateFrame("Frame", "reFramePoses", nil)
	palette:SetFrameStrata("DIALOG")
	local cols = 8
	local rows = math.ceil(#ns.POSES / cols)
	palette:SetSize(cols * 64 + 12, rows * 26 + 34)
	palette:SetScale(uiScale())
	restorePos(palette, "palettePos", { "BOTTOM", UIParent, "BOTTOM", 0, 180 })
	makeDraggable(palette, "palettePos")
	local bg = palette:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.55)
	local t = palette:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	t:SetPoint("TOPLEFT", 8, -6)
	t:SetText("Poses: left-click = emote + shot, right-click = emote only")
	for i, p in ipairs(ns.POSES) do
		local b = makeButton(palette, p.short or p.label, 62, 22)
		local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
		b:SetPoint("TOPLEFT", palette, "TOPLEFT", 6 + c * 64, -24 - r * 26)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetScript("OnClick", function(_, btn)
			if btn == "RightButton" then ns:DoPose(p.token) else ns:PoseAndShoot(p.token) end
		end)
	end
	palette:Hide()
end

function ns:TogglePosePalette()
	buildPalette()
	if palette:IsShown() then palette:Hide() else
		palette:SetScale(uiScale())
		palette:Show()
	end
end

-- Quick-shot floating button --------------------------------------------------------

local function buildQuick()
	if quick then return end
	quick = CreateFrame("Button", "reFrameQuickButton", UIParent)
	quick:SetSize(36, 36)
	quick:SetFrameStrata("MEDIUM")
	restorePos(quick, "quickButtonPos", { "RIGHT", UIParent, "RIGHT", -60, 0 })
	makeDraggable(quick, "quickButtonPos")
	local icon = quick:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_03")
	quick:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	quick:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	quick:SetScript("OnClick", function(_, btn)
		if btn == "RightButton" then
			ns:TogglePhotoMode()
		elseif IsShiftKeyDown() then
			ns:Burst()
		elseif IsControlKeyDown() then
			ns:TogglePosePalette()
		else
			ns:QuickShot()
		end
	end)
	quick:SetScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("reFrame")
		GameTooltip:AddLine("Click: quick shot (timer if set)", 1, 1, 1)
		GameTooltip:AddLine("Shift-click: burst", 1, 1, 1)
		GameTooltip:AddLine("Ctrl-click: pose palette", 1, 1, 1)
		GameTooltip:AddLine("Right-click: photo mode", 1, 1, 1)
		GameTooltip:AddLine("Drag: move", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	quick:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

function ns:UpdateQuickButton()
	buildQuick()
	if ns.db.showQuickButton then quick:Show() else quick:Hide() end
end

-- Countdown display --------------------------------------------------------------

function ns:ShowCountdown(n)
	if not countdown then
		countdown = CreateFrame("Frame", "reFrameCountdown", nil)
		countdown:SetFrameStrata("FULLSCREEN_DIALOG")
		countdown:SetSize(200, 120)
		countdown:SetPoint("CENTER", WorldFrame, "CENTER", 0, 120)
		countdown.text = countdown:CreateFontString(nil, "OVERLAY")
		countdown.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 72, "OUTLINE")
		countdown.text:SetPoint("CENTER")
	end
	if n then
		countdown.text:SetText(tostring(n))
		countdown:Show()
	else
		countdown:Hide()
	end
end

-- Capture timestamp imprint (shown only on the captured screenshot frame) --------

local function showCaptureStamp(show)
	if not show then
		if stampFrame then stampFrame:Hide() end
		return
	end
	if not stampFrame then
		stampFrame = CreateFrame("Frame", "reFrameStamp", nil)
		stampFrame:SetFrameStrata("FULLSCREEN_DIALOG")
		local bg = stampFrame:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.04, 0.06, 0.08, 0.55)
		local fs = stampFrame:CreateFontString(nil, "OVERLAY")
		fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 13, "OUTLINE")
		fs:SetPoint("CENTER", stampFrame, "CENTER", 0, 0)
		if fs.SetTextColor then fs:SetTextColor(0.95, 0.92, 0.84, 0.96) end
		stampFrame.text = fs
	end
	local text = ns.FormatCaptureTimestamp()
	stampFrame.text:SetText(text)
	local tw = (stampFrame.text.GetStringWidth and stampFrame.text:GetStringWidth()) or (#text * 7)
	stampFrame:SetScale(uiScale())
	stampFrame:SetSize(math.max(180, tw + 20), 24)
	stampFrame:ClearAllPoints()
	stampFrame:SetPoint("BOTTOMRIGHT", WorldFrame, "BOTTOMRIGHT", -20, 18)
	stampFrame:Show()
end

-- Warcraft-font logo watermark (shown only on the captured screenshot frame) -------

local function showCaptureWatermark(show)
	if not show then
		if watermarkFrame then watermarkFrame:Hide() end
		return
	end
	local text = ns.db and ns.db.watermarkText
	if not text or text == "" then
		if watermarkFrame then watermarkFrame:Hide() end
		return
	end
	if not watermarkFrame then
		watermarkFrame = CreateFrame("Frame", "reFrameWatermark", nil)
		watermarkFrame:SetFrameStrata("FULLSCREEN_DIALOG")
		local fs = watermarkFrame:CreateFontString(nil, "OVERLAY")
		fs:SetPoint("BOTTOMLEFT", watermarkFrame, "BOTTOMLEFT", 0, 0)
		if fs.SetShadowOffset then fs:SetShadowOffset(2, -2) end
		if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 0.78) end
		watermarkFrame.text = fs
	end
	local fontInfo = ns:GetWatermarkFontInfo()
	local size = math.max(12, math.min(72, tonumber(ns.db and ns.db.watermarkSize) or 24))
	local alpha = math.max(0.2, math.min(1, tonumber(ns.db and ns.db.watermarkAlpha) or 0.85))
	watermarkFrame.text:SetFont(fontInfo.path, size, "OUTLINE")
	if watermarkFrame.text.SetTextColor then watermarkFrame.text:SetTextColor(0.96, 0.93, 0.86, alpha) end
	watermarkFrame.text:SetText(text)
	local tw = (watermarkFrame.text.GetStringWidth and watermarkFrame.text:GetStringWidth()) or (#text * size * 0.6)
	watermarkFrame:SetScale(uiScale())
	watermarkFrame:SetSize(math.max(80, tw + 12), size + 12)
	watermarkFrame:ClearAllPoints()
	watermarkFrame:SetPoint("BOTTOMLEFT", WorldFrame, "BOTTOMLEFT", 24, 20)
	watermarkFrame:Show()
end

-- Hide our own widgets for the exact frame of capture -----------------------------

local hiddenForCapture = {}
function ns:SetUICaptureHidden(capturing)
	if capturing then
		ns.Wipe(hiddenForCapture)
		if ns.CloseRadial then ns:CloseRadial() end
		for _, f in ipairs({ hud, palette, quick, countdown, _G.reFrameMinimapButton }) do
			if f and f:IsShown() and (f ~= hud or ns.db.hideHudOnCapture) then
				hiddenForCapture[#hiddenForCapture + 1] = f
				f:Hide()
			end
		end
		if GameTooltip then GameTooltip:Hide() end
		showCaptureStamp(ns.db and ns.db.timestampInShot)
		showCaptureWatermark(ns.db and ns.db.watermarkInShot)
	else
		showCaptureStamp(false)
		showCaptureWatermark(false)
		for _, f in ipairs(hiddenForCapture) do f:Show() end
		ns.Wipe(hiddenForCapture)
	end
end

-- ESC exits photo mode. Only enabled if keyboard propagation works in this client,
-- so we can never swallow movement keys.
local function buildKeyCatcher()
	if keycatcher ~= nil then return end
	local f = CreateFrame("Frame", "reFrameKeyCatcher", nil)
	if not (f.EnableKeyboard and f.SetPropagateKeyboardInput) or not pcall(f.SetPropagateKeyboardInput, f, true) then
		keycatcher = false
		return
	end
	f:SetFrameStrata("TOOLTIP")
	f:SetScript("OnKeyDown", function(self, key)
		if key == "ESCAPE" and ns.photoActive and not ns.InCombat() then
			pcall(self.SetPropagateKeyboardInput, self, false)
			if ns.IsRadialOpen and ns:IsRadialOpen() then ns:CloseRadial() else ns:ExitPhotoMode() end
		else
			pcall(self.SetPropagateKeyboardInput, self, true)
		end
	end)
	f:Hide()
	keycatcher = f
end

function ns:SetKeyCatcher(on)
	buildKeyCatcher()
	if not keycatcher then return end
	if on and ns.db.escExits and not ns.InCombat() then
		keycatcher:Show()
		pcall(keycatcher.EnableKeyboard, keycatcher, true)
	else
		pcall(keycatcher.EnableKeyboard, keycatcher, false)
		keycatcher:Hide()
	end
end

-- Options panel ----------------------------------------------------------------

local function buildOptions()
	local panel = CreateFrame("Frame", "reFrameOptions")
	panel.name = "reFrame"
	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("reFrame " .. ns.version)
	local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
	sub:SetText("Photo mode for WoW Forever. Type /rf help for all commands. Keybinds: Options > Keybindings > AddOns.")

	local y = -70
	local refreshers = {}
	local function check(label, key, onChange)
		local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
		cb:SetPoint("TOPLEFT", 16, y)
		local fs = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
		fs:SetText(label)
		cb:SetScript("OnClick", function(self)
			local v = self:GetChecked() and true or false
			if onChange then onChange(v) else ns.db[key] = v end
		end)
		refreshers[#refreshers + 1] = function()
			local v = ns.db[key]
			if key == "minimapShown" then v = not (ns.db.minimap and ns.db.minimap.hide) end
			cb:SetChecked(v and true or false)
		end
		y = y - 30
	end
	local function cycle(label, getText, onClick)
		local b = makeButton(panel, "", 140, 22)
		b:SetPoint("TOPLEFT", 20, y)
		local fs = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		fs:SetPoint("LEFT", b, "RIGHT", 8, 0)
		fs:SetText(label)
		b:SetScript("OnClick", function() onClick() b:SetText(getText()) end)
		refreshers[#refreshers + 1] = function() b:SetText(getText()) end
		y = y - 30
	end

	check("Show quick-shot button", "showQuickButton", function(v) ns.db.showQuickButton = v ns:UpdateQuickButton() end)
	check("Show minimap button", "minimapShown", function(v) ns:SetMinimapShown(v) end)
	check("Show photo HUD in photo mode", "showHud", function(v) ns.db.showHud = v if ns.photoActive then ns:ShowHUD(true) end end)
	check("Max zoom-out in photo mode", "maxZoom")
	check("Steady camera in photo mode (no auto-swing behind the character)", "steadyCamera")
	check("ActionCam mode (over-the-shoulder offset & dynamic pitch)", "actionCam", function(v) ns:SetActionCamOption(v) end)
	check("Hide grid guides at the moment of capture", "hideGuidesOnCapture")
	check("Keep cinema letterbox bars in the screenshot", "keepBarsInShot")
	check("Hide the HUD at the moment of capture", "hideHudOnCapture")
	check("Imprint date, time & timezone on captured screenshots", "timestampInShot", function(v)
		ns.db.timestampInShot = v
		ns:UpdateHUD()
	end)
	check("Imprint Warcraft-font logo watermark on captured screenshots (/rf wm text <logo>)", "watermarkInShot", function(v)
		ns.db.watermarkInShot = v
		ns:UpdateHUD()
	end)
	check("Esc exits photo mode", "escExits")
	check("Clipboard companion reminder (once per session)", "clipboardHint")
	cycle("Composition overlay", function() return ns.OVERLAY_LABELS[ns.db.overlay] end, function() ns:CycleOverlay() end)
	cycle("Countdown", function() return ns.db.countdown > 0 and (ns.db.countdown .. " s") or "Off" end, function() ns:CycleCountdown() end)
	cycle("Burst count", function() return tostring(ns.db.burstCount) end, function()
		ns.db.burstCount = (ns.db.burstCount % 5) + 1
		if ns.db.burstCount < 2 then ns.db.burstCount = 2 end
	end)
	cycle("Slow pan speed", function() return tostring(ns.db.panSpeed) end, function()
		local speeds = { 0.02, 0.04, 0.08, 0.15 }
		local nxt = speeds[1]
		for i, s in ipairs(speeds) do if s == ns.db.panSpeed then nxt = speeds[i % #speeds + 1] end end
		ns.db.panSpeed = nxt
	end)
	cycle("Shoulder offset (ActionCam over-the-shoulder perspective)", function() return tostring(ns.db.shoulder) end, function()
		local v = ns.db.shoulder + 0.4
		if v > 2.01 then v = -2 end
		ns:SetShoulder(math.floor(v * 10 + 0.5) / 10)
	end)
	cycle("Watermark Warcraft font", function() return ns:GetWatermarkFontLabel() end, function() ns:CycleWatermarkFont() end)
	cycle("Watermark font size", function() return tostring(ns.db.watermarkSize or 24) .. " pt" end, function() ns:CycleWatermarkSize() end)

	panel:SetScript("OnShow", function() for _, r in ipairs(refreshers) do r() end end)

	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		local category = Settings.RegisterCanvasLayoutCategory(panel, "reFrame")
		Settings.RegisterAddOnCategory(category)
		ns.settingsCategory = category
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end
	ns.optionsPanel = panel
end

function ns:OpenOptions()
	if ns.InCombat() then ns.Print("options can't open in combat.") return end
	if ns.photoActive then ns:ExitPhotoMode() end
	if ns.settingsCategory and Settings and Settings.OpenToCategory then
		local id = ns.settingsCategory.GetID and ns.settingsCategory:GetID() or ns.settingsCategory.ID
		pcall(Settings.OpenToCategory, id)
	elseif InterfaceOptionsFrame_OpenToCategory and ns.optionsPanel then
		InterfaceOptionsFrame_OpenToCategory(ns.optionsPanel)
	else
		ns.Print("options panel not available; use /rf help.")
	end
end

ns.OnInit(function()
	ns:UpdateQuickButton()
	local ok, err = pcall(buildOptions)
	if not ok then ns.Print("options panel unavailable: " .. tostring(err)) end
end)
