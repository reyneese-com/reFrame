-- Minimap icon + radial action menu (custom, no libraries).
local _, ns = ...

local button, radial, catcher
local RADIAL_RADIUS = 46
local DEFAULT_ANGLE = 225

-- Pure math (tested): angle in degrees from minimap center to cursor, and the offset for an angle.
function ns.MinimapAngle(cx, cy, mx, my)
	local deg = math.deg(math.atan2(cy - my, cx - mx))
	if deg < 0 then deg = deg + 360 end
	return deg
end

function ns.MinimapOffset(angle, radius)
	local r = math.rad(angle)
	return math.cos(r) * radius, math.sin(r) * radius
end

-- Where a ring button's text label goes: radially outward from the icon, anchored on the
-- side that faces the ring centre so labels never cover the icon, the minimap button in the
-- middle, or a neighbour. Returns the label anchor point and its x, y offset from the ring centre.
ns.RADIAL_LABEL_GAP = 19 -- half a 30px button + 4px
function ns.RadialLabelPlacement(angle, radius)
	local a = angle % 360
	local x, y = ns.MinimapOffset(a, radius + ns.RADIAL_LABEL_GAP)
	local point
	if math.abs(a - 90) <= 20 then
		point = "BOTTOM"
	elseif math.abs(a - 270) <= 20 then
		point = "TOP"
	elseif math.cos(math.rad(a)) > 0 then
		point = "LEFT"
	else
		point = "RIGHT"
	end
	return point, x, y
end

local function db()
	ns.db.minimap = ns.db.minimap or {}
	if ns.db.minimap.angle == nil then ns.db.minimap.angle = DEFAULT_ANGLE end
	return ns.db.minimap
end

local function minimapRadius()
	local w = Minimap and Minimap.GetWidth and Minimap:GetWidth() or 140
	return (w or 140) / 2 + 5
end

