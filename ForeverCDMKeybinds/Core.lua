local ADDON, ns = ...

ns.VIEWERS = {
    { key = "essential", frame = "EssentialCooldownViewer", size = 14 },
    { key = "utility",   frame = "UtilityCooldownViewer",   size = 12 },
}

-- Order matters: it is the "main bar first" part of the automatic choice.
local BARS = {
    { frame = "MainActionBar",       buttonPrefix = "ActionButton",              command = "ACTIONBUTTON",          label = "Main bar" },
    { frame = "MultiBarBottomLeft",  buttonPrefix = "MultiBarBottomLeftButton",  command = "MULTIACTIONBAR1BUTTON", label = "Bar 2" },
    { frame = "MultiBarBottomRight", buttonPrefix = "MultiBarBottomRightButton", command = "MULTIACTIONBAR2BUTTON", label = "Bar 3" },
    { frame = "MultiBarRight",       buttonPrefix = "MultiBarRightButton",       command = "MULTIACTIONBAR3BUTTON", label = "Bar 4" },
    { frame = "MultiBarLeft",        buttonPrefix = "MultiBarLeftButton",        command = "MULTIACTIONBAR4BUTTON", label = "Bar 5" },
    { frame = "MultiBar5",           buttonPrefix = "MultiBar5Button",           command = "MULTIACTIONBAR5BUTTON", label = "Bar 6" },
    { frame = "MultiBar6",           buttonPrefix = "MultiBar6Button",           command = "MULTIACTIONBAR6BUTTON", label = "Bar 7" },
    { frame = "MultiBar7",           buttonPrefix = "MultiBar7Button",           command = "MULTIACTIONBAR7BUTTON", label = "Bar 8" },
}

local function Say(msg)
    print("|cff66ccffCDM Keybinds:|r " .. tostring(msg))
end
ns.Say = Say

local function IsUsable(v)
    if v == nil then return false end
    if issecretvalue and issecretvalue(v) then return false end
    return true
end

local function SpellName(spellID)
    if not IsUsable(spellID) then return nil end
    if C_Spell and C_Spell.GetSpellName then
        return C_Spell.GetSpellName(spellID)
    end
    return GetSpellInfo and (GetSpellInfo(spellID))
end
ns.SpellName = SpellName

----------------------------------------------------------------------
-- Saved per-character choices: picks[spellName] = "COMMAND|KEY"
----------------------------------------------------------------------
local function DB()
    ForeverCDMKeybindsCharDB = ForeverCDMKeybindsCharDB or {}
    ForeverCDMKeybindsCharDB.picks = ForeverCDMKeybindsCharDB.picks or {}
    return ForeverCDMKeybindsCharDB
end

function ns.CandidateID(c)
    return c.command .. "|" .. c.key
end

function ns.GetPick(spellName)
    return spellName and DB().picks[spellName]
end

function ns.SetPick(spellName, candidateID)
    if not spellName then return end
    DB().picks[spellName] = candidateID
    ns.Refresh()
end

----------------------------------------------------------------------
-- Key text
----------------------------------------------------------------------
local function FormatKey(k)
    k = k:upper()
    k = k:gsub("MOUSEWHEELUP", "MWU")
    k = k:gsub("MOUSEWHEELDOWN", "MWD")
    k = k:gsub("MIDDLEMOUSE", "M3")
    k = k:gsub("BUTTON(%d+)", "M%1")
    k = k:gsub("SHIFT%-", "S")
    k = k:gsub("CTRL%-", "C")
    k = k:gsub("ALT%-", "A")
    k = k:gsub("META%-", "CM")
    k = k:gsub("NUMPAD", "N")
    k = k:gsub("SPACE", "SP")
    k = k:gsub("CAPSLOCK", "CAP")
    k = k:gsub("BACKSPACE", "BS")
    k = k:gsub("PAGEUP", "PU")
    k = k:gsub("PAGEDOWN", "PD")
    k = k:gsub("INSERT", "INS")
    k = k:gsub("DELETE", "DEL")
    return k
