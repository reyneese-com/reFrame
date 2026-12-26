-- Capture pipeline: hide guides/HUD -> Screenshot() -> restore on SCREENSHOT_SUCCEEDED/FAILED -> log.
local _, ns = ...

local pending          -- meta of the capture in flight
local pendingToken = 0
local countdownTicker
ns.burstActive = false

-- Server-time day phase used for the shot log and lighting tips.
function ns.DayPhase(h, m)
	if type(h) ~= "number" then return "unknown" end
	local t = h + (m or 0) / 60
	if t >= 5 and t < 6 then return "blue hour (dawn)" end
	if t >= 6 and t < 8 then return "golden hour (morning)" end
	if t >= 8 and t < 17 then return "day" end
	if t >= 17 and t < 19.5 then return "golden hour (evening)" end
	if t >= 19.5 and t < 21 then return "blue hour (dusk)" end
	return "night"
end

local function playerCoords()
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
	local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
	mapID = ok and ns.Clean(mapID) or nil
	if not mapID then return nil end
	local ok2, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
	if not ok2 or not pos or not pos.GetXY then return mapID end
	local x, y = pos:GetXY()
	x, y = ns.Clean(x), ns.Clean(y)
	if type(x) ~= "number" or type(y) ~= "number" then return mapID end
	return mapID, math.floor(x * 1000 + 0.5) / 10, math.floor(y * 1000 + 0.5) / 10
end

local function safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if not ok then return nil end
	return ns.Clean(a), ns.Clean(b), ns.Clean(c)
end

-- Local date, time and timezone string for screenshot imprinting and logs.
function ns.FormatCaptureTimestamp(ts)
	local stamp = date("%Y-%m-%d  %H:%M:%S", ts)
	local okOff, rawOff = pcall(date, "%z", ts)
	local okTz, rawTz = pcall(date, "%Z", ts)
	local off = (okOff and type(rawOff) == "string") and rawOff or ""
	local tz = (okTz and type(rawTz) == "string") and rawTz or ""
	local utcOff = ""
	local sign, hh, mm = off:match("^([+-])(%d%d)(%d%d)$")
	if sign then
		utcOff = ("UTC%s%s:%s"):format(sign, hh, mm)
	elseif off ~= "" then
		utcOff = off
	end
	local tzPart = ""
	if tz ~= "" and tz:match("^[A-Za-z][A-Za-z0-9/_-]*$") then
		tzPart = utcOff ~= "" and ("%s (%s)"):format(tz, utcOff) or tz
	else
		tzPart = utcOff ~= "" and utcOff or tz
	end
	return tzPart ~= "" and (stamp .. "  " .. tzPart) or stamp
end

function ns:BuildShotEntry(meta)
	meta = meta or {}
	local e = {}
	e.t = time()
	e.date = date("%Y-%m-%d %H:%M:%S", e.t)
	e.timestamp = ns.FormatCaptureTimestamp(e.t)
	if ns.db and ns.db.timestampInShot then e.stamped = true end
	if ns.db and ns.db.watermarkInShot and ns.db.watermarkText and ns.db.watermarkText ~= "" then
		e.watermark = ns.db.watermarkText
	end
	e.zone = safe(GetRealZoneText) or safe(GetZoneText)
	local sub = safe(GetSubZoneText)
	if sub and sub ~= "" then e.subzone = sub end
	local mapID, x, y = playerCoords()
	e.mapID, e.x, e.y = mapID, x, y
	local h, m = safe(GetGameTime)
	if type(h) == "number" then
		e.serverTime = ("%02d:%02d"):format(h, m or 0)
		e.phase = ns.DayPhase(h, m)
	end
	e.char = safe(UnitName, "player")
	e.realm = safe(GetRealmName)
	e.race = safe(UnitRace, "player")
	e.class = safe(UnitClass, "player")
	e.level = safe(UnitLevel, "player")
	local _, instanceType = safe(IsInInstance)
	if instanceType and instanceType ~= "none" then e.instance = instanceType end
	e.indoors = safe(IsIndoors) and true or nil
	e.overlay = ns.db.overlay
	e.photoMode = ns.photoActive and true or false
	e.fov = tonumber(ns.GetCV("cameraFov"))
	e.emote = meta.emote
	e.source = meta.source or "key"
	e.burst = meta.burst
	if ns.db.pendingNote then
		e.note = ns.db.pendingNote
		if not meta.keepNote then ns.db.pendingNote = false end
	end
	return e
end