local function placeButton()
	if not button then return end
	local x, y = ns.MinimapOffset(db().angle, minimapRadius())
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function roundIcon(tex)
	if tex.SetMask then pcall(tex.SetMask, tex, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
end

-- Radial actions --------------------------------------------------------------

ns.RADIAL_ACTIONS = {
	{ key = "picture", label = "Take Picture", short = "Shoot", icon = "Interface\\Icons\\INV_Misc_Spyglass_03",
		desc = "Capture now (guides/HUD hidden, logged).",
		run = function() ns:Capture({ source = "minimap" }) end },
	{ key = "photomode", label = "Photo Mode", short = "Photo", icon = "Interface\\Icons\\INV_Misc_Eye_01",
		desc = "Hide UI, zoom out, overlays + HUD.",
		run = function() ns:TogglePhotoMode() end },
	{ key = "grid", label = "Cycle Grid", short = "Grid", icon = "Interface\\Icons\\INV_Misc_Map_01",
		desc = function() return "Now: " .. (ns.OVERLAY_LABELS[ns.db.overlay] or ns.db.overlay) end,
		run = function() ns:CycleOverlay(1) end },
	{ key = "poses", label = "Poses", short = "Poses", icon = "Interface\\Icons\\Spell_Holy_PrayerOfHealing",
		desc = "Emote pose palette.",
		run = function() ns:TogglePosePalette() end },
	{ key = "timer", label = "Timer Shot", short = "Timer", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
		desc = function() return ("Shot after a %ds countdown."):format(math.max(ns.db.countdown or 0, 3)) end,
		run = function()
			ns:WithCountdown(math.max(ns.db.countdown or 0, 3), function() ns:Capture({ source = "timer" }) end)
		end },
	{ key = "tip", label = "Photo Tip", short = "Tip", icon = "Interface\\Icons\\INV_Misc_Book_09",
		desc = "Print a photography tip.",
		run = function() ns:ShowTip() end },
}

function ns:IsRadialOpen()
	return radial and radial:IsShown() or false
end

function ns:CloseRadial()
	if radial then radial:Hide() end
	if catcher then catcher:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
	if GameTooltip then GameTooltip:Hide() end
end

function ns:RunRadialAction(key)
	for _, a in ipairs(ns.RADIAL_ACTIONS) do
		if a.key == key then
			ns:CloseRadial()
			if ns.InCombat() then ns.Print("not available in combat.") return false end
			a.run()
			return true
		end
	end
	return false
end

local function buildRadial()
	if radial then return end
	-- No parent: works from the keybind even while photo mode hides UIParent.
	radial = CreateFrame("Frame", "reFrameRadial", nil)
	radial:SetFrameStrata("FULLSCREEN_DIALOG")
	radial:SetSize(RADIAL_RADIUS * 2 + 40, RADIAL_RADIUS * 2 + 40)
	radial:EnableMouse(false)
	local hub = radial:CreateTexture(nil, "BACKGROUND")
	hub:SetSize(RADIAL_RADIUS * 2 + 36, RADIAL_RADIUS * 2 + 36)
	hub:SetPoint("CENTER")
	hub:SetColorTexture(0, 0, 0, 0.45)
	roundIcon(hub)
	radial.buttons = {}
	local n = #ns.RADIAL_ACTIONS
	for i, a in ipairs(ns.RADIAL_ACTIONS) do
		local b = CreateFrame("Button", nil, radial)
		b:SetSize(30, 30)
		-- Clockwise from the top.
		local angle = 90 - (i - 1) * 360 / n
		local x, y = ns.MinimapOffset(angle, RADIAL_RADIUS)
		b:SetPoint("CENTER", radial, "CENTER", x, y)
		local icon = b:CreateTexture(nil, "ARTWORK")
		icon:SetSize(20, 20)
		icon:SetPoint("CENTER")
		icon:SetTexture(a.icon)
		roundIcon(icon)
		local border = b:CreateTexture(nil, "OVERLAY")
		border:SetSize(52, 52)
		border:SetPoint("TOPLEFT")
		border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
		b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
		-- Always-visible short label, placed radially outward (small outlined font).
		local text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		local font = text.GetFont and text:GetFont()
		pcall(text.SetFont, text, font or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
		text:SetText(a.short or a.label)
		local lp, lx, ly = ns.RadialLabelPlacement(angle, RADIAL_RADIUS)
		text:SetPoint(lp, radial, "CENTER", lx, ly)
		b.label = text
		b.labelPoint = lp
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetScript("OnClick", function() ns:RunRadialAction(a.key) end)
		b:SetScript("OnEnter", function(self)
			if not GameTooltip then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine("|cff7fd4ff" .. a.label .. "|r")
			local d = type(a.desc) == "function" and a.desc() or a.desc
			if d then GameTooltip:AddLine(d, 1, 1, 1) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
		b.key = a.key
		radial.buttons[i] = b
	end
	radial:Hide()
	if UISpecialFrames then table.insert(UISpecialFrames, "reFrameRadial") end -- Esc closes

	-- Close on any click outside the ring.
	catcher = CreateFrame("Frame")
	catcher:SetScript("OnEvent", function()
		if not radial:IsShown() then return end
		if radial:IsMouseOver() or (button and button:IsMouseOver()) then return end
		ns:CloseRadial()
	end)
end

function ns:OpenRadial()
	if ns.InCombat() then
		ns.Print("the reFrame menu is disabled in combat.")
		return false
	end
	buildRadial()
	radial:SetScale((UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1)
	radial:ClearAllPoints()
	if button and button:IsVisible() then
		radial:SetPoint("CENTER", button, "CENTER")
	else
		local scale = radial:GetEffectiveScale() or 1
		local cx, cy = GetCursorPosition()
		radial:SetPoint("CENTER", WorldFrame, "BOTTOMLEFT", (cx or 0) / scale, (cy or 0) / scale)
	end
	radial:Show()
	catcher:RegisterEvent("GLOBAL_MOUSE_DOWN")
	return true
end

function ns:ToggleRadial()
	if ns:IsRadialOpen() then ns:CloseRadial() return false end
	return ns:OpenRadial()
end

-- Minimap button ------------------------------------------------------------------

local function onDragUpdate(self)
	local mx, my = Minimap:GetCenter()
	local scale = Minimap:GetEffectiveScale()
	local cx, cy = GetCursorPosition()
	db().angle = ns.MinimapAngle(cx / scale, cy / scale, mx, my)
	placeButton()
end

local function buildButton()
	if button or not Minimap then return end
	button = CreateFrame("Button", "reFrameMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
	button:SetMovable(true)
	local bg = button:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20)
	bg:SetPoint("TOPLEFT", 7, -5)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18)
	icon:SetPoint("TOPLEFT", 7, -6)
	icon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_03")
	roundIcon(icon)
	button.icon = icon
	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetScript("OnDragStart", function(self)
		ns:CloseRadial()
		self.dragging = true
		self:SetScript("OnUpdate", onDragUpdate)
	end)
	button:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
		self.dragging = false
		placeButton()
	end)
	button:SetScript("OnClick", function(_, btn)
		if btn == "RightButton" then
			ns:CloseRadial()
			ns:TogglePhotoMode()
		else
			ns:ToggleRadial()
		end
	end)
	button:SetScript("OnEnter", function(self)
		if not GameTooltip or ns:IsRadialOpen() then return end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("|cff7fd4ffre|rFrame")
		GameTooltip:AddLine("Click: action ring", 1, 1, 1)
		GameTooltip:AddLine("Right-click: photo mode", 1, 1, 1)
		GameTooltip:AddLine("Drag: move around the minimap", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	placeButton()
end

function ns:UpdateMinimapButton()
	buildButton()
	if not button then return end
	if db().hide then
		ns:CloseRadial()
		button:Hide()
	else
		placeButton()
		button:Show()
	end
end

function ns:SetMinimapShown(show)
	db().hide = not show
	ns:UpdateMinimapButton()
	ns.Print(show and "minimap button shown." or "minimap button hidden (/rf minimap to show).")
end

ns.On("PLAYER_REGEN_DISABLED", function() ns:CloseRadial() end)

ns.OnInit(function() ns:UpdateMinimapButton() end)
