-- Composition overlays (Assassin's Creed style photo mode guides).
local _, ns = ...

ns.OVERLAYS = { "off", "thirds", "phi", "center", "diagonal", "cinema", "frame169", "frame45", "square" }
ns.OVERLAY_LABELS = {
	off = "Off",
	thirds = "Rule of thirds",
	phi = "Golden ratio (phi grid)",
	center = "Center cross",
	diagonal = "Diagonals + reciprocals",
	cinema = "Cinema 2.39:1 letterbox",
	frame169 = "16:9 frame (X landscape)",
	frame45 = "4:5 frame (X portrait)",
	square = "1:1 frame",
}
ns.OVERLAY_TIPS = {
	off = "Clean viewfinder: trust your eye or frame natural arches and trees.",
	thirds = "Place the horizon or eyes on a third line, leaving open space ahead.",
	phi = "Tighter than thirds: ideal for calm, balanced landscapes and portraits.",
	center = "Best for symmetrical bridges, temples, doorways and water reflections.",
	diagonal = "Align roads, rivers, roofs or cliffs along the diagonals to lead the eye.",
	cinema = "Drop the camera low with 2.39:1 bars for widescreen movie-poster drama.",
	frame169 = "Standard widescreen landscape crop for wallpapers and social posts.",
	frame45 = "Tall portrait crop: step closer or lower FOV so the subject fills the frame.",
	square = "Centered 1:1 crop: great for character portraits, icons and clean symmetry.",
}

local Overlay = {}
ns.Overlay = Overlay

local frame, guides, bars
local linePool, texPool, barPool = {}, {}, {}
local usedLines, usedTex, usedBars = 0, 0, 0

local function ensureFrames()
	if frame then return end
	-- No parent: stays visible while UIParent is hidden.
	frame = CreateFrame("Frame", "reFrameOverlay", nil)
	frame:SetFrameStrata("BACKGROUND")
	frame:SetPoint("TOPLEFT", WorldFrame, "TOPLEFT")
	frame:SetPoint("BOTTOMRIGHT", WorldFrame, "BOTTOMRIGHT")
	frame:EnableMouse(false)
	frame:Hide()
	guides = CreateFrame("Frame", nil, frame)
	guides:SetAllPoints(frame)
	bars = CreateFrame("Frame", nil, frame)
	bars:SetAllPoints(frame)
	frame:SetScript("OnSizeChanged", function() if frame:IsShown() then Overlay:Redraw() end end)
end

local function alpha() return ns.db and ns.db.overlayAlpha or 0.55 end

-- A line from (x1,y1) to (x2,y2) in pixels from the bottom-left of the overlay.
local function addLine(x1, y1, x2, y2, thick)
	thick = thick or 1.2
	if guides.CreateLine then
		usedLines = usedLines + 1
		local l = linePool[usedLines]
		if not l then
			l = guides:CreateLine(nil, "ARTWORK")
			linePool[usedLines] = l
		end
		l:SetThickness(thick)
		l:SetColorTexture(1, 1, 1, alpha())
		l:SetStartPoint("BOTTOMLEFT", guides, x1, y1)
		l:SetEndPoint("BOTTOMLEFT", guides, x2, y2)
		l:Show()
		return l
	end
	-- Fallback: only horizontal/vertical lines without the Line widget.
	if x1 ~= x2 and y1 ~= y2 then return nil end
	usedTex = usedTex + 1
	local t = texPool[usedTex]
	if not t then
		t = guides:CreateTexture(nil, "ARTWORK")
		texPool[usedTex] = t
	end
	t:ClearAllPoints()
	t:SetColorTexture(1, 1, 1, alpha())
	if x1 == x2 then
		t:SetPoint("BOTTOMLEFT", guides, "BOTTOMLEFT", x1, math.min(y1, y2))
		t:SetSize(thick, math.abs(y2 - y1))
	else
		t:SetPoint("BOTTOMLEFT", guides, "BOTTOMLEFT", math.min(x1, x2), y1)
		t:SetSize(math.abs(x2 - x1), thick)
	end
	t:Show()
	return t
end

-- A filled rectangle; parentLayer is bars (kept in shot) or guides (dim masks).
local function addRect(parentLayer, x, y, w, h, a)
	if w <= 0 or h <= 0 then return end
	usedBars = usedBars + 1
	local t = barPool[usedBars]
	if not t then
		t = frame:CreateTexture(nil, "BACKGROUND")
		barPool[usedBars] = t
	end
	t:SetParent(parentLayer)
	t:ClearAllPoints()
	t:SetColorTexture(0, 0, 0, a)
	t:SetPoint("BOTTOMLEFT", parentLayer, "BOTTOMLEFT", x, y)
	t:SetSize(w, h)
	t:Show()
end

local function grid(x, y, w, h, f1, f2)
	addLine(x + w * f1, y, x + w * f1, y + h)
	addLine(x + w * f2, y, x + w * f2, y + h)
	addLine(x, y + h * f1, x + w, y + h * f1)
	addLine(x, y + h * f2, x + w, y + h * f2)
end

local function outline(x, y, w, h)
	addLine(x, y, x + w, y, 2)
	addLine(x, y + h, x + w, y + h, 2)
	addLine(x, y, x, y + h, 2)
	addLine(x + w, y, x + w, y + h, 2)
end

local function foot(px, py, ax, ay, bx, by)
	local dx, dy = bx - ax, by - ay
	local t = ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)
	return ax + t * dx, ay + t * dy
