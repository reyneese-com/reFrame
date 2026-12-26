-- Stub WoW API harness for reFrame. Run: lua5.1 tests/harness.lua (from repo root)
local unpack = unpack or table.unpack
local clock = 0
local timers = {}
local calls = {}
local function record(name, ...) calls[#calls + 1] = { name, ... } end
local function count(name) local n = 0 for _, c in ipairs(calls) do if c[1] == name then n = n + 1 end end return n end

-- generic widget mock
local allFrames = {}
local Widget = {}
Widget.__index = function(t, k)
	local v = rawget(Widget, k)
	if v then return v end
	return function() return nil end
end
function Widget.new(kind, name, parent)
	local o = setmetatable({ kind = kind, name = name, parent = parent, shown = true, scripts = {}, events = {}, w = 100, h = 100, alpha = 1 }, Widget)
	allFrames[#allFrames + 1] = o
	if name then _G[name] = o end
	return o
end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:IsShown() return self.shown end
function Widget:SetShown(v) self.shown = v and true or false end
function Widget:SetScript(k, f) self.scripts[k] = f end
function Widget:GetScript(k) return self.scripts[k] end
function Widget:HookScript(k, f) self.scripts[k] = f end
function Widget:RegisterEvent(e) self.events[e] = true end
function Widget:UnregisterEvent(e) self.events[e] = nil end
function Widget:SetPoint(...) self.point = { ... } end
function Widget:IsMouseOver() return rawget(self, "mouseOver") or false end
function Widget:IsVisible()
	local f = self
	while f do if not f.shown then return false end f = rawget(f, "parent") end
	return true
end
function Widget:GetCenter() return rawget(self, "cx") or 500, rawget(self, "cy") or 400 end
function Widget:GetFrameLevel() return 2 end
function Widget:GetWidth() return self.w end
function Widget:GetHeight() return self.h end
function Widget:SetSize(w, h) self.w, self.h = w, h end
function Widget:SetAlpha(a) self.alpha = a end
function Widget:GetAlpha() return self.alpha end
function Widget:GetPoint() return "CENTER", nil, "CENTER", 10, 20 end
function Widget:GetEffectiveScale() return 1 end
function Widget:CreateTexture() return Widget.new("Texture") end
function Widget:CreateFontString() return Widget.new("FontString") end
function Widget:SetText(t) self._text = t end
function Widget:GetText() return rawget(self, "_text") end
function Widget:CreateLine() local l = Widget.new("Line") return l end
function Widget:SetPropagateKeyboardInput(v) self.propagate = v end
function Widget:GetChecked() return self.checked end
function Widget:SetChecked(v) self.checked = v end

_G.CreateFrame = function(kind, name, parent) return Widget.new(kind, name, parent) end
_G.UIParent = Widget.new("Frame", "UIParent")
_G.WorldFrame = Widget.new("Frame", "WorldFrame")
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) print("  [chat] " .. m) end }
_G.GameTooltip = Widget.new("GameTooltip")
_G.SlashCmdList = {}
_G.Minimap = Widget.new("Frame", "Minimap", _G.UIParent)
_G.Minimap.w, _G.Minimap.h = 140, 140
_G.UISpecialFrames = {}
local cursorX, cursorY = 0, 0
_G.GetCursorPosition = function() return cursorX, cursorY end

local inCombat = false
_G.InCombatLockdown = function() return inCombat end
local cvars = { cameraDistanceMaxZoomFactor = "1.9", cameraSmoothStyle = "4", cameraFov = "90", test_cameraOverShoulder = "0",
	test_cameraDynamicPitch = "0", CameraKeepCharacterCentered = "1", CameraReduceUnexpectedMovement = "0" }
