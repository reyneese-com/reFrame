-- reFrame: photo mode for WoW Forever (Interface 16001)
local ADDON, ns = ...
reFrame = ns
ns.name = ADDON or "reFrame"
ns.version = "0.3.0"

BINDING_HEADER_REFRAME = "reFrame (photo mode)"
BINDING_NAME_REFRAME_TOGGLE = "Toggle photo mode"
BINDING_NAME_REFRAME_SHOT = "Quick shot (uses timer if set)"
BINDING_NAME_REFRAME_BURST = "Burst shot"
BINDING_NAME_REFRAME_TIMER = "Cycle countdown (off/3s/5s)"
BINDING_NAME_REFRAME_GRID = "Cycle composition overlay"
BINDING_NAME_REFRAME_HUD = "Show/hide photo HUD"
BINDING_NAME_REFRAME_POSES = "Show/hide pose palette"
BINDING_NAME_REFRAME_RADIAL = "Open/close action ring"
BINDING_NAME_REFRAME_ORBIT_LEFT = "Orbit camera left (hold)"
BINDING_NAME_REFRAME_ORBIT_RIGHT = "Orbit camera right (hold)"
BINDING_NAME_REFRAME_PITCH_UP = "Pitch camera up (hold)"
BINDING_NAME_REFRAME_PITCH_DOWN = "Pitch camera down (hold)"
BINDING_NAME_REFRAME_ZOOM_IN = "Zoom in (hold)"
BINDING_NAME_REFRAME_ZOOM_OUT = "Zoom out (hold)"
BINDING_NAME_REFRAME_PAN = "Toggle slow cinematic pan"
BINDING_NAME_REFRAME_FOV_UP = "Field of view +5"
BINDING_NAME_REFRAME_FOV_DOWN = "Field of view -5"
BINDING_NAME_REFRAME_PRESET1_LOAD = "Load camera preset 1"
BINDING_NAME_REFRAME_PRESET2_LOAD = "Load camera preset 2"
BINDING_NAME_REFRAME_PRESET3_LOAD = "Load camera preset 3"

ns.defaults = {
	schema = 1,
	overlay = "thirds",
	overlayAlpha = 0.55,
	hideGuidesOnCapture = true,
	keepBarsInShot = true,
	hideHudOnCapture = true,
	timestampInShot = false,
	watermarkInShot = false,
	watermarkText = "reyneese.com",
	watermarkFont = "morpheus",
	watermarkSize = 24,
	watermarkAlpha = 0.85,
	countdown = 0,
	burstCount = 3,
	burstInterval = 0.7,
	poseDelay = 1.2,
	panSpeed = 0.04,
	orbitSpeed = 0.25,
	pitchSpeed = 0.25,
	zoomSpeed = 0.5,
	maxZoom = true,
	steadyCamera = true,
	actionCam = false,
	shoulder = 1.2,
	dynamicPitch = true,
	showQuickButton = false,
	showHud = true,
	escExits = true,
	clipboardHint = true,
	minimap = { hide = false, angle = 225 },
	quickButtonPos = false,
	hudPos = false,
	presets = {},
	restore = {},
	photoActive = false,
	tipIndex = 0,
	log = {},
	logMax = 500,
	pendingNote = false,
}

-- helpers ---------------------------------------------------------------

function ns.Print(msg)
	local frame = DEFAULT_CHAT_FRAME
	if frame and frame.AddMessage then
		frame:AddMessage("|cff7fd4ffreFrame|r: " .. tostring(msg))
	end
end

function ns.Wipe(t)
	if wipe then return wipe(t) end
	for k in pairs(t) do t[k] = nil end
	return t
end

-- Returns nil for Midnight/Forever "secret" values so we never compare or store them.
function ns.Clean(v)
	if v ~= nil and issecretvalue and issecretvalue(v) then return nil end
	return v
end

function ns.After(sec, fn)
	if C_Timer and C_Timer.After then
		C_Timer.After(sec, fn)
		return true
	end
	return false
end

function ns.InCombat()
	return InCombatLockdown and InCombatLockdown() or false
end

local function copyDefaults(src, dst)
	for k, v in pairs(src) do
		if dst[k] == nil then
			if type(v) == "table" then
				dst[k] = copyDefaults(v, {})
			else
				dst[k] = v
			end
		end
	end
	return dst
end
ns.CopyDefaults = copyDefaults

-- CVars -----------------------------------------------------------------

function ns.GetCV(name)
	local ok, v
	if C_CVar and C_CVar.GetCVar then
		ok, v = pcall(C_CVar.GetCVar, name)
	elseif GetCVar then
		ok, v = pcall(GetCVar, name)
	end
	if ok then return v end
	return nil
end

function ns.HasCV(name)
	return ns.GetCV(name) ~= nil
end

function ns.SetCV(name, value)
	if not ns.HasCV(name) then return false end
	local fn = (C_CVar and C_CVar.SetCVar) or SetCVar
	if not fn then return false end
	local ok, res = pcall(fn, name, tostring(value))
	return ok and res ~= false
end

-- Change a cvar and remember its original value so it can always be restored,
-- even after a crash or /reload (the original is kept in SavedVariables).
function ns.TouchCV(name, value)
	if not ns.HasCV(name) then return false end
	local db = ns.db
	if db.restore[name] == nil then
		db.restore[name] = ns.GetCV(name)
	end
	return ns.SetCV(name, value)
end

function ns.RestoreCV(name)
	local db = ns.db
	local original = db.restore[name]
	if original ~= nil then
		ns.SetCV(name, original)
		db.restore[name] = nil
	end
end

function ns.RestoreCVars()
	local db = ns.db
	if not db or not db.restore then return 0 end
	local n = 0
	for name, value in pairs(db.restore) do
		ns.SetCV(name, value)
		n = n + 1
	end
	ns.Wipe(db.restore)
	return n
end

-- events ------------------------------------------------------------------

local handlers = {}
local eventFrame = CreateFrame("Frame")
ns.eventFrame = eventFrame

function ns.On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		eventFrame:RegisterEvent(event)
	end
	table.insert(handlers[event], fn)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	for i = 1, #list do
		local ok, err = pcall(list[i], event, ...)
		if not ok then ns.Print("error in " .. event .. ": " .. tostring(err)) end
	end
end)

ns.initCallbacks = {}
function ns.OnInit(fn) table.insert(ns.initCallbacks, fn) end

ns.On("ADDON_LOADED", function(_, name)
	if name ~= ns.name or ns.db then return end
	reFrameDB = reFrameDB or {}
	ns.db = copyDefaults(ns.defaults, reFrameDB)
end)

ns.On("PLAYER_LOGIN", function()
	if not ns.db then
		reFrameDB = reFrameDB or {}
		ns.db = copyDefaults(ns.defaults, reFrameDB)
	end
	-- Crash / reload safety: if a previous session left camera cvars changed, put them back.
	local restored = ns.RestoreCVars()
	if ns.db.photoActive or restored > 0 then
		ns.db.photoActive = false
		if restored > 0 then
			ns.Print(("restored %d camera setting(s) left over from the last session."):format(restored))
		end
	end
	for _, fn in ipairs(ns.initCallbacks) do
		local ok, err = pcall(fn)
		if not ok then ns.Print("init error: " .. tostring(err)) end
	end
end)