end

-- Pure geometry for a frame of aspect ratio r centered in w x h; returns x, y, fw, fh.
function ns.FitAspect(w, h, r)
	if w / h > r then
		local fw = h * r
		return (w - fw) / 2, 0, fw, h
	end
	local fh = w / r
	return 0, (h - fh) / 2, w, fh
end

-- Letterbox bar height for a target ratio (0 if the screen is already wider).
function ns.LetterboxHeight(w, h, r)
	if w / h >= r then return 0 end
	return (h - w / r) / 2
end

local function framed(w, h, r)
	local x, y, fw, fh = ns.FitAspect(w, h, r)
	local dim = 0.55
	addRect(guides, 0, 0, x, h, dim)
	addRect(guides, x + fw, 0, w - x - fw, h, dim)
	addRect(guides, x, 0, fw, y, dim)
	addRect(guides, x, y + fh, fw, h - y - fh, dim)
	outline(x, y, fw, fh)
	grid(x, y, fw, fh, 1 / 3, 2 / 3)
end

function Overlay:Redraw()
	ensureFrames()
	for i = 1, usedLines do linePool[i]:Hide() end
	for i = 1, usedTex do texPool[i]:Hide() end
	for i = 1, usedBars do barPool[i]:Hide() end
	usedLines, usedTex, usedBars = 0, 0, 0
	local mode = ns.db.overlay
	local w, h = frame:GetWidth(), frame:GetHeight()
	if not w or not h or w <= 0 or h <= 0 then return end
	if mode == "thirds" then
		grid(0, 0, w, h, 1 / 3, 2 / 3)
	elseif mode == "phi" then
		grid(0, 0, w, h, 0.382, 0.618)
	elseif mode == "center" then
		addLine(w / 2, 0, w / 2, h)
		addLine(0, h / 2, w, h / 2)
		local s = math.min(w, h) * 0.04
		outline(w / 2 - s, h / 2 - s, s * 2, s * 2)
	elseif mode == "diagonal" then
		addLine(0, 0, w, h)
		addLine(0, h, w, 0)
		local fx, fy = foot(0, h, 0, 0, w, h)
		addLine(0, h, fx, fy)
		fx, fy = foot(w, 0, 0, 0, w, h)
		addLine(w, 0, fx, fy)
		fx, fy = foot(0, 0, 0, h, w, 0)
		addLine(0, 0, fx, fy)
		fx, fy = foot(w, h, 0, h, w, 0)
		addLine(w, h, fx, fy)
	elseif mode == "cinema" then
		local bh = ns.LetterboxHeight(w, h, 2.39)
		addRect(bars, 0, 0, w, bh, 1)
		addRect(bars, 0, h - bh, w, bh, 1)
		grid(0, bh, w, h - 2 * bh, 1 / 3, 2 / 3)
	elseif mode == "frame169" then
		framed(w, h, 16 / 9)
	elseif mode == "frame45" then
		framed(w, h, 4 / 5)
	elseif mode == "square" then
		framed(w, h, 1)
	end
end

function Overlay:Show()
	ensureFrames()
	frame:SetScale(1)
	frame:Show()
	guides:Show()
	bars:Show()
	self:Redraw()
end

function Overlay:Hide()
	if frame then frame:Hide() end
end

function Overlay:IsShown()
	return frame and frame:IsShown() or false
end

-- Hide guides (and optionally bars) for the exact moment of capture.
function Overlay:SetCapturing(capturing)
	if not frame then return end
	if capturing then
		if ns.db.hideGuidesOnCapture then guides:Hide() end
		if not ns.db.keepBarsInShot then bars:Hide() end
	else
		guides:Show()
		bars:Show()
	end
end

function ns:SetOverlay(mode)
	for _, m in ipairs(ns.OVERLAYS) do
		if m == mode then
			ns.db.overlay = mode
			if Overlay:IsShown() then Overlay:Redraw() end
			local tip = ns.OVERLAY_TIPS and ns.OVERLAY_TIPS[mode]
			ns.Print("overlay: " .. ns.OVERLAY_LABELS[mode] .. (tip and (" — |cffb7e4c7" .. tip .. "|r") or ""))
			if ns.UpdateHUD then ns:UpdateHUD() end
			return true
		end
	end
	ns.Print("unknown overlay. Options: " .. table.concat(ns.OVERLAYS, ", "))
	return false
end

function ns:CycleOverlay(step)
	step = step or 1
	local list, cur = ns.OVERLAYS, 1
	for i, m in ipairs(list) do if m == ns.db.overlay then cur = i end end
	local nxt = ((cur - 1 + step) % #list) + 1
	return ns:SetOverlay(list[nxt])
end
