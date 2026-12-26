std = "lua51"
max_line_length = false
unused_args = false
globals = { "BINDING_HEADER_REFRAME", "BINDING_NAME_REFRAME_TOGGLE", "BINDING_NAME_REFRAME_SHOT", "BINDING_NAME_REFRAME_BURST", "BINDING_NAME_REFRAME_TIMER", "BINDING_NAME_REFRAME_GRID", "BINDING_NAME_REFRAME_HUD", "BINDING_NAME_REFRAME_POSES", "BINDING_NAME_REFRAME_RADIAL", "BINDING_NAME_REFRAME_ORBIT_LEFT", "BINDING_NAME_REFRAME_ORBIT_RIGHT", "BINDING_NAME_REFRAME_PITCH_UP", "BINDING_NAME_REFRAME_PITCH_DOWN", "BINDING_NAME_REFRAME_ZOOM_IN", "BINDING_NAME_REFRAME_ZOOM_OUT", "BINDING_NAME_REFRAME_PAN", "BINDING_NAME_REFRAME_FOV_UP", "BINDING_NAME_REFRAME_FOV_DOWN", "BINDING_NAME_REFRAME_PRESET1_LOAD", "BINDING_NAME_REFRAME_PRESET2_LOAD", "BINDING_NAME_REFRAME_PRESET3_LOAD", "reFrame", "reFrameDB", "SlashCmdList", "SLASH_REFRAME1", "SLASH_REFRAME2" }
read_globals = {
  "CreateFrame", "UIParent", "WorldFrame", "DEFAULT_CHAT_FRAME", "GameTooltip", "C_Timer", "C_CVar", "C_Map", "C_ChatInfo",
  "GetCVar", "SetCVar", "Screenshot", "SaveView", "SetView", "CameraZoomOut", "CameraZoomIn", "GetCameraFOVDefaults",
  "MoveViewLeftStart", "MoveViewLeftStop", "MoveViewRightStart", "MoveViewRightStop", "MoveViewUpStart", "MoveViewUpStop",
  "MoveViewDownStart", "MoveViewDownStop", "MoveViewInStart", "MoveViewInStop", "MoveViewOutStart", "MoveViewOutStop",
  "InCombatLockdown", "GetGameTime", "GetRealZoneText", "GetZoneText", "GetSubZoneText", "UnitName", "UnitRace", "UnitClass",
  "UnitLevel", "GetRealmName", "IsInInstance", "IsIndoors", "UnitIsDeadOrGhost", "DoEmote", "issecretvalue", "wipe",
  "IsShiftKeyDown", "IsControlKeyDown", "Settings", "InterfaceOptions_AddCategory", "InterfaceOptionsFrame_OpenToCategory",
  "STANDARD_TEXT_FONT", "PlaySound", "Minimap", "GetCursorPosition", "UISpecialFrames", "unpack", "time", "date",
}
ignore = { "131" } -- unused globals: binding labels and the reFrame table are read by the game client
files["tests"] = { globals = { "_G" }, ignore = { "1", "2", "4" } }
