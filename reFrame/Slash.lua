-- /rf and /reframe slash commands.
local _, ns = ...

local HELP = {
	"/rf - toggle photo mode (hide UI, zoom out, overlay, HUD)",
	"/rf shot | burst [n] | timer [0|3|5|10]",
	"/rf grid [next|prev|off|thirds|phi|center|diagonal|cinema|frame169|frame45|square]",
	"/rf pose <name> (emote + shot) | /rf emote <name> | /rf poses",
	"/rf pan [left|right] | /rf fov <n|+|-|reset> | /rf zoom max",
	"/rf save <1-3> | /rf load <1-3>   (camera presets)",
	"/rf actioncam on|off | /rf shoulder <-5..5> (shoulder offset)",
	"/rf note <text> - caption note attached to the next shot",
	"/rf stamp [on|off] - toggle date, time & timezone imprint on captured shots",
	"/rf wm [on|off | text <logo> | font <name> | size <12-72|+|-|>] - Warcraft-font logo watermark",
	"/rf clip [hint on|off] - copy shots to the macOS clipboard via the companion",
	"/rf tip | /rf log [n] | /rf hud | /rf button | /rf options",
	"/rf minimap [show|hide|reset] | /rf menu (action ring)",
	"/rf reset - force-restore UI and camera settings",
}

local function printHelp()
	ns.Print("commands:")
	for _, line in ipairs(HELP) do ns.Print("  " .. line) end
end

