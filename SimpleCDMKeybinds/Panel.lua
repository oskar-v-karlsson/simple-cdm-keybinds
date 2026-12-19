local _, ns = ...

local ROW_HEIGHT = 34
local TAB_TOOLTIP = "Keybinds"
local TAB_ICON = "Interface\\Icons\\INV_Misc_Key_03"

local panel, tab, settings

----------------------------------------------------------------------
-- Data for the list: one entry per tracked Essential/Utility spell
----------------------------------------------------------------------
local function CollectEntries()
    ns.RebuildKeyMap()
    local entries, seen = {}, {}

    local function addEntry(ids, info, row)
        local name = ns.EntryName(ids, info)
        if not name or seen[name] then return end
        seen[name] = true
        local cands = ns.SortCandidates((ns.FindCandidates(ids)))
        local chosen, why = ns.Choose(cands, name)
        local iconID = ids[1] and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(ids[1])
        entries[#entries + 1] = {
            name = name, row = row, icon = iconID, candidates = cands, chosen = chosen, why = why,
        }
    end

    for _, v in ipairs(ns.VIEWERS) do
        local viewer = _G[v.frame]
        if viewer then
            for _, item in ipairs(ns.GetItemFrames(viewer)) do
                if item.cooldownInfo or item.GetCooldownInfo or item.GetSpellID then
                    local ids, info = ns.ItemFrameSpellIDs(item)
                    addEntry(ids, info, v.key)
                end
            end
        end
    end

    -- Fallback when the viewers aren't currently showing icons.
    if #entries == 0 and C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCategorySet and Enum.CooldownViewerCategory then
        for _, v in ipairs(ns.VIEWERS) do
            local category = v.key == "essential" and Enum.CooldownViewerCategory.Essential or Enum.CooldownViewerCategory.Utility
            local ok, cooldownIDs = pcall(C_CooldownViewer.GetCooldownViewerCategorySet, category)
            if ok and type(cooldownIDs) == "table" then
                for _, cooldownID in ipairs(cooldownIDs) do
                    local info = C_CooldownViewer.GetCooldownViewerCooldownInfo(cooldownID)
                    if info then addEntry(ns.InfoSpellIDs(info), info, v.key) end
                end
            end
        end
    end
    return entries
end

local function CandidateLabel(c)
    local source = c.isMacro and ("macro \"" .. tostring(c.macroName or "?") .. "\"") or "spell"
    return ("%s  |cff999999%s %d, %s|r"):format(c.text, c.barLabel, c.buttonIndex, source)
end

----------------------------------------------------------------------
-- Rows
----------------------------------------------------------------------
local rows = {}

local function SetupRowMenu(row)
    row.Dropdown:SetupMenu(function(_, root)
        local entry = row.entry
        if not entry then return end
        local name = entry.name
        local auto = entry.candidates[1]
        local function isAuto() return ns.GetPick(name) == nil or entry.why ~= "picked" end
        root:CreateRadio("Automatic" .. (auto and (" (" .. auto.text .. ")") or ""), isAuto, function()
            ns.SetPick(name, nil)
        end)
        for _, c in ipairs(entry.candidates) do
            local id = c.id
            root:CreateRadio(CandidateLabel(c), function() return entry.why == "picked" and ns.GetPick(name) == id end, function()
                ns.SetPick(name, id)
            end)
        end
    end)
end

local function CreateRow(parent, index)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
    row:SetPoint("RIGHT", parent, "RIGHT", 0, 0)

    row.Icon = row:CreateTexture(nil, "ARTWORK")
    row.Icon:SetSize(26, 26)
    row.Icon:SetPoint("LEFT", 4, 0)
    row.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    row.Name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.Name:SetPoint("LEFT", row.Icon, "RIGHT", 8, 0)
    row.Name:SetJustifyH("LEFT")
    row.Name:SetWidth(130)
    row.Name:SetWordWrap(false)

    row.Dropdown = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
    row.Dropdown:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.Dropdown:SetWidth(170)
    SetupRowMenu(row)

    row.Missing = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.Missing:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    row.Missing:SetText("Not on your action bars")

    rows[index] = row
    return row
end

