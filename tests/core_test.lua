-- Offline test: runs Core.lua against a minimal fake WoW API.
-- Run via `make check` (Lua 5.1, like the game) or `lua tests/core_test.lua` from the repo root.

local unpack = table.unpack or unpack

local failures = 0
local function check(cond, msg)
    if cond then
        print("ok   - " .. msg)
    else
        failures = failures + 1
        print("FAIL - " .. msg)
    end
end

-- Fake world -----------------------------------------------------------
local spells = {
    [678]  = "Holy Strike", -- rank on the bar (macro)
    [679]  = "Holy Strike", -- rank tracked by the Cooldown Manager
    [1001] = "Hammer of Justice",
    [2001] = "Divine Shield",
}
local actions = {}   -- slot -> {type, id, subType, text}
local bindings = {}  -- command -> {keys...}
local macroSpells = {} -- macro index -> spellID
local macroIndexByName = {}

wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
hooksecurefunc = function() end
STANDARD_TEXT_FONT = "font"
SlashCmdList = {}
C_Timer = {
    After = function(_, fn) fn() end,
    NewTicker = function() end,
}
C_Spell = {
    GetSpellName = function(id) return spells[id] end,
    GetSpellTexture = function() return 1 end,
}
GetActionInfo = function(slot)
    local a = actions[slot]
    if a then return a[1], a[2], a[3] end
end
GetActionText = function(slot) return actions[slot] and actions[slot][4] end
GetMacroSpell = function(index) return macroSpells[index] end
GetMacroIndexByName = function(name) return macroIndexByName[name] or 0 end
GetBindingKey = function(command)
    local keys = bindings[command]
    if keys then return unpack(keys) end
end

local function FakeFrame()
    local f = { children = {} }
    function f:SetAllPoints() end
    function f:SetFrameLevel() end
    function f:GetFrameLevel() return 1 end
    function f:HookScript() end
    function f:RegisterEvent() end
    function f:SetScript(_, fn) self.onEvent = fn end
    function f:GetChildren() return unpack(self.children) end
    function f:CreateFontString()
        local fs = { shown = false }
        function fs:SetPoint() end
        function fs:SetJustifyH() end
        function fs:SetTextColor() end
        function fs:SetFont() end
        function fs:SetText(t) self.text = t end
        function fs:Show() self.shown = true end
        function fs:Hide() self.shown = false end
        return fs
    end
    return f
end
CreateFrame = function() return FakeFrame() end

local function Button(slot)
    return { action = slot }
end
local mainButtons, bar2Buttons = {}, {}
for i = 1, 12 do
    mainButtons[i] = Button(i)
    mainButtons[i].commandName = "ACTIONBUTTON" .. i
    bar2Buttons[i] = Button(60 + i)
    bar2Buttons[i].commandName = "MULTIACTIONBAR1BUTTON" .. i
end
MainActionBar = { actionButtons = mainButtons }
MultiBarBottomLeft = { actionButtons = bar2Buttons }

local function CDMIcon(spellID)
    local icon = FakeFrame()
    icon.cooldownInfo = { spellID = spellID }
    return icon
end
local holyIcon, hojIcon, shieldIcon = CDMIcon(679), CDMIcon(1001), CDMIcon(2001)
EssentialCooldownViewer = FakeFrame()
EssentialCooldownViewer.GetItemFrames = function() return { holyIcon, hojIcon, shieldIcon } end
UtilityCooldownViewer = FakeFrame()
UtilityCooldownViewer.GetItemFrames = function() return {} end

-- Scenario -------------------------------------------------------------
-- Key 1: Holy Strike macro. Modern client reports ("macro", spellID, "spell").
actions[1] = { "macro", 678, "spell", "HS" }
bindings.ACTIONBUTTON1 = { "1" }
-- Hammer of Justice on Shift-2 (bar 2) and on 5 (main bar, macro resolved only via GetMacroSpell).
actions[62] = { "spell", 1001 }
bindings.MULTIACTIONBAR1BUTTON2 = { "SHIFT-2" }
actions[5] = { "macro", 7, nil, "HoJ" }
macroSpells[7] = 1001
bindings.ACTIONBUTTON5 = { "5" }
-- Divine Shield: on the bar but unbound.
actions[9] = { "spell", 2001 }

-- Load addon -----------------------------------------------------------
local ns = {}
local chunk = assert(loadfile("SimpleCDMKeybinds/Core.lua"))
chunk("SimpleCDMKeybinds", ns)

ns.Refresh()

check(holyIcon.FCKText and holyIcon.FCKText.text == "1",
    "Holy Strike macro (different rank) shows key 1, got " .. tostring(holyIcon.FCKText and holyIcon.FCKText.text))
check(hojIcon.FCKText and hojIcon.FCKText.text == "5",
    "Hammer of Justice auto-picks main bar unmodified key 5, got " .. tostring(hojIcon.FCKText and hojIcon.FCKText.text))
check(shieldIcon.FCKText == nil, "Unbound Divine Shield shows no key")

local hojCands = ns.FindCandidates(ns.ItemFrameSpellIDs(hojIcon))
check(#hojCands == 2, "Hammer of Justice has 2 candidate keys")

ns.SetPick("Hammer of Justice", "MULTIACTIONBAR1BUTTON2|SHIFT-2")
check(hojIcon.FCKText.text == "S2", "Picked Shift-2 is shown as S2, got " .. tostring(hojIcon.FCKText.text))

ns.SetPick("Hammer of Justice", "GONE|X")
check(hojIcon.FCKText.text == "5", "Stale pick falls back to automatic")

ns.SetPick("Hammer of Justice", nil)
bindings.ACTIONBUTTON1 = nil
ns.Refresh()
check(holyIcon.FCKText.shown == false, "Key text hides when binding is removed")

check(ns.FormatKey("SHIFT-MOUSEWHEELUP") == "SMWU", "FormatKey abbreviates modifiers and mouse wheel")
check(ns.FormatKey("CTRL-BUTTON4") == "CM4", "FormatKey abbreviates mouse buttons")

if failures > 0 then
    error(failures .. " failure(s)", 0)
end
print("all passed")