function ns:LogShot(meta)
	local e = ns:BuildShotEntry(meta)
	local log = ns.db.log
	log[#log + 1] = e
	while #log > (ns.db.logMax or 500) do table.remove(log, 1) end
	ns.lastShot = e
	return e
end

local function setCaptureVisuals(capturing)
	ns.Overlay:SetCapturing(capturing)
	if ns.SetUICaptureHidden then ns:SetUICaptureHidden(capturing) end
end

-- Addons can't touch the OS clipboard, and can't tell whether the companion is running,
-- so remind once per session (opt out with /rf clip hint off or in Options).
function ns:MaybeClipboardHint()
	if ns.clipHintShown or not (ns.db and ns.db.clipboardHint) then return false end
	ns.clipHintShown = true
	ns.Print("tip: to get shots on your clipboard automatically, keep |cffffd200reframe-companion watch --clipboard|r running on your Mac (/rf clip for details).")
	return true
end

local function finish(ok)
	if not pending then return end
	local meta = pending
	pending = nil
	setCaptureVisuals(false)
	if ok then
		local e = ns:LogShot(meta)
		if meta.verbose ~= false then
			local where = e.subzone and (e.subzone .. ", " .. tostring(e.zone)) or tostring(e.zone)
			ns.Print(("shot saved - %s%s"):format(where, e.emote and (" [" .. e.emote:lower() .. "]") or ""))
		end
		ns:MaybeClipboardHint()
	else
		ns.Print("screenshot failed.")
	end
	if meta.onDone then meta.onDone(ok) end
end

function ns:IsCapturing() return pending ~= nil end

-- Take one screenshot with the overlay guides and HUD hidden for that frame.
function ns:Capture(meta)
	if pending then return false end
	pending = meta or {}
	pendingToken = pendingToken + 1
	local token = pendingToken
	setCaptureVisuals(true)
	-- Give the renderer a couple of frames to drop the hidden widgets before capturing.
	ns.After(0.06, function()
		if pendingToken ~= token or not pending then return end
		local ok = pcall(Screenshot)
		if not ok then finish(false) end
	end)
	-- Safety net: never leave guides hidden if the client never reports back.
	ns.After(4, function()
		if pendingToken == token and pending then finish(false) end
	end)
	return true
end

ns.On("SCREENSHOT_SUCCEEDED", function()
	if pending then
		finish(true)
	elseif ns.db then
		-- Native Print Screen shot: log it too so the companion can caption it.
		ns:LogShot({ source = "native" })
	end
end)

ns.On("SCREENSHOT_FAILED", function()
	finish(false)
end)

-- Countdown -------------------------------------------------------------------

function ns:CancelCountdown()
	if countdownTicker then
		countdownTicker:Cancel()
		countdownTicker = nil
	end
	ns.burstActive = false
	if ns.ShowCountdown then ns:ShowCountdown(nil) end
end

function ns:WithCountdown(seconds, fn)
	seconds = tonumber(seconds) or 0
	if seconds <= 0 or not (C_Timer and C_Timer.NewTicker) then
		fn()
		return
	end
	ns:CancelCountdown()
	local remaining = seconds
	if ns.ShowCountdown then ns:ShowCountdown(remaining) end
	countdownTicker = C_Timer.NewTicker(1, function()
		remaining = remaining - 1
		if remaining <= 0 then
			if countdownTicker then countdownTicker:Cancel() end
			countdownTicker = nil
			if ns.ShowCountdown then ns:ShowCountdown(nil) end
			fn()
		elseif ns.ShowCountdown then
			ns:ShowCountdown(remaining)
		end
	end, seconds)
end

function ns:CycleCountdown()
	local order = { [0] = 3, [3] = 5, [5] = 10, [10] = 0 }
	ns.db.countdown = order[ns.db.countdown or 0] or 0
	ns.Print(ns.db.countdown > 0 and ("countdown " .. ns.db.countdown .. "s") or "countdown off")
	if ns.UpdateHUD then ns:UpdateHUD() end
end

-- Public shot actions ---------------------------------------------------------

function ns:QuickShot(meta)
	if pending or countdownTicker then return false end
	meta = meta or { source = "quick" }
	ns:WithCountdown(ns.db.countdown, function() ns:Capture(meta) end)
	return true
end

function ns:Burst(count, meta)
	if pending or countdownTicker or ns.burstActive then return false end
	count = tonumber(count) or ns.db.burstCount or 3
	local base = meta or { source = "burst" }
	local function shoot(i)
		if not ns.burstActive then return end
		local m = {}
		for k, v in pairs(base) do m[k] = v end
		m.burst = i .. "/" .. count
		m.keepNote = i < count
		m.verbose = (i == count)
		m.onDone = function()
			if i < count then
				ns.After(ns.db.burstInterval or 0.7, function() shoot(i + 1) end)
			else
				ns.burstActive = false
			end
		end
		if not ns:Capture(m) then ns.burstActive = false end
	end
	ns:WithCountdown(ns.db.countdown, function()
		ns.burstActive = true
		shoot(1)
	end)
	return true
end