end
ns.FormatKey = FormatKey

----------------------------------------------------------------------
-- Action bar scan
----------------------------------------------------------------------
local byID, byName = {}, {}

-- Returns spellID, isMacro, macroName for an action slot.
local function ResolveSlot(slot)
    local actionType, id, subType = GetActionInfo(slot)
    if not IsUsable(actionType) or not IsUsable(id) then return nil end

    if actionType == "spell" then
        return id, false, nil
    end
    if actionType ~= "macro" then return nil end

    local macroName = GetActionText(slot)
    local spellID
    -- On the modern client a macro that resolves to a spell reports
    -- ("macro", spellID, "spell"); `id` is the spell, not the macro index.
    if subType == "spell" then
        spellID = id
    elseif GetMacroSpell then
        spellID = GetMacroSpell(id)
    end
    if not IsUsable(spellID) and macroName and GetMacroIndexByName and GetMacroSpell then
        local index = GetMacroIndexByName(macroName)
        if index and index > 0 then spellID = GetMacroSpell(index) end
    end
    if not IsUsable(spellID) and C_ActionBar and C_ActionBar.GetSpell then
        local ok, s = pcall(C_ActionBar.GetSpell, slot)
        if ok then spellID = s end
    end
    if IsUsable(spellID) and type(spellID) == "number" and spellID > 0 then
        return spellID, true, macroName
    end
end

local function GetButtonSlot(btn)
    local slot = btn.action
    if type(slot) ~= "number" and btn.GetAttribute then
        slot = btn:GetAttribute("action")
    end
    if type(slot) == "number" and slot > 0 then return slot end
end

