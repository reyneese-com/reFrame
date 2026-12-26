-- Emote pose palette: fire a photo emote, optionally shoot after a short delay.
local _, ns = ...

-- delay = seconds to wait after the emote before the shutter (animation peak).
ns.POSES = {
	{ token = "WAVE", label = "Wave", delay = 0.9 },
	{ token = "BOW", label = "Bow", delay = 1.0 },
	{ token = "SALUTE", label = "Salute", delay = 0.8 },
	{ token = "CHEER", label = "Cheer", delay = 0.9 },
	{ token = "KNEEL", label = "Kneel", delay = 1.4 },
	{ token = "DANCE", label = "Dance", delay = 2.0 },
	{ token = "SIT", label = "Sit", delay = 1.4 },
	{ token = "LAUGH", label = "Laugh", delay = 0.9 },
	{ token = "FLEX", label = "Flex", delay = 1.0 },
	{ token = "POINT", label = "Point", delay = 0.9 },
	{ token = "ROAR", label = "Roar", delay = 0.9 },
	{ token = "PRAY", label = "Pray", delay = 1.4 },
	{ token = "KISS", label = "Kiss", delay = 0.8 },
	{ token = "APPLAUD", label = "Applaud", delay = 1.0 },
	{ token = "SHY", label = "Shy", delay = 1.0 },
	{ token = "SLEEP", label = "Sleep", delay = 1.8 },
	{ token = "CRY", label = "Cry", delay = 1.0 },
	{ token = "TALK", label = "Talk", delay = 0.8 },
	{ token = "TRAIN", label = "Train", delay = 1.2 },
	-- Body-gesture emotes added in 0.2.1. Tokens checked against the Forever client's
	-- ChatEmoteConstants.lua (wow-ui-source forever branch); animation flag from Wowpedia "List of emotes".
	{ token = "NOD", label = "Yes (Nod)", short = "Yes", delay = 0.8 },
	{ token = "NO", label = "No", delay = 0.8 },
	{ token = "GREET", label = "Greet", delay = 0.9 },
	{ token = "CURTSEY", label = "Curtsey", delay = 1.0 },
	{ token = "FLIRT", label = "Flirt", delay = 1.0 },
	{ token = "BASHFUL", label = "Bashful", delay = 1.0 },
	{ token = "GASP", label = "Gasp", delay = 0.8 },
	{ token = "VICTORY", label = "Victory", delay = 1.2 },
	{ token = "SHOUT", label = "Shout", delay = 0.9 },
	{ token = "ANGRY", label = "Angry", delay = 0.9 },
	{ token = "RUDE", label = "Rude", delay = 0.9 },
	{ token = "BEG", label = "Beg", delay = 1.0 },
	{ token = "CHICKEN", label = "Chicken", delay = 1.2 },
	{ token = "SURRENDER", label = "Surrender", delay = 1.0 },
	{ token = "TALKEX", label = "Excited", delay = 0.9 },
	{ token = "TALKQ", label = "Question", delay = 0.9 },
	{ token = "PONDER", label = "Ponder", delay = 1.0 },
	{ token = "SING", label = "Sing", delay = 1.2 },
	{ token = "MOURN", label = "Mourn", delay = 1.6 },
	{ token = "EAT", label = "Eat", delay = 1.4 },
	{ token = "DRINK", label = "Drink", delay = 1.2 },
	{ token = "READ", label = "Read map", short = "Read", delay = 1.6 },
	{ token = "LAYDOWN", label = "Lie down", delay = 1.8 },
	{ token = "LEAN", label = "Lean", delay = 1.6 },
}

-- Every pose above is a body-gesture (animated) emote; TRAIN included.
for _, p in ipairs(ns.POSES) do p.gesture = true end

local byToken = {}
for _, p in ipairs(ns.POSES) do byToken[p.token] = p end

function ns:FindPose(name)
	if not name then return nil end
	return byToken[tostring(name):upper()]
end

-- Must be called from a click or key press (hardware event) and out of combat.
function ns:DoPose(token)
	if ns.InCombat() then
		ns.Print("emote poses are disabled in combat.")
		return false
	end
	token = tostring(token):upper()
	local ok, res
	if C_ChatInfo and C_ChatInfo.PerformEmote then
		ok, res = pcall(C_ChatInfo.PerformEmote, token)
	elseif DoEmote then
		ok, res = pcall(DoEmote, token)
	else
		ns.Print("no emote API in this client.")
		return false
	end
	if not ok or res == false then
		ns.Print("could not perform /" .. token:lower() .. ".")
		return false
	end
	ns.lastEmote = token
	return true
end

function ns:PoseAndShoot(token)
	local pose = ns:FindPose(token)
	if not pose then
		ns.Print("unknown pose. Try: /rf poses")
		return false
	end
	if ns:IsCapturing() then return false end
	if not ns:DoPose(pose.token) then return false end
	local delay = (pose.delay or 1) * ((ns.db.poseDelay or 1.2) / 1.2)
	ns.After(delay, function() ns:Capture({ source = "pose", emote = pose.token }) end)
	return true
end

function ns:ListPoses()
	local names = {}
	for _, p in ipairs(ns.POSES) do names[#names + 1] = p.label:lower() end
	ns.Print("poses: " .. table.concat(names, ", "))
	ns.Print("/rf pose <name> = emote + shot, /rf emote <name> = emote only.")
end
