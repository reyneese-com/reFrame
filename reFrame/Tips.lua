-- Offline photography tips (no network). /rf tip
local _, ns = ...

ns.TIPS = {
	"Rule of thirds: put Reyneese's eyes on the top-third line and leave space in the direction she faces.",
	"Lead the eye: roads, rivers, docks and tree lines make great leading lines. Try the diagonal overlay.",
	"Golden ratio: the phi grid sits a little closer to center than thirds. Good for calm, balanced scenes.",
	"Use the 4:5 frame for portrait shots. X shows tall images bigger in the timeline.",
	"Cinema 2.39:1 + a low camera angle gives instant movie-poster vibes. Keep the bars in the shot.",
	"Zoom out and lower the pitch until the horizon sits on a third line, not dead center.",
	"Lower FOV (60-70) flattens the background and makes characters look heroic. Higher FOV exaggerates scale.",
	"Shoot with your back to the sun for clean color; face it for silhouettes and rim light.",
	"Golden hour (server time about 06:00-08:00 and 17:00-19:30) gives warm, long shadows.",
	"Blue hour (just after sunset) is perfect for Teldrassil glow and moonwell light.",
	"Night elf zones at night: Darnassus moonwells and the Temple of the Moon glow beautifully.",
	"Rut'theran Village dock at dusk: frame the giant tree behind the Auberdine/Stormwind boat.",
	"Darkshore: Auberdine's ruins and the misty coast love the 2.39:1 cinema overlay.",
	"Ashenvale: purple canopies and Astranaar's lake. Use a low angle so the trees tower over you.",
	"Moonglade (via Nighthaven) is one of the most photogenic places in Kalimdor at night.",
	"Feralas: Feathermoon Stronghold and the giant trees look great with the phi grid.",
	"Winterspring: bright snow can blow out colors. Shoot at blue hour for soft tones.",
	"Priest pose ideas: /kneel at a moonwell, /pray at the Temple of the Moon, /point toward a horizon.",
	"Shadowmeld before the shot for a hidden-in-the-forest look (it does not drop combat, so shoot safe).",
	"Burst mode (3 shots) during /dance or /cheer catches the best animation frame.",
	"Use the 3s timer so your hands are off the mouse and the camera has settled.",
	"Save a favorite angle with /rf save 1 and come back to it at a different time of day.",
	"Slow pan (/rf pan) + burst gives a mini sequence you can turn into a carousel post.",
	"Turn off the HUD (/rf hud) and use keybinds for the cleanest preview.",
	"ActionCam shoulder offset (/rf actioncam on) moves Reyneese off-center like a third-person game.",
	"Write a caption note before you shoot with /rf note <text>. The companion uses it for the post draft.",
}

local function timeTip()
	if not GetGameTime then return nil end
	local ok, h, m = pcall(GetGameTime)
	if not ok or type(h) ~= "number" then return nil end
	local phase = ns.DayPhase(h, m)
	local clock = ("%02d:%02d"):format(h, m or 0)
	if phase:find("golden") then
		return ("Server time %s: it's %s. Shoot now for warm light!"):format(clock, phase)
	elseif phase:find("blue") then
		return ("Server time %s: %s. Great for glowing night elf architecture."):format(clock, phase)
	elseif phase == "night" then
		return ("Server time %s: night. Look for moonwells, lanterns and moonlit water."):format(clock)
	end
	return ("Server time %s: daytime. Hard light, so look for shade, forests and silhouettes."):format(clock)
end

function ns:NextTip()
	local db = ns.db
	db.tipIndex = (db.tipIndex or 0) % #ns.TIPS + 1
	return ns.TIPS[db.tipIndex]
end

function ns:ShowTip()
	local t = timeTip()
	if t then ns.Print("|cffffd200" .. t .. "|r") end
	ns.Print(ns:NextTip())
end