local function showLog(n)
	n = tonumber(n) or 5
	local log = ns.db.log
	if #log == 0 then ns.Print("no shots logged yet.") return end
	ns.Print(("last %d of %d shots:"):format(math.min(n, #log), #log))
	for i = math.max(1, #log - n + 1), #log do
		local e = log[i]
		ns.Print(("%s  %s%s  %s%s"):format(e.date or "?", e.subzone and (e.subzone .. ", ") or "", e.zone or "?",
			e.phase or "", e.emote and ("  /" .. e.emote:lower()) or ""))
	end
end

function ns:HandleSlash(msg)
	msg = msg or ""
	local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
	cmd = (cmd or ""):lower()
	if cmd == "" or cmd == "toggle" then
		ns:TogglePhotoMode()
	elseif cmd == "on" then
		ns:EnterPhotoMode()
	elseif cmd == "off" or cmd == "exit" then
		ns:ExitPhotoMode()
	elseif cmd == "help" or cmd == "?" then
		printHelp()
	elseif cmd == "shot" or cmd == "snap" then
		ns:QuickShot()
	elseif cmd == "burst" then
		ns:Burst(tonumber(rest))
	elseif cmd == "timer" or cmd == "countdown" then
		local n = tonumber(rest)
		if n then
			ns.db.countdown = math.max(0, math.min(30, math.floor(n)))
			ns.Print(ns.db.countdown > 0 and ("countdown " .. ns.db.countdown .. "s") or "countdown off")
			if ns.UpdateHUD then ns:UpdateHUD() end
		else
			ns:CycleCountdown()
		end
	elseif cmd == "grid" or cmd == "overlay" then
		local r = rest:lower()
		if r == "" or r == "next" then ns:CycleOverlay(1)
		elseif r == "prev" then ns:CycleOverlay(-1)
		else ns:SetOverlay(r) end
	elseif cmd == "pose" then
		ns:PoseAndShoot(rest)
	elseif cmd == "emote" then
		local p = ns:FindPose(rest)
		if p then ns:DoPose(p.token) else ns:ListPoses() end
	elseif cmd == "poses" then
		ns:ListPoses()
		ns:TogglePosePalette()
	elseif cmd == "pan" then
		local d = rest:lower()
		ns:TogglePan((d == "left" or d == "right") and d or nil)
	elseif cmd == "fov" then
		if rest == "+" then ns:FOVStep(5)
		elseif rest == "-" then ns:FOVStep(-5)
		elseif rest == "" then
			local def, lo, hi = ns:FOVRange()
			ns.Print(("FOV %s (default %d, range %d-%d)"):format(tostring(ns:GetFOV() or "n/a"), def, lo, hi))
		else ns:SetFOV(rest == "reset" and "reset" or tonumber(rest)) end
	elseif cmd == "zoom" then
		if ns:ApplyMaxZoom() then ns.Print("max zoom-out applied (restored when photo mode ends).") end
		if not ns.photoActive then ns.Print("note: outside photo mode, use /rf reset to restore zoom limit.") end
	elseif cmd == "save" then
		ns:SavePreset(rest)
	elseif cmd == "load" then
		ns:LoadPreset(rest)
	elseif cmd == "actioncam" or cmd == "ac" then
		local r = rest:lower()
		if r == "on" then ns:SetActionCamOption(true)
		elseif r == "off" then ns:SetActionCamOption(false)
		else ns:SetActionCamOption(not ns.db.actionCam) end
	elseif cmd == "shoulder" then
		ns:SetShoulder(rest)
	elseif cmd == "note" then
		if rest == "" then
			ns.db.pendingNote = false
			ns.Print("note cleared.")
		else
			ns.db.pendingNote = rest:sub(1, 200)
			ns.Print("note set for the next shot: " .. ns.db.pendingNote)
		end
	elseif cmd == "tip" or cmd == "tips" then
		ns:ShowTip()
	elseif cmd == "log" then
		showLog(rest)
	elseif cmd == "clearlog" then
		ns.Wipe(ns.db.log)
		ns.Print("shot log cleared.")
	elseif cmd == "hud" then
		ns:ToggleHUD()
	elseif cmd == "minimap" then
		local r = rest:lower()
		if r == "show" or r == "on" then ns:SetMinimapShown(true)
		elseif r == "hide" or r == "off" then ns:SetMinimapShown(false)
		elseif r == "reset" then ns.db.minimap.angle = 225 ns:SetMinimapShown(true)
		else ns:SetMinimapShown(ns.db.minimap.hide and true or false) end
	elseif cmd == "menu" or cmd == "ring" then
		ns:ToggleRadial()
	elseif cmd == "button" then
		ns.db.showQuickButton = not ns.db.showQuickButton
		ns:UpdateQuickButton()
	elseif cmd == "stamp" or cmd == "timestamp" then
		local r = rest:lower()
		local nextVal
		if r == "on" then nextVal = true
		elseif r == "off" then nextVal = false
		else nextVal = not ns.db.timestampInShot end
		ns.db.timestampInShot = nextVal
		ns.Print(nextVal and ("capture timestamp on (" .. ns.FormatCaptureTimestamp() .. ")") or "capture timestamp off.")
		if ns.UpdateHUD then ns:UpdateHUD() end
	elseif cmd == "wm" or cmd == "watermark" then
		local sub, arg = rest:match("^%s*(%S*)%s*(.-)%s*$")
		sub = (sub or ""):lower()
		if sub == "" then
			ns.db.watermarkInShot = not ns.db.watermarkInShot
			ns.Print(ns.db.watermarkInShot and ("watermark on: " .. tostring(ns.db.watermarkText)) or "watermark off.")
		elseif sub == "on" then
			ns.db.watermarkInShot = true
			ns.Print("watermark on: " .. tostring(ns.db.watermarkText))
		elseif sub == "off" then
			ns.db.watermarkInShot = false
			ns.Print("watermark off.")
		elseif sub == "text" then
			if arg ~= "" then
				ns.db.watermarkText = arg:sub(1, 80)
				ns.db.watermarkInShot = true
				ns.Print("watermark text set: " .. ns.db.watermarkText)
			else
				ns.Print("watermark text: " .. tostring(ns.db.watermarkText))
			end
		elseif sub == "font" then
			if arg == "" then
				ns:CycleWatermarkFont()
			elseif ns:SetWatermarkFont(arg:lower()) then
				ns.Print("watermark font: " .. ns:GetWatermarkFontLabel())
			else
				ns.Print("unknown Warcraft font. Options: morpheus, frizqt, skurri, arialn")
			end
		elseif sub == "size" then
			if arg == "+" then
				ns:SetWatermarkSize((ns.db.watermarkSize or 24) + 4)
			elseif arg == "-" then
				ns:SetWatermarkSize((ns.db.watermarkSize or 24) - 4)
			elseif tonumber(arg) then
				ns:SetWatermarkSize(tonumber(arg))
			else
				ns:CycleWatermarkSize()
			end
			ns.Print("watermark size: " .. tostring(ns.db.watermarkSize) .. "pt")
		else
			ns.db.watermarkText = rest:sub(1, 80)
			ns.db.watermarkInShot = true
			ns.Print("watermark text set: " .. ns.db.watermarkText)
		end
		if ns.UpdateHUD then ns:UpdateHUD() end
	elseif cmd == "clip" or cmd == "clipboard" then
		local r = rest:lower()
		if r == "hint off" or r == "off" then
			ns.db.clipboardHint = false
			ns.Print("clipboard hint off.")
		elseif r == "hint on" or r == "on" then
			ns.db.clipboardHint = true
			ns.clipHintShown = false
			ns.Print("clipboard hint on (shown once per session).")
		else
			ns.Print("WoW addons can't write to the system clipboard. On macOS the companion does it:")
			ns.Print("  reframe-companion watch --clipboard   (copies every new shot as an image)")
			ns.Print("  reframe-companion clip                (copies the newest shot now)")
			ns.Print("  reframe-companion launchd --write     (optional: start the watcher at login)")
			ns.Print("/rf clip hint off hides the once-per-session reminder.")
		end
	elseif cmd == "options" or cmd == "config" then
		ns:OpenOptions()
	elseif cmd == "reset" then
		ns:ExitPhotoMode("reset")
		local n = ns.RestoreCVars()
		if UIParent and not UIParent:IsShown() and not ns.InCombat() then UIParent:Show() end
		if UIParent then UIParent:SetAlpha(1) end
		ns.Print("UI and camera settings restored" .. (n > 0 and (" (" .. n .. " cvars)") or "") .. ".")
	else
		printHelp()
	end
end

SLASH_REFRAME1 = "/rf"
SLASH_REFRAME2 = "/reframe"
SlashCmdList.REFRAME = function(msg) ns:HandleSlash(msg) end