local function AddTo(map, mapKey, cand)
    local list = map[mapKey]
    if not list then
        list = {}
        map[mapKey] = list
    end
    for _, existing in ipairs(list) do
        if existing.id == cand.id then return end
    end
    list[#list + 1] = cand
end

local function ScanButton(btn, barIndex, bar, index)
    if not btn then return end
    local slot = GetButtonSlot(btn)
    if not slot then return end

    local spellID, isMacro, macroName = ResolveSlot(slot)
    if not spellID then return end

    local command = btn.commandName or (bar.command .. index)
    local keys = { GetBindingKey(command) }
    if #keys == 0 and btn.GetName and btn:GetName() then
        keys = { GetBindingKey("CLICK " .. btn:GetName() .. ":LeftButton") }
    end

    local name = SpellName(spellID)
    for _, key in ipairs(keys) do
        if IsUsable(key) and key ~= "" then
            local cand = {
                key = key,
                text = FormatKey(key),
                command = command,
                slot = slot,
                barIndex = barIndex,
                barLabel = bar.label,
                buttonIndex = index,
                isMacro = isMacro,
                macroName = macroName,
                modified = key:find("%-") ~= nil,
                spellID = spellID,
            }
            cand.id = ns.CandidateID(cand)
            AddTo(byID, spellID, cand)
            if name then AddTo(byName, name, cand) end
        end
    end
end

function ns.RebuildKeyMap()
    wipe(byID)
    wipe(byName)
    for barIndex, bar in ipairs(BARS) do
        local barFrame = _G[bar.frame]
        local buttons = barFrame and barFrame.actionButtons
        for i = 1, 12 do
            local btn = (buttons and buttons[i]) or _G[bar.buttonPrefix .. i]
            ScanButton(btn, barIndex, bar, i)
        end
    end
end

----------------------------------------------------------------------
-- Matching Cooldown Manager entries to candidates
----------------------------------------------------------------------
-- Collects every spell ID a Cooldown Manager entry could be known by.
function ns.InfoSpellIDs(info, extra)
    local ids, seen = {}, {}
    local function add(v)
        if IsUsable(v) and type(v) == "number" and v > 0 and not seen[v] then
            seen[v] = true
            ids[#ids + 1] = v
        end
    end
    add(extra)
    if type(info) == "table" then
        add(info.overrideTooltipSpellID)
        add(info.overrideSpellID)
        add(info.spellID)
        add(info.linkedSpellID)
        if type(info.linkedSpellIDs) == "table" then
            for _, v in ipairs(info.linkedSpellIDs) do add(v) end
        end
    end
    local n = #ids
    for i = 1, n do
        local id = ids[i]
        if C_Spell and C_Spell.GetOverrideSpell then add(C_Spell.GetOverrideSpell(id)) end
        if C_Spell and C_Spell.GetBaseSpell then add(C_Spell.GetBaseSpell(id)) end
        if FindBaseSpellByID then add(FindBaseSpellByID(id)) end
    end
    return ids
end

function ns.ItemFrameSpellIDs(frame)
    local info = frame.cooldownInfo
    if not info and frame.GetCooldownInfo then
        local ok, r = pcall(frame.GetCooldownInfo, frame)
        if ok then info = r end
    end
    local current
    if frame.GetSpellID then
        local ok, r = pcall(frame.GetSpellID, frame)
        if ok then current = r end
    end
    return ns.InfoSpellIDs(info, current), info
end

-- The display name used for saving picks: the base spell's name (stable across ranks).
function ns.EntryName(ids, info)
    local base = type(info) == "table" and info.spellID
    return SpellName(base) or SpellName(ids[1])
end

-- Returns list of candidates and how they were matched ("id" / "name" / nil).
function ns.FindCandidates(ids)
    local found, seen = {}, {}
    local how
    local function take(list, kind)
        if not list then return end
        for _, c in ipairs(list) do
            if not seen[c.id] then
                seen[c.id] = true
                found[#found + 1] = c
                how = how or kind
            end
        end
    end
    for _, id in ipairs(ids) do take(byID[id], "id") end
    for _, id in ipairs(ids) do take(byName[SpellName(id) or ""], "name") end
    return found, how
end

local function AutoOrder(a, b)
    if a.barIndex ~= b.barIndex then return a.barIndex < b.barIndex end
    if a.modified ~= b.modified then return not a.modified end
    if a.buttonIndex ~= b.buttonIndex then return a.buttonIndex < b.buttonIndex end
    return a.key < b.key
end

function ns.SortCandidates(list)
    table.sort(list, AutoOrder)
    return list
end

-- Returns chosen candidate and reason ("picked" / "auto").
function ns.Choose(candidates, spellName)
    if #candidates == 0 then return nil end
    ns.SortCandidates(candidates)
    local pick = ns.GetPick(spellName)
    if pick then
        for _, c in ipairs(candidates) do
            if c.id == pick then return c, "picked" end
        end
    end
    return candidates[1], "auto"
end

----------------------------------------------------------------------
-- Drawing on Cooldown Manager icons
----------------------------------------------------------------------
local function GetItemFrames(viewer)
    if viewer.GetItemFrames then
        local ok, frames = pcall(viewer.GetItemFrames, viewer)
        if ok and type(frames) == "table" then return frames end
    end
    return { viewer:GetChildren() }
end
ns.GetItemFrames = GetItemFrames

local function GetText(icon, size)
    local fs = icon.FCKText
    if not fs then
        local holder = CreateFrame("Frame", nil, icon)
        holder:SetAllPoints()
        holder:SetFrameLevel(icon:GetFrameLevel() + 10)
        fs = holder:CreateFontString(nil, "OVERLAY")
        fs:SetPoint("TOPRIGHT", icon, "TOPRIGHT", -2, -2)
        fs:SetJustifyH("RIGHT")
        fs:SetTextColor(1, 1, 1)
        icon.FCKText = fs
    end
    if fs.size ~= size then
        fs:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
        fs.size = size
    end
    return fs
end

local hooked = {}

local function UpdateViewer(viewerDef)
    local viewer = _G[viewerDef.frame]
    if not viewer then return end

    if not hooked[viewer] then
        hooked[viewer] = true
        if viewer.RefreshLayout then hooksecurefunc(viewer, "RefreshLayout", function() ns.Refresh() end) end
        viewer:HookScript("OnShow", function() ns.Refresh() end)
    end

    for _, item in ipairs(GetItemFrames(viewer)) do
        if item.cooldownInfo or item.GetCooldownInfo or item.GetSpellID then
            local ids, info = ns.ItemFrameSpellIDs(item)
            local chosen = ns.Choose(ns.FindCandidates(ids), ns.EntryName(ids, info))
            if chosen then
                local fs = GetText(item, viewerDef.size)
                fs:SetText(chosen.text)
                fs:Show()
            elseif item.FCKText then
                item.FCKText:Hide()
            end
        end
    end
end

local function UpdateNow()
    ns.RebuildKeyMap()
    for _, v in ipairs(ns.VIEWERS) do UpdateViewer(v) end
    if ns.OnRefreshed then ns.OnRefreshed() end
end

local pending
function ns.Refresh()
    if pending then return end
    pending = true
    C_Timer.After(0.05, function()
        pending = false
        UpdateNow()
    end)
end

----------------------------------------------------------------------
-- Debug
----------------------------------------------------------------------
function ns.Debug()
    ns.RebuildKeyMap()
    local any = false
    for _, v in ipairs(ns.VIEWERS) do
        local viewer = _G[v.frame]
        if not viewer then
            Say(v.frame .. " not found")
        else
            for _, item in ipairs(GetItemFrames(viewer)) do
                if item.cooldownInfo or item.GetCooldownInfo or item.GetSpellID then
                    any = true
                    local ids, info = ns.ItemFrameSpellIDs(item)
                    local name = ns.EntryName(ids, info) or "?"
                    local cands, how = ns.FindCandidates(ids)
                    local chosen, why = ns.Choose(cands, name)
                    Say(("%s [%s] ids=%s"):format(name, v.key, table.concat(ids, ",")))
                    if #cands == 0 then
                        print("    no key found on your action bars")
                    else
                        for _, c in ipairs(cands) do
                            print(("    %s %s  %s button %d  slot %d  %s%s"):format(
                                c == chosen and ">" or " ", c.text, c.barLabel, c.buttonIndex, c.slot,
                                c.isMacro and ("macro '" .. tostring(c.macroName) .. "'") or "spell",
                                c == chosen and ("  (" .. why .. ", matched by " .. tostring(how) .. ")") or ""))
                        end
                    end
                end
            end
        end
    end
    if not any then Say("No Cooldown Manager icons found. Is the Cooldown Manager enabled and visible?") end
end

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON then
            DB()
        elseif arg1 == "Blizzard_CooldownViewer" and ns.AttachTab then
            ns.AttachTab()
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        for _, e in ipairs({
            "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "UPDATE_BINDINGS", "UPDATE_MACROS",
            "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM",
            "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "COOLDOWN_VIEWER_DATA_LOADED",
        }) do
            pcall(self.RegisterEvent, self, e)
        end
        if ns.AttachTab then ns.AttachTab() end
        -- Icons are pooled and macro targets can change without an event.
        C_Timer.NewTicker(1, ns.Refresh)
    end
    ns.Refresh()
end)

----------------------------------------------------------------------
-- Slash commands
----------------------------------------------------------------------
SLASH_FOREVERCDMKEYBINDS1 = "/kb"
SLASH_FOREVERCDMKEYBINDS2 = "/cdmkb"
SlashCmdList.FOREVERCDMKEYBINDS = function(input)
    local cmd = strtrim((input or ""):lower())
    if cmd == "debug" then
        ns.Debug()
    elseif cmd == "reset" then
        wipe(DB().picks)
        Say("All key choices reset to automatic.")
        ns.Refresh()
    elseif cmd == "" then
        if ns.OpenPanel then ns.OpenPanel() end
    else
        Say("/kb - open the Keybinds tab")
        Say("/kb debug - show what each Cooldown Manager icon matched")
        Say("/kb reset - reset all key choices to automatic")
    end
end
