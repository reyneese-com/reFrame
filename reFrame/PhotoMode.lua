-- Photo mode: hide UI, zoom out, steady camera, overlays, HUD. Always restores on exit,
-- on entering combat, and on logout/reload.
local _, ns = ...

ns.photoActive = false
local weHidUI = false
local usedAlpha = false
local pendingShowUI = false

local function hideUI()
	weHidUI, usedAlpha = false, false
	if not UIParent:IsShown() then return end
	local ok = pcall(UIParent.Hide, UIParent)
	if ok and not UIParent:IsShown() then
		weHidUI = true
	else
		UIParent:SetAlpha(0)
		usedAlpha, weHidUI = true, true
	end
end

local function showUI()
	if not weHidUI then return true end
	if usedAlpha then
		UIParent:SetAlpha(1)
	elseif not UIParent:IsShown() then
		if ns.InCombat() then
			pendingShowUI = true
			return false
		end
		pcall(UIParent.Show, UIParent)
	end
	weHidUI, usedAlpha = false, false
	return true
end

function ns:EnterPhotoMode()
	if ns.photoActive then return true end
	if ns.InCombat() then
		ns.Print("photo mode is disabled in combat.")
		return false
	end
	if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
		ns.Print("can't enter photo mode while dead.")
		return false
	end
	ns.photoActive = true
	ns.db.photoActive = true
	if ns.db.maxZoom then ns:ApplyMaxZoom() end
	if ns.db.steadyCamera then
		-- Stop the camera from swinging back behind the character while framing.
		ns.TouchCV("cameraSmoothStyle", "0")
	end
	if ns.db.actionCam then ns:ApplyActionCam(true) end
	hideUI()
	ns.Overlay:Show()
	ns:ShowHUD(true)
	ns:SetKeyCatcher(true)
	ns.Print("photo mode ON. Esc or /rf to exit. /rf tip for ideas.")
	return true
end

function ns:ExitPhotoMode(reason)
	ns:StopAllMovement()
	ns:CancelCountdown()
	ns:SetKeyCatcher(false)
	ns.Overlay:Hide()
	ns:ShowHUD(false)
	showUI()
	ns.peeking = false
	local wasActive = ns.photoActive
	ns.photoActive = false
	if ns.db then
		ns.db.photoActive = false
		ns.RestoreCVars()
	end
	if wasActive then
		ns.Print("photo mode OFF" .. (reason and (" (" .. reason .. ")") or "") .. ".")
	end
end

function ns:TogglePhotoMode()
	if ns.photoActive then ns:ExitPhotoMode() else ns:EnterPhotoMode() end
end

-- Temporarily bring the UI back without leaving photo mode (e.g. to read chat).
function ns:TogglePeekUI()
	if not ns.photoActive then return end
	if ns.peeking then
		hideUI()
		ns.peeking = false
	else
		showUI()
		ns.peeking = true
	end
end

function ns:SetActionCamOption(on)
	ns.db.actionCam = on and true or false
	if ns.photoActive then ns:ApplyActionCam(ns.db.actionCam) end
	ns.Print("ActionCam offsets " .. (ns.db.actionCam and "ON (experimental Blizzard cvars; a warning popup may appear once)" or "OFF"))
	if ns.UpdateHUD then ns:UpdateHUD() end
end

-- Safety --------------------------------------------------------------------

-- PLAYER_REGEN_DISABLED fires just before combat lockdown starts, so showing UIParent here is allowed.
ns.On("PLAYER_REGEN_DISABLED", function()
	if ns.photoActive then ns:ExitPhotoMode("combat") end
end)

ns.On("PLAYER_REGEN_ENABLED", function()
	if pendingShowUI then
		pendingShowUI = false
		if weHidUI and not UIParent:IsShown() then pcall(UIParent.Show, UIParent) end
		weHidUI = false
	end
end)

ns.On("PLAYER_DEAD", function()
	if ns.photoActive then ns:ExitPhotoMode("died") end
end)

-- Logout and /reload: restore cvars before they are written to config-cache.wtf.
ns.On("PLAYER_LOGOUT", function()
	if ns.photoActive then
		ns:StopAllMovement()
		ns.photoActive = false
	end
	if ns.db then
		ns.RestoreCVars()
		ns.db.photoActive = false
	end
end)

ns.On("PLAYER_ENTERING_WORLD", function()
	-- Loading screens (portals, boats, instances) shouldn't leave you stuck without UI.
	if ns.photoActive then ns:ExitPhotoMode("zone change") end
end)
