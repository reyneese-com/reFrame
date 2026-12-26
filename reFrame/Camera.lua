-- Camera controls: orbit, pitch, zoom, slow pan, FOV, presets, ActionCam-style offsets.
local _, ns = ...

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	local ok = pcall(fn, ...)
	return ok
end

local MOVES = {
	left = { "MoveViewLeftStart", "MoveViewLeftStop", "orbitSpeed" },
	right = { "MoveViewRightStart", "MoveViewRightStop", "orbitSpeed" },
	up = { "MoveViewUpStart", "MoveViewUpStop", "pitchSpeed" },
	down = { "MoveViewDownStart", "MoveViewDownStop", "pitchSpeed" },
	["in"] = { "MoveViewInStart", "MoveViewInStop", "zoomSpeed" },
	out = { "MoveViewOutStart", "MoveViewOutStop", "zoomSpeed" },
}

function ns:Move(dir, down)
	local m = MOVES[dir]
	if not m then return false end
	if down then
		if ns.panning then ns:TogglePan() end
		return call(_G[m[1]], ns.db[m[3]] or 0.25)
	end
	return call(_G[m[2]])
end

function ns:Orbit(dir, down) return ns:Move(dir == "left" and "left" or "right", down) end
function ns:Pitch(dir, down) return ns:Move(dir == "up" and "up" or "down", down) end
function ns:Zoom(dir, down) return ns:Move(dir == "in" and "in" or "out", down) end

function ns:StopAllMovement()
	for dir in pairs(MOVES) do
		call(_G[MOVES[dir][2]])
		end
	ns.panning = false
end

-- Slow cinematic pan: a very slow continuous orbit. Toggle on/off.
function ns:TogglePan(dirOverride)
	if ns.panning then
		call(MoveViewRightStop)
		call(MoveViewLeftStop)
		ns.panning = false
		ns.Print("slow pan stopped.")
	else
		local dir = dirOverride or ns.db.panDir or "right"
		local fn = dir == "left" and MoveViewLeftStart or MoveViewRightStart
		if call(fn, ns.db.panSpeed or 0.04) then
			ns.panning = true
			ns.Print("slow pan " .. dir .. " (speed " .. tostring(ns.db.panSpeed) .. "). Press again to stop.")
		end
	end
	if ns.UpdateHUD then ns:UpdateHUD() end
	return ns.panning
end

-- Max zoom-out ------------------------------------------------------------

ns.MAX_ZOOM_FACTOR = 2.6

function ns:ApplyMaxZoom()
	if ns.TouchCV("cameraDistanceMaxZoomFactor", ns.MAX_ZOOM_FACTOR) then
		ns.After(0.1, function() call(CameraZoomOut, 50) end)
		return true
	end
	return false
end

-- Field of view ---------------------------------------------------------------

function ns:FOVRange()
	local def, lo, hi = 90, 50, 90
	if GetCameraFOVDefaults then
		local ok, d, mn, mx = pcall(GetCameraFOVDefaults)
		if ok and type(d) == "number" then def, lo, hi = d, mn or lo, mx or hi end
	end
	return def, lo, hi
end

function ns:GetFOV()
	return tonumber(ns.GetCV("cameraFov"))
end

function ns:SetFOV(value)
	if not ns.HasCV("cameraFov") then
		ns.Print("this client has no field-of-view setting.")
		return false
	end
	local def, lo, hi = ns:FOVRange()
	if value == "reset" then
		ns.RestoreCV("cameraFov")
		ns.SetCV("cameraFov", def)
		ns.Print("FOV reset to " .. def .. ".")
		return true
	end
	value = tonumber(value)
	if not value then return false end
	if value < lo then value = lo end
	if value > hi then value = hi end
	local ok = ns.TouchCV("cameraFov", value)
	if ok then ns.Print(("FOV %d (range %d-%d)."):format(value, lo, hi)) end
	return ok
end

function ns:FOVStep(delta)
	local cur = ns:GetFOV()
	if not cur then
		ns.Print("this client has no field-of-view setting.")
		return false
	end
	return ns:SetFOV(cur + delta)
end

-- Presets: saved camera views 3/4/5 (view 1 is first person, 2 is the normal view) --

function ns:SavePreset(i)
	i = tonumber(i)
	if not i or i < 1 or i > 3 then ns.Print("preset must be 1, 2 or 3.") return false end
	if not call(SaveView, i + 2) then ns.Print("SaveView is not available.") return false end
	ns.db.presets[i] = { t = time(), zone = ns.Clean(GetRealZoneText and GetRealZoneText()) or "?" }
	ns.Print(("camera preset %d saved."):format(i))
	return true
end

function ns:LoadPreset(i)
	i = tonumber(i)
	if not i or i < 1 or i > 3 then ns.Print("preset must be 1, 2 or 3.") return false end
	if not ns.db.presets[i] then ns.Print(("preset %d is empty. Save it with /rf save %d."):format(i, i)) return false end
	ns:StopAllMovement()
	return call(SetView, i + 2)
end

-- ActionCam-style offsets (experimental test_camera* cvars) -------------------

local ACTION_CVARS = { "test_cameraOverShoulder", "test_cameraDynamicPitch", "CameraKeepCharacterCentered", "CameraReduceUnexpectedMovement" }

function ns:ApplyActionCam(on)
	if on then
		if not ns.HasCV("test_cameraOverShoulder") then
			ns.Print("ActionCam cvars are not available in this client.")
			return false
		end
		ns.TouchCV("CameraKeepCharacterCentered", "0")
		ns.TouchCV("CameraReduceUnexpectedMovement", "0")
		ns.TouchCV("test_cameraOverShoulder", ns.db.shoulder or 1.2)
		if ns.db.dynamicPitch then ns.TouchCV("test_cameraDynamicPitch", "1") end
		return true
	end
	for _, name in ipairs(ACTION_CVARS) do ns.RestoreCV(name) end
	return true
end

function ns:SetShoulder(v)
	v = tonumber(v)
	if not v then return false end
	if v < -5 then v = -5 end
	if v > 5 then v = 5 end
	ns.db.shoulder = v
	if ns.photoActive and ns.db.actionCam then ns.TouchCV("test_cameraOverShoulder", v) end
	ns.Print("shoulder offset " .. v .. (ns.db.actionCam and "" or " (turn on with /rf actioncam on)"))
	return true
end