_G.C_CVar = {
	GetCVar = function(n) return cvars[n] end,
	SetCVar = function(n, v) if cvars[n] == nil then return false end cvars[n] = tostring(v) record("SetCVar", n, v) return true end,
}
_G.GetCameraFOVDefaults = function() return 90, 50, 90 end
_G.C_Timer = {
	After = function(s, f) timers[#timers + 1] = { at = clock + s, fn = f } end,
	NewTicker = function(s, f, n)
		local tk = { cancelled = false }
		function tk:Cancel() self.cancelled = true end
		local left = n or math.huge
		local function step()
			if tk.cancelled then return end
			f(tk)
			left = left - 1
			if left > 0 and not tk.cancelled then timers[#timers + 1] = { at = clock + s, fn = step } end
		end
		timers[#timers + 1] = { at = clock + s, fn = step }
		return tk
	end,
}
local function advance(sec)
	local target = clock + sec
	while true do
		table.sort(timers, function(a, b) return a.at < b.at end)
		local t = timers[1]
		if not t or t.at > target then break end
		table.remove(timers, 1)
		clock = t.at
		t.fn()
	end
	clock = target
end

local overlayGuidesShownAtCapture
_G.Screenshot = function()
	record("Screenshot")
	-- inspect overlay state at the moment of capture
	local ov = _G.reFrameOverlay
	overlayGuidesShownAtCapture = nil
	if ov then
		for _, f in ipairs(allFrames) do
			if f.parent == ov and f.kind == "Frame" then
				overlayGuidesShownAtCapture = overlayGuidesShownAtCapture or {}
				overlayGuidesShownAtCapture[#overlayGuidesShownAtCapture + 1] = f.shown
			end
		end
	end
	return true
end
for _, n in ipairs({ "MoveViewLeftStart", "MoveViewLeftStop", "MoveViewRightStart", "MoveViewRightStop", "MoveViewUpStart",
	"MoveViewUpStop", "MoveViewDownStart", "MoveViewDownStop", "MoveViewInStart", "MoveViewInStop", "MoveViewOutStart",
	"MoveViewOutStop", "CameraZoomOut", "SaveView", "SetView" }) do
	_G[n] = function(...) record(n, ...) end
end
_G.C_ChatInfo = { PerformEmote = function(tok) record("PerformEmote", tok) return true end }
_G.GetGameTime = function() return 18, 15 end
_G.GetRealZoneText = function() return "Teldrassil" end
_G.GetZoneText = _G.GetRealZoneText
_G.GetSubZoneText = function() return "Dolanaar" end
_G.C_Map = {
	GetBestMapForUnit = function() return 1438 end,
	GetPlayerMapPosition = function() return { GetXY = function() return 0.5612, 0.5234 end } end,
}
_G.UnitName = function() return "Reyneese" end
_G.UnitRace = function() return "Night Elf" end
_G.UnitClass = function() return "Priest" end
_G.UnitLevel = function() return 14 end
_G.GetRealmName = function() return "Forever-Normal" end
_G.IsInInstance = function() return false, "none" end
_G.IsIndoors = function() return false end
_G.UnitIsDeadOrGhost = function() return false end
_G.IsShiftKeyDown = function() return false end
_G.IsControlKeyDown = function() return false end
_G.issecretvalue = function() return false end
_G.time = os.time
_G.date = os.date
_G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
local registered
_G.Settings = {
	RegisterCanvasLayoutCategory = function(panel, name) registered = name return { GetID = function() return 42 end } end,
	RegisterAddOnCategory = function() end,
	OpenToCategory = function(id) record("OpenToCategory", id) end,
}

-- load addon in TOC order
local ns = {}
local toc = io.open("reFrame/reFrame.toc"):read("*a")
for file in toc:gmatch("\n([%w_]+%.lua)") do
	local chunk = assert(loadfile("reFrame/" .. file))
	chunk("reFrame", ns)
end

local function fire(event, ...)
	for _, f in ipairs(allFrames) do
		if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end

local passed, failed = 0, 0
local function check(cond, label)
	if cond then passed = passed + 1 print("PASS " .. label) else failed = failed + 1 print("FAIL " .. label) end
end

-- 1. load
fire("ADDON_LOADED", "reFrame")
fire("PLAYER_LOGIN")
check(reFrame == ns and ns.db ~= nil, "addon loads and DB initialised with defaults")
check(ns.db.overlay == "thirds" and #ns.db.log == 0, "default overlay thirds, empty log")
check(registered == "reFrame", "options panel registered with Settings API")
check(_G.reFrameQuickButton and not _G.reFrameQuickButton.shown, "quick-shot button created, hidden by default (showQuickButton = false)")
check(SlashCmdList.REFRAME ~= nil and SLASH_REFRAME1 == "/rf", "/rf registered")

-- 2. photo mode
SlashCmdList.REFRAME("")
check(ns.photoActive and not UIParent.shown, "photo mode hides UIParent")
check(cvars.cameraDistanceMaxZoomFactor == "2.6" and cvars.cameraSmoothStyle == "0", "max zoom + steady camera cvars applied")
check(ns.db.restore.cameraDistanceMaxZoomFactor == "1.9", "original cvar remembered in SavedVariables")
check(_G.reFrameOverlay.shown and _G.reFrameHUD.shown, "overlay and HUD shown")
check(_G.reFrameKeyCatcher and _G.reFrameKeyCatcher.shown, "Esc key catcher active")

-- 3. combat exit
fire("PLAYER_REGEN_DISABLED")
check(not ns.photoActive and UIParent.shown, "entering combat exits photo mode and shows UI")
check(cvars.cameraDistanceMaxZoomFactor == "1.9" and cvars.cameraSmoothStyle == "4", "cvars restored on combat")
check(next(ns.db.restore) == nil, "restore table emptied")
inCombat = true
SlashCmdList.REFRAME("")
check(not ns.photoActive and UIParent.shown, "photo mode refused in combat")
check(not ns:DoPose("WAVE"), "emote poses refused in combat")
inCombat = false

-- 4. quick shot with guides hidden at capture
SlashCmdList.REFRAME("on")
ns.db.overlay = "cinema"
ns.Overlay:Redraw()
SlashCmdList.REFRAME("note Moonlit Dolanaar")
SlashCmdList.REFRAME("shot")
advance(0.1)
check(count("Screenshot") == 1, "Screenshot() called")
check(overlayGuidesShownAtCapture and overlayGuidesShownAtCapture[1] == false and overlayGuidesShownAtCapture[2] == true,
	"guides hidden but cinema bars kept at capture")
check(not _G.reFrameHUD.shown, "HUD hidden during capture")
fire("SCREENSHOT_SUCCEEDED")
check(_G.reFrameHUD.shown, "HUD restored after SCREENSHOT_SUCCEEDED")
local e = ns.db.log[1]
check(e and e.zone == "Teldrassil" and e.subzone == "Dolanaar" and e.x == 56.1 and e.y == 52.3, "log entry has zone/subzone/coords")
check(e and e.serverTime == "18:15" and e.phase == "golden hour (evening)", "log entry has server time + phase")
check(e and e.note == "Moonlit Dolanaar" and ns.db.pendingNote == false, "note attached once then cleared")
check(e and e.overlay == "cinema" and e.photoMode == true and e.char == "Reyneese", "log entry has overlay/photoMode/char")

-- 5. countdown
SlashCmdList.REFRAME("timer 3")
SlashCmdList.REFRAME("shot")
advance(2)
check(count("Screenshot") == 1, "no capture before countdown ends")
advance(1.2)
check(count("Screenshot") == 2, "capture after 3s countdown")
fire("SCREENSHOT_SUCCEEDED")
SlashCmdList.REFRAME("timer 0")

-- 6. burst
local before = #ns.db.log
SlashCmdList.REFRAME("burst 3")
for _ = 1, 3 do advance(0.1) fire("SCREENSHOT_SUCCEEDED") advance(1) end
check(#ns.db.log == before + 3 and ns.db.log[#ns.db.log].burst == "3/3", "burst of 3 logged")

-- 7. pose + shoot
SlashCmdList.REFRAME("pose kneel")
check(calls[#calls][1] == "PerformEmote" and calls[#calls][2] == "KNEEL", "PerformEmote('KNEEL') called")
advance(1.5)
fire("SCREENSHOT_SUCCEEDED")
check(ns.db.log[#ns.db.log].emote == "KNEEL", "pose shot logged with emote")

-- 8. failed screenshot restores guides
SlashCmdList.REFRAME("shot")
advance(0.1)
fire("SCREENSHOT_FAILED")
check(not ns:IsCapturing() and _G.reFrameHUD.shown, "failed capture restores HUD")
-- safety timeout
SlashCmdList.REFRAME("shot")
advance(5)
check(not ns:IsCapturing(), "capture times out safely when client never answers")

-- 9. overlays all render
local okAll = true
for _, m in ipairs(ns.OVERLAYS) do
	ns.db.overlay = m
	local ok, err = pcall(ns.Overlay.Redraw, ns.Overlay)
	if not ok then okAll = false print(m, err) end
end
check(okAll, "all overlay modes render")
local x, y, w, h = ns.FitAspect(1920, 1080, 4 / 5)
check(math.abs(w - 864) < 0.01 and h == 1080 and math.abs(x - 528) < 0.01 and y == 0, "4:5 frame geometry")
check(math.abs(ns.LetterboxHeight(1920, 1080, 2.39) - (1080 - 1920 / 2.39) / 2) < 1e-9, "2.39 letterbox geometry")
ns.db.overlay = "thirds"
SlashCmdList.REFRAME("grid next")
check(ns.db.overlay == "phi", "grid cycles thirds -> phi")

-- 10. camera
SlashCmdList.REFRAME("fov 40")
check(cvars.cameraFov == "50", "FOV clamped to client minimum")
SlashCmdList.REFRAME("save 2")
check(calls[#calls - 0][1] ~= nil and ns.db.presets[2] ~= nil, "preset 2 saved")
SlashCmdList.REFRAME("load 2")
check(calls[#calls][1] == "SetView" and calls[#calls][2] == 4, "preset 2 loads SetView(4)")
SlashCmdList.REFRAME("actioncam on")
check(cvars.test_cameraOverShoulder == "1.2" and cvars.CameraKeepCharacterCentered == "0", "ActionCam offsets applied")
SlashCmdList.REFRAME("pan")
check(ns.panning, "slow pan started")

-- 11. logout restores everything
fire("PLAYER_LOGOUT")
check(cvars.cameraFov == "90" and cvars.test_cameraOverShoulder == "0" and cvars.cameraDistanceMaxZoomFactor == "1.9", "logout restores all cvars")

-- 12. crash recovery on next login
ns.db.restore.cameraDistanceMaxZoomFactor = "1.9"
cvars.cameraDistanceMaxZoomFactor = "2.6"
ns.db.photoActive = true
fire("PLAYER_LOGIN")
check(cvars.cameraDistanceMaxZoomFactor == "1.9" and ns.db.photoActive == false, "leftover cvars restored on login")

-- 13. native PrintScreen logged
local n0 = #ns.db.log
fire("SCREENSHOT_SUCCEEDED")
check(#ns.db.log == n0 + 1 and ns.db.log[#ns.db.log].source == "native", "native screenshot logged")

-- 14. every slash command runs
local cmds = { "help", "tip", "log 3", "poses", "emote wave", "hud", "hud", "button", "button", "options", "zoom", "reset",
	"timer", "grid prev", "grid square", "fov", "fov +", "fov reset", "shoulder 2", "actioncam off", "note", "bogus" }
local okCmds = true
for _, c in ipairs(cmds) do
	local ok, err = pcall(SlashCmdList.REFRAME, c)
	if not ok then okCmds = false print("cmd", c, err) end
end
check(okCmds, "all slash commands run without error")
check(UIParent.shown and next(ns.db.restore) == nil, "after /rf reset UI shown and no cvars pending")

-- 15. minimap button + radial
local mb = _G.reFrameMinimapButton
check(mb ~= nil and mb.shown and mb.parent == Minimap, "minimap button created on the minimap")
check(ns.db.minimap.angle == 225 and mb.point[2] == Minimap, "default angle 225 and anchored to minimap")
local function near(a, b) return math.abs(a - b) < 1e-6 end
check(near(ns.MinimapAngle(600, 400, 500, 400), 0) and near(ns.MinimapAngle(500, 500, 500, 400), 90)
	and near(ns.MinimapAngle(400, 400, 500, 400), 180) and near(ns.MinimapAngle(500, 300, 500, 400), 270),
	"angle math: right 0, top 90, left 180, bottom 270")
local ox, oy = ns.MinimapOffset(225, 75)
check(near(ox, -75 / math.sqrt(2)) and near(oy, -75 / math.sqrt(2)), "offset math for 225 degrees")
-- drag: cursor up-right of the minimap center (500,400)
cursorX, cursorY = 600, 500
mb.scripts.OnDragStart(mb)
check(mb.scripts.OnUpdate ~= nil, "drag installs OnUpdate")
mb.scripts.OnUpdate(mb)
mb.scripts.OnDragStop(mb)
check(near(ns.db.minimap.angle, 45) and mb.scripts.OnUpdate == nil, "drag saves angle 45 to reFrameDB")
check(near(mb.point[4], 75 * math.cos(math.rad(45))) and near(mb.point[5], 75 * math.sin(math.rad(45))), "button moved to edge at radius 75")
-- open / close
mb.scripts.OnClick(mb, "LeftButton")
local rad = _G.reFrameRadial
check(ns:IsRadialOpen() and #rad.buttons == 6 and rad.buttons[1].key == "picture", "left click opens 6-button ring, Take Picture first")
check(rad.point[2] == mb, "ring centered on the minimap button")
mb.scripts.OnClick(mb, "LeftButton")
check(not ns:IsRadialOpen(), "second click closes ring")
local esc = false
for _, n in ipairs(UISpecialFrames) do if n == "reFrameRadial" then esc = true end end
check(esc, "ring registered in UISpecialFrames (Esc closes)")
ns:OpenRadial()
mb.mouseOver = true fire("GLOBAL_MOUSE_DOWN")
check(ns:IsRadialOpen(), "click on the icon itself doesn't count as outside")
mb.mouseOver = false fire("GLOBAL_MOUSE_DOWN")
check(not ns:IsRadialOpen(), "outside click closes ring")
-- tooltip handlers
local okTip = pcall(rad.buttons[3].scripts.OnEnter, rad.buttons[3]) and pcall(rad.buttons[5].scripts.OnEnter, rad.buttons[5])
check(okTip, "radial tooltips render")
-- Take Picture
local shotsBefore, logBefore = count("Screenshot"), #ns.db.log
ns:OpenRadial()
rad.buttons[1].scripts.OnClick(rad.buttons[1], "LeftButton")
check(not ns:IsRadialOpen(), "action closes ring")
check(not mb.shown, "minimap button hidden at capture")
advance(0.1)
check(count("Screenshot") == shotsBefore + 1, "Take Picture triggers Screenshot()")
fire("SCREENSHOT_SUCCEEDED")
check(#ns.db.log == logBefore + 1 and ns.db.log[#ns.db.log].source == "minimap" and mb.shown, "Take Picture logged (source=minimap), button restored")
-- Timer shot
ns.db.countdown = 0
ns:OpenRadial()
rad.buttons[5].scripts.OnClick(rad.buttons[5], "LeftButton")
advance(2.5)
check(count("Screenshot") == shotsBefore + 1, "timer shot waits for countdown")
advance(1)
check(count("Screenshot") == shotsBefore + 2, "timer shot captures after 3s")
fire("SCREENSHOT_SUCCEEDED")
-- grid / photo mode actions
local g0 = ns.db.overlay
ns:OpenRadial() rad.buttons[3].scripts.OnClick(rad.buttons[3])
check(ns.db.overlay ~= g0, "Cycle Grid action")
ns:OpenRadial() rad.buttons[2].scripts.OnClick(rad.buttons[2])
check(ns.photoActive and not UIParent.shown, "Photo Mode action enters photo mode")
-- keybind in photo mode (minimap hidden with UIParent -> opens at cursor)
UIParent.shown = false
check(ns:ToggleRadial() and rad.point[2] == WorldFrame, "keybind opens ring at cursor when minimap is hidden")
fire("PLAYER_REGEN_DISABLED")
check(not ns:IsRadialOpen() and not ns.photoActive, "combat start closes ring and exits photo mode")
inCombat = true
check(not ns:OpenRadial() and not ns:IsRadialOpen(), "ring refused in combat")
mb.scripts.OnClick(mb, "LeftButton")
check(not ns:IsRadialOpen(), "minimap click refused in combat")
inCombat = false
-- slash show/hide
SlashCmdList.REFRAME("minimap")
check(not mb.shown and ns.db.minimap.hide == true, "/rf minimap hides")
SlashCmdList.REFRAME("minimap show")
check(mb.shown and ns.db.minimap.hide == false, "/rf minimap show")
SlashCmdList.REFRAME("menu")
check(ns:IsRadialOpen(), "/rf menu opens ring")
SlashCmdList.REFRAME("menu")
local bx = io.open("reFrame/Bindings.xml"):read("*a")
check(bx:find('name="REFRAME_RADIAL"', 1, true) and BINDING_NAME_REFRAME_RADIAL ~= nil, "radial keybind declared")

-- 16. ring labels: visible, short, radially outward, no overlaps
do
	ns:CloseRadial()
	ns:ToggleRadial()
	local rad = _G.reFrameRadial
	local allLabels, outward = true, true
	for _, b in ipairs(rad.buttons) do
		local t = b.label and b.label:GetText()
		if not (type(t) == "string" and #t > 0 and #t <= 6) then allLabels = false end
	end
	check(allLabels, "every ring button has a short visible label")
	local p1, x1, y1 = ns.RadialLabelPlacement(90, 46)
	check(p1 == "BOTTOM" and math.abs(x1) < 0.01 and math.abs(y1 - 65) < 0.01, "top label sits above its icon")
	local p2 = ns.RadialLabelPlacement(-90, 46)
	check(p2 == "TOP", "bottom label hangs below its icon")
	local p3 = ns.RadialLabelPlacement(30, 46)
	local p4 = ns.RadialLabelPlacement(150, 46)
	local p5 = ns.RadialLabelPlacement(-150, 46)
	check(p3 == "LEFT" and p4 == "RIGHT" and p5 == "RIGHT", "side labels grow away from the ring")
	for i = 0, 5 do
		local a = 90 - i * 60
		local _, lx, ly = ns.RadialLabelPlacement(a, 46)
		local ix, iy = ns.MinimapOffset(a, 46)
		if (lx * lx + ly * ly) <= (ix * ix + iy * iy) then outward = false end
	end
	check(outward, "labels placed further from the centre than their icons")
	ns:CloseRadial()
end

-- 17. poses audit: tokens unique, all gestures, TRAIN reachable, palette fits
do
	local seen, dup, gest = {}, false, true
	for _, p in ipairs(ns.POSES) do
		if seen[p.token] then dup = true end
		seen[p.token] = true
		if not p.gesture then gest = false end
	end
	check(not dup and gest, "pose tokens unique and all flagged body-gesture")
	check(#ns.POSES == 43, "43 poses after the emote audit")
	check(seen.TRAIN and seen.NOD and seen.LAYDOWN and seen.READ and not seen.THREATEN and not seen.YES,
		"TRAIN/NOD/LAYDOWN/READ present; THREATEN (no anim) and YES (alias of NOD) absent")
	check(ns:FindPose("train") and ns:FindPose("laydown"), "/rf pose train and /rf pose laydown resolve")
	ns:TogglePosePalette()
	local pal = _G.reFramePoses
	local w, h = pal.w or (pal.GetWidth and pal:GetWidth()), pal.h or (pal.GetHeight and pal:GetHeight())
	check(pal and pal.shown and w and h and w <= 600 and h <= 240, "pose palette fits (<=600x240) with all poses")
	ns:TogglePosePalette()
	local okTrain = pcall(SlashCmdList.REFRAME, "emote train")
	check(okTrain, "/rf emote train runs")
end

-- 18. clipboard hint: once per session, opt-out
do
	ns.clipHintShown = false
	ns.db.clipboardHint = true
	check(ns:MaybeClipboardHint() == true, "clipboard hint shown on first capture")
	check(ns:MaybeClipboardHint() == false, "clipboard hint not repeated in the same session")
	SlashCmdList.REFRAME("clip hint off")
	ns.clipHintShown = false
	check(ns.db.clipboardHint == false and ns:MaybeClipboardHint() == false, "/rf clip hint off silences it")
	SlashCmdList.REFRAME("clip hint on")
	check(ns.db.clipboardHint == true, "/rf clip hint on re-enables it")
	SlashCmdList.REFRAME("clip")
end

-- 19. HUD layout: wider panel, icon shoot button, non-overlapping Pan/Offset
do
	SlashCmdList.REFRAME("on")
	local h = _G.reFrameHUD
	check(h and h:GetWidth() >= 400, "HUD panel is wider (>=400px)")
	local shotBtn = h and h.buttons and h.buttons.shot
	check(shotBtn and shotBtn.icon ~= nil and shotBtn:GetText() == "", "Shoot button uses an icon instead of text")
	local panBtn = h and h.buttons and h.buttons.pan
	local acBtn = h and h.buttons and h.buttons.ac
	check(panBtn and acBtn and (panBtn.point[4] + panBtn:GetWidth()) < acBtn.point[4], "Pan and Offset buttons do not overlap")
	local shotsBefore = count("Screenshot")
	shotBtn.scripts.OnClick(shotBtn, "LeftButton")
	advance(0.1)
	check(count("Screenshot") == shotsBefore + 1, "HUD icon Shoot button captures screenshot")
	fire("SCREENSHOT_SUCCEEDED")
	local gridBtn = h and h.buttons and h.buttons.grid
	gridBtn.scripts.OnClick(gridBtn, "LeftButton")
	check(h.gridTip and type(h.gridTip:GetText()) == "string" and h.gridTip:GetText():find("Tip:", 1, true) == 1,
		"HUD shows photography tip for selected grid")
	-- 20. capture timestamp option
	SlashCmdList.REFRAME("stamp on")
	check(ns.db.timestampInShot == true, "/rf stamp on enables capture timestamp")
	SlashCmdList.REFRAME("shot")
	advance(0.1)
	check(_G.reFrameStamp and _G.reFrameStamp.shown and _G.reFrameStamp.text:GetText():match("^%d%d%d%d%-%d%d%-%d%d"),
		"timestamp stamp shown during capture with date/time/timezone")
	fire("SCREENSHOT_SUCCEEDED")
	check(not _G.reFrameStamp.shown, "timestamp stamp hidden after capture completes")
	SlashCmdList.REFRAME("stamp off")
	check(ns.db.timestampInShot == false, "/rf stamp off disables capture timestamp")
	-- 21. Warcraft-font logo watermark option
	SlashCmdList.REFRAME("wm text reyneese.com")
	SlashCmdList.REFRAME("wm font frizqt")
	SlashCmdList.REFRAME("wm size 36")
	check(ns.db.watermarkInShot == true and ns.db.watermarkText == "reyneese.com"
		and ns.db.watermarkFont == "frizqt" and ns.db.watermarkSize == 36,
		"/rf wm configures logo text, Warcraft font, and font size")
	SlashCmdList.REFRAME("shot")
	advance(0.1)
	check(_G.reFrameWatermark and _G.reFrameWatermark.shown and _G.reFrameWatermark.text:GetText() == "reyneese.com",
		"logo watermark shown during capture")
	fire("SCREENSHOT_SUCCEEDED")
	check(not _G.reFrameWatermark.shown, "logo watermark hidden after capture completes")
	SlashCmdList.REFRAME("wm off")
	SlashCmdList.REFRAME("off")
end

print(("\n%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