local function UpdateRows()
    if not panel or not panel:IsShown() then return end
    local entries = CollectEntries()
    local content = panel.Content

    for i, entry in ipairs(entries) do
        local row = rows[i] or CreateRow(content, i)
        row.entry = entry
        row.Icon:SetTexture(entry.icon or 134400)
        row.Name:SetText(entry.name)
        local hasCands = #entry.candidates > 0
        row.Dropdown:SetShown(hasCands)
        row.Missing:SetShown(not hasCands)
        if hasCands then
            local c = entry.chosen
            local label = c.text .. (entry.why == "picked" and "" or "  |cff999999(auto)|r")
            if #entry.candidates > 1 then
                label = label .. "  |cff999999+" .. (#entry.candidates - 1) .. "|r"
            end
            row.Dropdown:OverrideText(label)
        end
        row:Show()
    end
    for i = #entries + 1, #rows do rows[i]:Hide() end

    content:SetHeight(math.max(1, #entries * ROW_HEIGHT))
    panel.Empty:SetShown(#entries == 0)
end

----------------------------------------------------------------------
-- Panel
----------------------------------------------------------------------
local function BuildPanel(parent, standalone)
    local p = CreateFrame("Frame", nil, parent)
    p:EnableMouse(true)
    p:Hide()

    if standalone then
        p:SetAllPoints(parent)
    else
        p:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -24)
        p:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -6, 4)
        p:SetFrameLevel(parent:GetFrameLevel() + 100)
        local bg = p:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetAtlas("character-panel-background")
        local shade = p:CreateTexture(nil, "BACKGROUND", nil, 1)
        shade:SetAllPoints()
        shade:SetColorTexture(0, 0, 0, 0.35)
    end

    p.Title = p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    p.Title:SetPoint("TOPLEFT", 12, standalone and -32 or -10)
    p.Title:SetText("Keybinds")

    p.Hint = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.Hint:SetPoint("TOPLEFT", p.Title, "BOTTOMLEFT", 0, -6)
    p.Hint:SetPoint("RIGHT", p, "RIGHT", -12, 0)
    p.Hint:SetJustifyH("LEFT")
    p.Hint:SetText("Choose which key is shown on each Cooldown Manager icon. Automatic prefers the main bar, then keys without Shift/Ctrl/Alt.")

    local scroll = CreateFrame("ScrollFrame", nil, p, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", p.Hint, "BOTTOMLEFT", -4, -10)
    scroll:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -26, 34)
    p.Scroll = scroll

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self, width) content:SetWidth(width) end)
    p.Content = content

    p.Empty = p:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    p.Empty:SetPoint("CENTER")
    p.Empty:SetText("No Essential or Utility cooldowns found.")

    local reset = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    reset:SetSize(150, 22)
    reset:SetPoint("BOTTOMLEFT", 10, 8)
    reset:SetText("Reset all to automatic")
    reset:SetScript("OnClick", function()
        SlashCmdList.SIMPLECDMKEYBINDS("reset")
    end)

    p:SetScript("OnShow", function()
        content:SetWidth(scroll:GetWidth())
        UpdateRows()
    end)
    return p
end

ns.OnRefreshed = UpdateRows

----------------------------------------------------------------------
-- Tab on the Cooldown Manager settings window
----------------------------------------------------------------------
local function RestoreBlizzardTabs()
    if not settings or not settings.TabButtons then return end
    for _, t in ipairs(settings.TabButtons) do
        if t.SetChecked then t:SetChecked(t.displayMode == settings.displayMode) end
    end
end

local function HidePanel()
    if tab then tab:SetChecked(false) end
    if panel and panel:IsShown() then
        panel:Hide()
        RestoreBlizzardTabs()
    end
end

local function ShowPanel()
    if settings and settings.TabButtons then
        for _, t in ipairs(settings.TabButtons) do
            if t.SetChecked then t:SetChecked(false) end
        end
    end
    if tab then tab:SetChecked(true) end
    panel:Show()
    UpdateRows()
end

function ns.AttachTab()
    if tab or not CooldownViewerSettings then return end
    settings = CooldownViewerSettings

    local ok, created = pcall(CreateFrame, "Frame", "SimpleCDMKeybindsTab", settings, "LargeSideTabButtonTemplate")
    if not ok or not created then return end
    tab = created
    tab.tooltipText = TAB_TOOLTIP
    tab.Icon:SetTexture(TAB_ICON)
    tab.Icon:SetSize(30, 30)
    tab.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    if tab.SelectedTexture then tab.SelectedTexture:Hide() end

    local buttons = settings.TabButtons
    local last = buttons and buttons[#buttons]
    if last then
        tab:SetPoint("TOP", last, "BOTTOM", 0, -3)
    else
        tab:SetPoint("TOPLEFT", settings, "TOPRIGHT", 0, -28)
    end

    tab:SetCustomOnMouseUpHandler(function(_, button, upInside)
        if button == "LeftButton" and upInside then ShowPanel() end
    end)

    panel = BuildPanel(settings, false)

    if settings.SetDisplayMode then
        hooksecurefunc(settings, "SetDisplayMode", HidePanel)
    end
    settings:HookScript("OnHide", HidePanel)
end

----------------------------------------------------------------------
-- /kb
----------------------------------------------------------------------
local standaloneWindow

local function OpenStandalone()
    if not standaloneWindow then
        local ok, f = pcall(CreateFrame, "Frame", "SimpleCDMKeybindsWindow", UIParent, "ButtonFrameTemplate")
        if ok then
            if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(f) end
            if f.SetTitle then f:SetTitle("Simple CDM Keybinds") end
        else
            f = CreateFrame("Frame", "SimpleCDMKeybindsWindow", UIParent)
            local bg = f:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(0.05, 0.05, 0.05, 0.92)
        end
        f:SetFrameStrata("DIALOG")
        f:SetSize(420, 560)
        f:SetPoint("CENTER")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        tinsert(UISpecialFrames, "SimpleCDMKeybindsWindow")
        panel = BuildPanel(f, true)
        standaloneWindow = f
    end
    standaloneWindow:Show()
    panel:Show()
end

function ns.OpenPanel()
    ns.AttachTab()
    if not tab then
        OpenStandalone()
        return
    end
    if not settings:IsShown() then
        if InCombatLockdown() then
            ns.Say("Can't open the Cooldown Manager settings in combat.")
            return
        end
        if settings.ShowUIPanel then settings:ShowUIPanel(false) else ShowUIPanel(settings) end
    end
    ShowPanel()
end
