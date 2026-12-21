local _, ns = ...

local BuffGrid = {}
ns.BuffGrid = BuffGrid

local API = ns.API
local Data = ns.Data
local Scanner = ns.Scanner

local TOOLTIP_BG = "Interface\\Tooltips\\UI-Tooltip-Background"
local TOOLTIP_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
local STATUSBAR_TEX = "Interface\\TargetingFrame\\UI-StatusBar"
local HIGHLIGHT_TEX = "Interface\\Buttons\\ButtonHilight-Square"
local MAX_TILES = 40
local unpack = _G.unpack or table.unpack

local function SetSafeFont(fs, size)
    if fs._pbfFontSize == size then return end
    fs._pbfFontSize = size
    local fontPath = fs:GetFont()
    if not fontPath then
        fontPath = _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    end
    fs:SetFont(fontPath, size, "OUTLINE")
end

local function SetAttrIfChanged(btn, key, val)
    if btn._pbfAttrs == nil then btn._pbfAttrs = {} end
    if btn._pbfAttrs[key] ~= val then
        btn._pbfAttrs[key] = val
        btn:SetAttribute(key, val)
    end
end

local mainFrame = nil
local headerFrame = nil
local auraButton = nil
local rfButton = nil
local autoButton = nil
local lockBtn = nil
local configBtn = nil
local collapseBtn = nil
local titleText = nil
local counterText = nil
local testBadge = nil
local gridContainer = nil
local minimapButton = nil

local tiles = {}
local currentEntries = {}
local currentAuraInfo = nil
local currentRFInfo = nil
local pendingSecureRefresh = false
local collapsed = false
local pulseTimer = 0
local allGreenState = false
local currentAlpha = 1.0

local STATE_COLORS = {
    NEEDS_BUFF = { bg = { 0.42, 0.08, 0.08, 0.92 }, border = { 0.88, 0.25, 0.22, 1.00 } },
    EXPIRING   = { bg = { 0.45, 0.28, 0.05, 0.92 }, border = { 0.95, 0.72, 0.16, 1.00 } },
    WRONG_BUFF = { bg = { 0.45, 0.32, 0.04, 0.92 }, border = { 0.98, 0.82, 0.14, 1.00 } },
    GREEN_MINE = { bg = { 0.08, 0.30, 0.14, 0.90 }, border = { 0.28, 0.78, 0.38, 0.95 } },
    GREEN_ALL  = { bg = { 0.06, 0.25, 0.16, 0.88 }, border = { 0.24, 0.72, 0.44, 0.90 } },
    NO_KNOWN   = { bg = { 0.14, 0.14, 0.16, 0.85 }, border = { 0.48, 0.44, 0.38, 0.80 } },
    DEAD       = { bg = { 0.09, 0.09, 0.11, 0.76 }, border = { 0.34, 0.32, 0.30, 0.70 } },
    OFFLINE    = { bg = { 0.09, 0.09, 0.11, 0.62 }, border = { 0.28, 0.27, 0.25, 0.60 } },
}

local function FormatShortDuration(seconds)
    if not seconds or seconds <= 0 then return "" end
    if seconds >= 3600 then
        return math.floor(seconds / 3600 + 0.5) .. "h"
    elseif seconds >= 60 then
        return math.floor(seconds / 60) .. "m"
    else
        return math.floor(seconds) .. "s"
    end
end

local function CreateBorderFrame(parent, edgeSize, inset)
    local pad = inset or 2
    parent:SetBackdrop({
        bgFile = TOOLTIP_BG,
        edgeFile = TOOLTIP_BORDER,
        tile = true,
        tileSize = 16,
        edgeSize = edgeSize or 8,
        insets = { left = pad, right = pad, top = pad, bottom = pad },
    })
end

local function AddBlizzardSheen(parent, r, g, b, a)
    local tex = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
    tex:SetTexture(STATUSBAR_TEX)
    tex:SetPoint("TOPLEFT", 2, -2)
    tex:SetPoint("BOTTOMRIGHT", -2, 2)
    tex:SetVertexColor(r or 0.20, g or 0.18, b or 0.15, a or 0.35)
    return tex
end

local function SavePosition()
    if not mainFrame or not PaladinBuffsForeverDB then return end
    local point, _, relPoint, x, y = mainFrame:GetPoint(1)
    if point and x and y then
        PaladinBuffsForeverDB.position = {
            point = point,
            relPoint = relPoint or point,
            x = x,
            y = y,
        }
    end
end

function BuffGrid:RestorePosition()
    if not mainFrame then return end
    local pos = PaladinBuffsForeverDB and PaladinBuffsForeverDB.position
    mainFrame:ClearAllPoints()
    if pos and pos.point and pos.x and pos.y then
        mainFrame:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x, pos.y)
    else
        mainFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    end
end

function BuffGrid:ResetPosition()
    if InCombatLockdown() then return end
    if PaladinBuffsForeverDB then
        PaladinBuffsForeverDB.position = nil
    end
    self:RestorePosition()
end

local function CyclePreferredAura(delta)
    local db = PaladinBuffsForeverDB
    if not db or not db.settings then return end
    if (db.settings.auraMode or "AUTO") == "AUTO" then
        db.settings.auraMode = "MANUAL"
        db.settings.preferredAura = "ANY"
    else
        local choices = { "AUTO_SWITCH", "ANY" }
        for _, key in ipairs(Data.AURA_ORDER) do
            if key ~= "ANY" and Scanner.knownAuras[key] then
                choices[#choices + 1] = key
            end
        end
        local cur = db.settings.preferredAura or "ANY"
        local idx = 2
        for i, k in ipairs(choices) do
            if k == cur then idx = i break end
        end
        local nextIdx = ((idx - 1 + delta) % #choices) + 1
        if choices[nextIdx] == "AUTO_SWITCH" then
            db.settings.auraMode = "AUTO"
        else
            db.settings.preferredAura = choices[nextIdx]
        end
    end
    BuffGrid:Refresh()
    if ns.ConfigFrame and ns.ConfigFrame.RefreshValues then
        ns.ConfigFrame:RefreshValues()
    end
end

local function CreateHeaderButton(parent, width, height, labelText)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, height)
    CreateBorderFrame(btn, 6, 1)
    btn:SetBackdropColor(0.16, 0.13, 0.10, 0.92)
    btn:SetBackdropBorderColor(0.66, 0.58, 0.42, 0.90)
    AddBlizzardSheen(btn, 0.24, 0.20, 0.15, 0.45)
    btn:SetHighlightTexture(HIGHLIGHT_TEX, "ADD")
    local hl = btn:GetHighlightTexture()
    if hl then hl:SetAlpha(0.50) end
    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("CENTER")
    fs:SetText(labelText or "")
    btn.label = fs
    btn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.66, 0.58, 0.42, 0.90)
    end)
    return btn
end

local function CreateTile(index)
    local btn = CreateFrame("Button", "PBFUnitButton" .. index, gridContainer, "SecureActionButtonTemplate, BackdropTemplate")
    btn:RegisterForClicks("AnyUp", "AnyDown")
    btn:SetAttribute("useOnKeyDown", false)
    btn:SetSize(24, 24)
    CreateBorderFrame(btn, 6, 1)
    btn:SetBackdropColor(0.10, 0.10, 0.12, 0.88)
    btn:SetBackdropBorderColor(0.48, 0.44, 0.38, 0.90)
    AddBlizzardSheen(btn, 0.18, 0.18, 0.20, 0.30)
    btn:SetHighlightTexture(HIGHLIGHT_TEX, "ADD")
    local hl = btn:GetHighlightTexture()
    if hl then hl:SetAlpha(0.50) end

    local classBar = btn:CreateTexture(nil, "OVERLAY")
    classBar:SetPoint("TOPLEFT", 2, -2)
    classBar:SetPoint("TOPRIGHT", -2, -2)
    classBar:SetHeight(2)
    classBar:SetTexture(STATUSBAR_TEX)
    btn.classBar = classBar

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(14, 14)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = icon

    local checkBadge = btn:CreateTexture(nil, "OVERLAY")
    checkBadge:SetSize(9, 9)
    checkBadge:SetPoint("BOTTOMRIGHT", -1, 1)
    checkBadge:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    checkBadge:Hide()
    btn.checkBadge = checkBadge

    local timerText = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    timerText:SetPoint("TOPLEFT", 2, -4)
    SetSafeFont(timerText, 7)
    timerText:SetTextColor(0.95, 0.95, 0.95)
    btn.timerText = timerText

    local nameText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameText:SetPoint("BOTTOMLEFT", 1, 1)
    nameText:SetPoint("BOTTOMRIGHT", -1, 1)
    SetSafeFont(nameText, 7)
    nameText:SetJustifyH("CENTER")
    nameText:SetWordWrap(false)
    btn.nameText = nameText

    -- Mini buff pips: text letters on larger tiles, 3x3 colored dots on compact tiles
    btn.pips = {}
    btn.dotPips = {}
    for p = 1, 3 do
        local pip = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        SetSafeFont(pip, 8)
        pip:SetPoint("TOPRIGHT", -2 - ((3 - p) * 7), -4)
        btn.pips[p] = pip

        local dot = btn:CreateTexture(nil, "OVERLAY")
        dot:SetSize(3, 3)
        dot:SetPoint("TOPRIGHT", -2 - ((3 - p) * 4), -4)
        dot:SetColorTexture(1, 1, 1, 1)
        btn.dotPips[p] = dot
    end

    btn:SetScript("PreClick", function(self, mouseBtn, down)
        if not down then return end
        local e = self.entry
        if not e or e.isSimulated or not e.unit then return end
        local isGreen = (e.state == "GREEN_MINE" or e.state == "GREEN_ALL")
        if isGreen and not IsShiftKeyDown() then return end
        local spell = (mouseBtn == "RightButton") and (e.rightSpell or e.leftSpell) or e.leftSpell
        if spell then
            Scanner:NoteCastIntent(e.unit, spell)
        end
    end)

    btn:SetScript("PostClick", function(self)
        if self.entry then
            C_Timer.After(0.25, function()
                BuffGrid:Refresh()
            end)
        end
    end)

    btn:SetScript("OnEnter", function(self)
        local e = self.entry
        if not e then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local cMeta = Data.CLASS_META[e.classFile]
        local cc = cMeta and cMeta.color or { 1, 1, 1 }
        local roleStr = e.role and (" - " .. Data.GetRoleDisplayName(e.role)) or ""
        GameTooltip:AddLine(string.format("%s (%s%s)", e.name, Data.GetClassDisplayName(e.classFile), roleStr), cc[1], cc[2], cc[3])

        local statusStr = ns.T("STATUS_" .. (e.state == "GREEN_MINE" and "BUFFED_ME" or e.state == "GREEN_ALL" and "ALL_BUFFED" or e.state))
        if e.state == "GREEN_MINE" or e.state == "GREEN_ALL" then
            GameTooltip:AddLine(statusStr, 0.25, 0.92, 0.48)
        elseif e.state == "EXPIRING" or e.state == "WRONG_BUFF" then
            GameTooltip:AddLine(statusStr, 1.0, 0.78, 0.20)
        elseif e.state == "NEEDS_BUFF" then
            GameTooltip:AddLine(statusStr, 1.0, 0.30, 0.30)
        else
            GameTooltip:AddLine(statusStr, 0.65, 0.65, 0.70)
        end

        if e.inRange == false then
            GameTooltip:AddLine(ns.T("OUT_OF_RANGE"), 0.95, 0.45, 0.25)
        end

        GameTooltip:AddLine(" ")
        local prioNames = {}
        for _, bk in ipairs(e.priorities or {}) do
            if bk ~= "NONE" then
                prioNames[#prioNames + 1] = Data.GetBuffDisplayName(bk)
            end
        end
        GameTooltip:AddLine(ns.T("PRIORITIES_LABEL") .. " " .. table.concat(prioNames, " -> "), 0.80, 0.84, 0.92)

        GameTooltip:AddLine(ns.T("ACTIVE_BUFFS_LABEL"), 0.80, 0.84, 0.92)
        local anyBuff = false
        for _, bk in ipairs(Data.BUFF_ORDER) do
            local bData = e.activeBuffs and e.activeBuffs[bk]
            if bData then
                anyBuff = true
                local who = bData.byPlayer and ("|cff44ee77" .. ns.T("CAST_BY_YOU") .. "|r")
                    or ("|cffaaaaaa" .. ns.T("CAST_BY_OTHER") .. "|r")
                local dur = bData.remaining and (" (" .. FormatShortDuration(bData.remaining) .. ")") or ""
                GameTooltip:AddLine("  • " .. Data.GetBuffDisplayName(bk) .. dur .. " — " .. who, 1, 1, 1)
            end
        end
        if not anyBuff then
            GameTooltip:AddLine("  " .. ns.T("NONE_ACTIVE"), 0.55, 0.55, 0.60)
        end

        if (e.state == "NEEDS_BUFF" or e.state == "EXPIRING" or e.state == "WRONG_BUFF") and e.leftSpell then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(ns.T("NEXT_CAST_LEFT", e.leftDisplay or e.leftSpell), 0.35, 0.90, 1.0)
            if e.rightSpell and e.rightSpell ~= e.leftSpell then
                GameTooltip:AddLine(ns.T("NEXT_CAST_RIGHT", e.rightDisplay or e.rightSpell), 0.75, 0.85, 1.0)
            end
        elseif (e.state == "GREEN_MINE" or e.state == "GREEN_ALL") then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(ns.T("ALREADY_GREEN_TIP"), 0.50, 0.88, 0.60, true)
        end

        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    btn:Hide()
    return btn
end

local function BuildMainFrame()
    if mainFrame then return end

    mainFrame = CreateFrame("Frame", "PaladinBuffsForeverFrame", UIParent, "BackdropTemplate")
    mainFrame:SetSize(236, 68)
    mainFrame:SetFrameStrata("MEDIUM")
    mainFrame:SetClampedToScreen(true)
    mainFrame:EnableMouse(true)
    mainFrame:SetMovable(true)
    mainFrame:RegisterForDrag("LeftButton")
    CreateBorderFrame(mainFrame, 10, 3)
    mainFrame:SetBackdropColor(0.05, 0.05, 0.07, 0.88)
    mainFrame:SetBackdropBorderColor(0.72, 0.64, 0.48, 0.95)

    mainFrame:SetScript("OnDragStart", function(self)
        local locked = PaladinBuffsForeverDB and PaladinBuffsForeverDB.settings and PaladinBuffsForeverDB.settings.locked
        if not locked and not InCombatLockdown() then
            self:StartMoving()
        end
    end)
    mainFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition()
    end)

    -- Compact Header Bar
    headerFrame = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
    headerFrame:SetPoint("TOPLEFT", 3, -3)
    headerFrame:SetPoint("TOPRIGHT", -3, -3)
    headerFrame:SetHeight(22)
    CreateBorderFrame(headerFrame, 6, 1)
    headerFrame:SetBackdropColor(0.11, 0.10, 0.09, 0.92)
    headerFrame:SetBackdropBorderColor(0.56, 0.49, 0.38, 0.85)
    AddBlizzardSheen(headerFrame, 0.22, 0.19, 0.14, 0.42)

    titleText = headerFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    titleText:SetPoint("LEFT", headerFrame, "LEFT", 5, 0)
    SetSafeFont(titleText, 9)
    titleText:SetText("|cffffd100PBF|r")

    counterText = headerFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    counterText:SetPoint("LEFT", titleText, "RIGHT", 4, 0)
    SetSafeFont(counterText, 9)
    counterText:SetText("0/0")

    -- Compact Aura Status Secure Button (Red alert when aura is missing/unrenewed!)
    auraButton = CreateFrame("Button", "PBFAuraButton", headerFrame, "SecureActionButtonTemplate, BackdropTemplate")
    auraButton:RegisterForClicks("AnyUp", "AnyDown")
    auraButton:SetAttribute("useOnKeyDown", false)
    auraButton:SetSize(70, 17)
    auraButton:SetPoint("LEFT", headerFrame, "LEFT", 60, 0)
    auraButton:EnableMouseWheel(true)
    CreateBorderFrame(auraButton, 6, 1)
    auraButton:SetBackdropColor(0.08, 0.32, 0.16, 0.92)
    auraButton:SetBackdropBorderColor(0.28, 0.78, 0.38, 0.90)
    AddBlizzardSheen(auraButton, 0.22, 0.22, 0.22, 0.35)
    auraButton:SetHighlightTexture(HIGHLIGHT_TEX, "ADD")
    local auraHL = auraButton:GetHighlightTexture()
    if auraHL then auraHL:SetAlpha(0.45) end

    local auraIcon = auraButton:CreateTexture(nil, "ARTWORK")
    auraIcon:SetSize(13, 13)
    auraIcon:SetPoint("LEFT", 2, 0)
    auraIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    auraIcon:SetTexture(Data.AURAS.DEVOTION.icon)
    auraButton.icon = auraIcon

    local auraLabel = auraButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    auraLabel:SetPoint("LEFT", auraIcon, "RIGHT", 3, 0)
    auraLabel:SetPoint("RIGHT", -2, 0)
    SetSafeFont(auraLabel, 8)
    auraLabel:SetJustifyH("LEFT")
    auraLabel:SetWordWrap(false)
    auraButton.label = auraLabel

    auraButton:SetScript("PreClick", function(_, button, down)
        if not down or button == "RightButton" then return end
        if currentAuraInfo and currentAuraInfo.castSpellName then
            Scanner:NoteCastIntent("player", currentAuraInfo.castSpellName)
        end
    end)

    auraButton:SetScript("PostClick", function(_, button)
        if button == "RightButton" then
            CyclePreferredAura(1)
        else
            C_Timer.After(0.25, function()
                BuffGrid:Refresh()
            end)
        end
    end)
    auraButton:SetScript("OnMouseWheel", function(_, delta)
        CyclePreferredAura(delta > 0 and -1 or 1)
    end)
    auraButton:SetScript("OnEnter", function(self)
        if not currentAuraInfo then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(ns.T("AURA_TOOLTIP_TITLE"), 1.0, 0.82, 0.0)
        local modeText = (currentAuraInfo.mode == "MANUAL") and ns.T("AURA_MODE_MANUAL") or ns.T("AURA_MODE_AUTO")
        GameTooltip:AddLine(ns.T("CFG_AURA_MODE") .. ": " .. modeText, 0.85, 0.88, 0.95)
        local myName = currentAuraInfo.activeKey and Data.GetAuraDisplayName(currentAuraInfo.activeKey) or ns.T("NONE_ACTIVE")
        GameTooltip:AddLine(ns.T("AURA_TOOLTIP_MINE", myName), 1, 1, 1)

        if currentAuraInfo.otherAuras and next(currentAuraInfo.otherAuras) then
            GameTooltip:AddLine(ns.T("AURA_TOOLTIP_GROUP"), 0.80, 0.84, 0.92)
            for k, info in pairs(currentAuraInfo.otherAuras) do
                GameTooltip:AddLine("  • " .. Data.GetAuraDisplayName(k) .. " (" .. (info.byName or "?") .. ")", 0.75, 0.85, 1.0)
            end
        end

        if currentAuraInfo.mode ~= "MANUAL" and currentAuraInfo.priorities then
            local pNames = {}
            for _, k in ipairs(currentAuraInfo.priorities) do
                if k and k ~= "NONE" then
                    pNames[#pNames + 1] = Data.GetAuraDisplayName(k)
                end
            end
            GameTooltip:AddLine(ns.T("PRIORITIES_LABEL") .. " " .. table.concat(pNames, " -> "), 0.72, 0.76, 0.85, true)
        end

        local targetName = currentAuraInfo.targetKey and Data.GetAuraDisplayName(currentAuraInfo.targetKey) or "?"
        GameTooltip:AddLine(" ")
        if currentAuraInfo.state == "MISSING" then
            GameTooltip:AddLine(ns.T("AURA_TOOLTIP_MISSING", targetName), 1.0, 0.25, 0.25, true)
        elseif currentAuraInfo.state == "SWAP" then
            GameTooltip:AddLine(ns.T("AURA_TOOLTIP_SWAP", targetName), 1.0, 0.45, 0.20, true)
        elseif currentAuraInfo.state == "OTHER" then
            GameTooltip:AddLine(ns.T("AURA_TOOLTIP_OTHER"), 1.0, 0.65, 0.20, true)
        else
            GameTooltip:AddLine(ns.T("AURA_TOOLTIP_OK"), 0.25, 0.92, 0.45, true)
        end
        GameTooltip:AddLine(ns.T("AURA_TOOLTIP_CONTROLS"), 0.75, 0.80, 0.88)
        GameTooltip:Show()
    end)
    auraButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Compact Righteous Fury Secure Button (auto-shown when Tank role/spec detected)
    rfButton = CreateFrame("Button", "PBFRFButton", headerFrame, "SecureActionButtonTemplate, BackdropTemplate")
    rfButton:RegisterForClicks("AnyUp", "AnyDown")
    rfButton:SetAttribute("useOnKeyDown", false)
    rfButton:SetSize(42, 17)
    rfButton:SetPoint("LEFT", auraButton, "RIGHT", 3, 0)
    CreateBorderFrame(rfButton, 6, 1)
    rfButton:SetBackdropColor(0.08, 0.32, 0.16, 0.92)
    rfButton:SetBackdropBorderColor(0.28, 0.78, 0.38, 0.90)
    AddBlizzardSheen(rfButton, 0.22, 0.22, 0.22, 0.35)
    rfButton:SetHighlightTexture(HIGHLIGHT_TEX, "ADD")
    local rfHL = rfButton:GetHighlightTexture()
    if rfHL then rfHL:SetAlpha(0.45) end

    local rfIcon = rfButton:CreateTexture(nil, "ARTWORK")
    rfIcon:SetSize(13, 13)
    rfIcon:SetPoint("LEFT", 2, 0)
    rfIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    rfIcon:SetTexture("Interface\\Icons\\Spell_Holy_SealOfFury")
    rfButton.icon = rfIcon

    local rfLabel = rfButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rfLabel:SetPoint("LEFT", rfIcon, "RIGHT", 2, 0)
    rfLabel:SetPoint("RIGHT", -2, 0)
    SetSafeFont(rfLabel, 8)
    rfLabel:SetJustifyH("LEFT")
    rfLabel:SetWordWrap(false)
    rfButton.label = rfLabel

    rfButton:SetScript("PreClick", function(_, button, down)
        if not down or button == "RightButton" then return end
        if currentRFInfo and currentRFInfo.castSpellName then
            Scanner:NoteCastIntent("player", currentRFInfo.castSpellName)
        end
    end)
    rfButton:SetScript("PostClick", function()
        C_Timer.After(0.25, function()
            BuffGrid:Refresh()
        end)
    end)
    rfButton:SetScript("OnEnter", function(self)
        if not currentRFInfo then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(ns.T("RF_TOOLTIP_TITLE"), 1.0, 0.82, 0.0)
        if currentRFInfo.state == "MISSING" or currentRFInfo.state == "EXPIRING" then
            GameTooltip:AddLine(ns.T("RF_TOOLTIP_MISSING"), 1.0, 0.28, 0.28, true)
        else
            local dur = currentRFInfo.remaining and (" (" .. FormatShortDuration(currentRFInfo.remaining) .. ")") or ""
            GameTooltip:AddLine(ns.T("RF_TOOLTIP_OK") .. dur, 0.25, 0.92, 0.45, true)
        end
        GameTooltip:Show()
    end)
    rfButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rfButton:Hide()

    -- Header action buttons (right side)
    collapseBtn = CreateHeaderButton(headerFrame, 16, 17, "-")
    collapseBtn:SetPoint("RIGHT", -3, 0)
    SetSafeFont(collapseBtn.label, 9)
    collapseBtn:SetScript("OnClick", function()
        collapsed = not collapsed
        collapseBtn.label:SetText(collapsed and "+" or "-")
        BuffGrid:Refresh()
    end)

    configBtn = CreateHeaderButton(headerFrame, 20, 17, "Cfg")
    configBtn:SetPoint("RIGHT", collapseBtn, "LEFT", -2, 0)
    SetSafeFont(configBtn.label, 8)
    configBtn:SetScript("OnClick", function()
        if ns.ConfigFrame then
            ns.ConfigFrame:Toggle()
        end
    end)

    lockBtn = CreateHeaderButton(headerFrame, 16, 17, "U")
    lockBtn:SetPoint("RIGHT", configBtn, "LEFT", -2, 0)
    SetSafeFont(lockBtn.label, 8)
    lockBtn:SetScript("OnClick", function()
        if PaladinBuffsForeverDB and PaladinBuffsForeverDB.settings then
            PaladinBuffsForeverDB.settings.locked = not PaladinBuffsForeverDB.settings.locked
            BuffGrid:Refresh()
            if ns.ConfigFrame and ns.ConfigFrame.RefreshValues then
                ns.ConfigFrame:RefreshValues()
            end
        end
    end)

    -- Smart Auto-Buff Secure Button
    autoButton = CreateFrame("Button", "PBFAutoBuffButton", headerFrame, "SecureActionButtonTemplate, BackdropTemplate")
    autoButton:RegisterForClicks("AnyUp", "AnyDown")
    autoButton:SetAttribute("useOnKeyDown", false)
    autoButton:SetSize(32, 17)
    autoButton:SetPoint("RIGHT", lockBtn, "LEFT", -3, 0)
    CreateBorderFrame(autoButton, 6, 1)
    autoButton:SetBackdropColor(0.16, 0.14, 0.12, 0.95)
    autoButton:SetBackdropBorderColor(0.66, 0.58, 0.42, 0.90)
    AddBlizzardSheen(autoButton, 0.24, 0.22, 0.18, 0.38)
    autoButton:SetHighlightTexture(HIGHLIGHT_TEX, "ADD")
    local autoHL = autoButton:GetHighlightTexture()
    if autoHL then autoHL:SetAlpha(0.45) end
    local autoLabel = autoButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    autoLabel:SetPoint("CENTER")
    SetSafeFont(autoLabel, 8)
    autoLabel:SetText(ns.T("AUTO_BUFF"))
    autoButton.label = autoLabel
    autoButton:SetScript("PreClick", function(self, _, down)
        if not down then return end
        if self.targetUnit and self.targetSpell then
            Scanner:NoteCastIntent(self.targetUnit, self.targetSpell)
        end
    end)

    autoButton:SetScript("PostClick", function()
        C_Timer.After(0.25, function()
            BuffGrid:Refresh()
        end)
    end)
    autoButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(ns.T("AUTO_BUFF"), 0.42, 0.72, 1.0)
        GameTooltip:AddLine(ns.T("AUTO_TOOLTIP"), 1, 1, 1, true)
        if self.targetName and (self.targetDisplay or self.targetSpell) then
            GameTooltip:AddLine(string.format("-> %s: %s", self.targetName, self.targetDisplay or self.targetSpell), 0.35, 0.95, 0.55)
        else
            GameTooltip:AddLine(ns.T("AUTO_NONE"), 0.45, 0.90, 0.55)
        end
        if next(Scanner.knownGreater) then
            local sym = Scanner:GetSymbolCount()
            GameTooltip:AddLine(ns.T("SYMBOLS_REMAINING", sym), sym > 0 and 0.80 or 1.0, sym > 0 and 0.85 or 0.35, sym > 0 and 0.95 or 0.35)
        end
        GameTooltip:Show()
    end)
    autoButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

    testBadge = headerFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    testBadge:SetPoint("BOTTOM", headerFrame, "TOP", 0, 2)
    testBadge:SetText("|cffffcc00[TEST MODE]|r")
    testBadge:Hide()

    -- Grid Container
    gridContainer = CreateFrame("Frame", nil, mainFrame)
    gridContainer:SetPoint("TOPLEFT", headerFrame, "BOTTOMLEFT", 2, -2)
    gridContainer:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -5, 5)

    for i = 1, MAX_TILES do
        tiles[i] = CreateTile(i)
    end

    -- Subtle pulse animation for missing Aura alert + smooth auto-fade when everything is green
    mainFrame:SetScript("OnUpdate", function(_, elapsed)
        pulseTimer = pulseTimer + elapsed
        if currentAuraInfo and (currentAuraInfo.state == "MISSING" or currentAuraInfo.state == "SWAP" or currentAuraInfo.state == "OTHER") then
            local pulse = 0.55 + 0.45 * math.abs(math.sin(pulseTimer * 4.0))
            auraButton:SetBackdropBorderColor(1.0, 0.20 * pulse, 0.20 * pulse, 1.0)
            auraButton:SetBackdropColor(0.55 + 0.25 * pulse, 0.08, 0.10, 0.96)
        end
        if currentRFInfo and currentRFInfo.visible and (currentRFInfo.state == "MISSING" or currentRFInfo.state == "EXPIRING") then
            local pulse = 0.55 + 0.45 * math.abs(math.sin(pulseTimer * 4.0))
            rfButton:SetBackdropBorderColor(1.0, 0.20 * pulse, 0.20 * pulse, 1.0)
            rfButton:SetBackdropColor(0.55 + 0.25 * pulse, 0.08, 0.10, 0.96)
        end

        local fadeEnabled = PaladinBuffsForeverDB and PaladinBuffsForeverDB.settings and PaladinBuffsForeverDB.settings.fadeWhenAllGreen
        local wantFade = fadeEnabled and allGreenState
        if wantFade or currentAlpha < 0.999 then
            local hovered = wantFade and mainFrame:IsMouseOver() or false
            local targetAlpha = (wantFade and not hovered) and 0.25 or 1.0
            if math.abs(currentAlpha - targetAlpha) > 0.01 then
                local step = math.min(1, elapsed * 6.0)
                currentAlpha = currentAlpha + (targetAlpha - currentAlpha) * step
                mainFrame:SetAlpha(currentAlpha)
            elseif currentAlpha ~= targetAlpha then
                currentAlpha = targetAlpha
                mainFrame:SetAlpha(currentAlpha)
            end
        end
    end)
end

function BuffGrid:UpdateAuraDisplay()
    if not auraButton then return end
    local info = Scanner:ScanPlayerAura()
    currentAuraInfo = info

    auraButton.icon:SetTexture(info.castIcon or Data.AURAS.DEVOTION.icon)

    if info.state == "MISSING" then
        auraButton.label:SetText(ns.T("AURA_MISSING"))
        auraButton.label:SetTextColor(1.0, 0.85, 0.85)
        auraButton:SetBackdropColor(0.75, 0.10, 0.12, 0.96)
        auraButton:SetBackdropBorderColor(1.0, 0.25, 0.25, 1.0)
    elseif info.state == "SWAP" then
        auraButton.label:SetText(ns.T("AURA_SWAP"))
        auraButton.label:SetTextColor(1.0, 0.88, 0.72)
        auraButton:SetBackdropColor(0.75, 0.16, 0.10, 0.96)
        auraButton:SetBackdropBorderColor(1.0, 0.38, 0.18, 1.0)
    elseif info.state == "OTHER" then
        auraButton.label:SetText(ns.T("AURA_OTHER"))
        auraButton.label:SetTextColor(1.0, 0.85, 0.55)
        auraButton:SetBackdropColor(0.72, 0.14, 0.12, 0.96)
        auraButton:SetBackdropBorderColor(1.0, 0.35, 0.20, 1.0)
    else
        auraButton.label:SetText(ns.T("AURA_OK"))
        auraButton.label:SetTextColor(0.75, 1.0, 0.82)
        auraButton:SetBackdropColor(0.08, 0.36, 0.18, 0.92)
        auraButton:SetBackdropBorderColor(0.20, 0.85, 0.42, 0.95)
    end

    if not InCombatLockdown() then
        if info.castSpellName then
            auraButton:SetAttribute("type1", "spell")
            auraButton:SetAttribute("unit1", "player")
            auraButton:SetAttribute("spell1", info.castSpellName)
        else
            auraButton:SetAttribute("type1", nil)
            auraButton:SetAttribute("spell1", nil)
        end
    else
        pendingSecureRefresh = true
    end

    if rfButton then
        local rf = Scanner:ScanPlayerRF()
        currentRFInfo = rf
        rfButton.icon:SetTexture(rf.icon)
        if rf.state == "MISSING" then
            rfButton.label:SetText(ns.T("RF_MISSING"))
            rfButton.label:SetTextColor(1.0, 0.85, 0.85)
            rfButton:SetBackdropColor(0.75, 0.10, 0.12, 0.96)
            rfButton:SetBackdropBorderColor(1.0, 0.25, 0.25, 1.0)
        elseif rf.state == "EXPIRING" then
            rfButton.label:SetText(FormatShortDuration(rf.remaining))
            rfButton.label:SetTextColor(1.0, 0.88, 0.55)
            rfButton:SetBackdropColor(0.60, 0.36, 0.06, 0.95)
            rfButton:SetBackdropBorderColor(1.0, 0.72, 0.15, 1.0)
        else
            rfButton.label:SetText(rf.remaining and FormatShortDuration(rf.remaining) or ns.T("RF_SHORT"))
            rfButton.label:SetTextColor(0.75, 1.0, 0.82)
            rfButton:SetBackdropColor(0.08, 0.36, 0.18, 0.92)
            rfButton:SetBackdropBorderColor(0.20, 0.85, 0.42, 0.95)
        end

        if not InCombatLockdown() then
            rfButton:SetShown(rf.visible)
            if rf.visible and rf.castSpellName then
                rfButton:SetAttribute("type1", "spell")
                rfButton:SetAttribute("unit1", "player")
                rfButton:SetAttribute("spell1", rf.castSpellName)
            else
                rfButton:SetAttribute("type1", nil)
                rfButton:SetAttribute("spell1", nil)
            end
        else
            pendingSecureRefresh = true
        end
    end
end

function BuffGrid:ShouldShowMainFrame(entries)
    local db = PaladinBuffsForeverDB
    if not db or not db.settings then return false end
    if db.settings.hidden then return false end
    if db.settings.testMode then return true end
    if db.settings.onlyPaladin then
        local _, playerClass = UnitClass("player")
        if playerClass and playerClass ~= "PALADIN" then
            return false
        end
    end
    if #entries == 0 and not db.settings.showWhenSolo then return false end
    return true
end

function BuffGrid:Refresh()
    if not mainFrame then return end
    local db = PaladinBuffsForeverDB
    if not db or not db.settings then return end

    local settings = db.settings
    local inCombat = InCombatLockdown()

    self:UpdateAuraDisplay()
    local entries = Scanner:ScanRoster()
    currentEntries = entries

    local visible = self:ShouldShowMainFrame(entries)
    if not inCombat then
        mainFrame:SetShown(visible)
        mainFrame:SetScale(settings.scale or 1.0)
    else
        pendingSecureRefresh = true
    end

    testBadge:SetShown(settings.testMode and true or false)
    lockBtn.label:SetText(settings.locked and "L" or "U")
    autoButton.label:SetText(ns.T("AUTO_BUFF"))

    if not visible then return end

    local cols = math.max(1, math.min(20, settings.columns or 10))
    local tileSize = math.max(16, math.min(56, settings.tileSize or 24))
    local spacing = 2
    local showPips = settings.showPips ~= false
    local showTimer = settings.showTimer ~= false
    local showNames = (settings.showNames ~= false) and (tileSize >= 22)
    local hideGreen = settings.hideGreenInRaid and (IsInRaid() or settings.testMode)

    local greenCount, eligibleCount = 0, 0
    local nextAutoEntry = nil
    local displayEntries = {}

    for _, e in ipairs(entries) do
        local isGreen = (e.state == "GREEN_MINE" or e.state == "GREEN_ALL")
        if e.state ~= "DEAD" and e.state ~= "OFFLINE" then
            eligibleCount = eligibleCount + 1
            if isGreen then
                greenCount = greenCount + 1
            end
        end
        if not hideGreen or (e.state == "NEEDS_BUFF" or e.state == "EXPIRING" or e.state == "WRONG_BUFF") then
            displayEntries[#displayEntries + 1] = e
        end
    end

    local useTextPips = tileSize >= 32
    local iconSize = showNames and math.max(10, math.floor(tileSize * 0.50)) or math.max(12, tileSize - 8)
    local checkSize = math.max(7, math.floor(tileSize * 0.34))

    for i = 1, MAX_TILES do
        local btn = tiles[i]
        local e = displayEntries[i]
        if e and not collapsed then
            btn.entry = e
            local cMeta = Data.CLASS_META[e.classFile]
            local cc = cMeta and cMeta.color or { 0.7, 0.7, 0.7 }
            btn.classBar:SetVertexColor(cc[1], cc[2], cc[3], 1.0)

            local palette = STATE_COLORS[e.state] or STATE_COLORS.NO_KNOWN
            local isOutOfRange = (e.inRange == false and e.state ~= "DEAD" and e.state ~= "OFFLINE")
            if isOutOfRange then
                -- Grayish tile interior when out of range, keeping the state border (red if missing blessing)
                if e.state == "NEEDS_BUFF" then
                    btn:SetBackdropColor(0.22, 0.14, 0.14, 0.90)
                else
                    btn:SetBackdropColor(0.18, 0.18, 0.20, 0.90)
                end
            else
                btn:SetBackdropColor(unpack(palette.bg))
            end
            btn:SetBackdropBorderColor(unpack(palette.border))

            local isGreen = (e.state == "GREEN_MINE" or e.state == "GREEN_ALL")

            if btn._pbfIconSize ~= iconSize or btn._pbfShowNames ~= showNames then
                btn._pbfIconSize = iconSize
                btn._pbfShowNames = showNames
                btn.icon:SetSize(iconSize, iconSize)
                btn.icon:ClearAllPoints()
                btn.icon:SetPoint("CENTER", 0, showNames and 2 or -1)
                btn.checkBadge:SetSize(checkSize, checkSize)
            end
            if e.icon then
                btn.icon:SetTexture(e.icon)
                btn.icon:SetDesaturated(e.state == "DEAD" or e.state == "OFFLINE" or isOutOfRange)
                if isOutOfRange then
                    btn.icon:SetVertexColor(0.72, 0.72, 0.72, 1.0)
                else
                    btn.icon:SetVertexColor(1.0, 1.0, 1.0, 1.0)
                end
                btn.icon:Show()
            elseif cMeta then
                btn.icon:SetTexture(cMeta.icon)
                btn.icon:SetDesaturated(true)
                btn.icon:SetVertexColor(1.0, 1.0, 1.0, 1.0)
                btn.icon:Show()
            else
                btn.icon:Hide()
            end

            btn.checkBadge:SetShown(isGreen)

            if showNames then
                SetSafeFont(btn.nameText, tileSize >= 34 and 8 or 7)
                btn.nameText:SetText(e.shortName or "?")
                btn.nameText:SetTextColor(cc[1], cc[2], cc[3])
                btn.nameText:Show()
            else
                btn.nameText:Hide()
            end

            if showTimer and tileSize >= 28 and e.myRemaining and e.myRemaining > 0 then
                SetSafeFont(btn.timerText, tileSize >= 38 and 8 or 7)
                btn.timerText:SetText(FormatShortDuration(e.myRemaining))
                btn.timerText:Show()
            else
                btn.timerText:Hide()
            end

            for p = 1, 3 do
                local pip = btn.pips[p]
                local dot = btn.dotPips[p]
                local bKey = e.priorities and e.priorities[p]
                if showPips and bKey and bKey ~= "NONE" then
                    local bData = e.activeBuffs and e.activeBuffs[bKey]
                    local bMeta = Data.BUFFS[bKey]
                    local r, g, b, a
                    if bData then
                        if bData.byPlayer then
                            r, g, b, a = 0.28, 1.0, 0.45, 1.0
                        else
                            local bc = bMeta and bMeta.color or { 0.75, 0.85, 1.0 }
                            r, g, b, a = bc[1], bc[2], bc[3], 1.0
                        end
                    else
                        r, g, b, a = 0.35, 0.35, 0.42, 0.65
                    end
                    if useTextPips then
                        pip:SetText(Data.GetBuffShortTag(bKey))
                        pip:SetTextColor(r, g, b, a)
                        pip:Show()
                        dot:Hide()
                    else
                        dot:SetColorTexture(r, g, b, a)
                        dot:Show()
                        pip:Hide()
                    end
                else
                    pip:Hide()
                    dot:Hide()
                end
            end

            if e.state == "DEAD" or e.state == "OFFLINE" then
                btn:SetAlpha(0.50)
            elseif isOutOfRange then
                btn:SetAlpha(0.78)
            else
                btn:SetAlpha(1.0)
            end

            if not nextAutoEntry and (e.state == "NEEDS_BUFF" or e.state == "EXPIRING" or e.state == "WRONG_BUFF") and e.leftSpell and e.inRange ~= false then
                nextAutoEntry = e
            end

            if not inCombat then
                local col = (i - 1) % cols
                local row = math.floor((i - 1) / cols)
                if btn._pbfTileSize ~= tileSize or btn._pbfCol ~= col or btn._pbfRow ~= row then
                    btn._pbfTileSize = tileSize
                    btn._pbfCol = col
                    btn._pbfRow = row
                    btn:SetSize(tileSize, tileSize)
                    btn:ClearAllPoints()
                    btn:SetPoint("TOPLEFT", gridContainer, "TOPLEFT", col * (tileSize + spacing), -row * (tileSize + spacing))
                end

                if (e.state == "NEEDS_BUFF" or e.state == "EXPIRING" or e.state == "WRONG_BUFF") and e.leftSpell and not e.isSimulated then
                    SetAttrIfChanged(btn, "type1", "spell")
                    SetAttrIfChanged(btn, "unit1", e.unit)
                    SetAttrIfChanged(btn, "spell1", e.leftSpell)
                    SetAttrIfChanged(btn, "type2", "spell")
                    SetAttrIfChanged(btn, "unit2", e.unit)
                    SetAttrIfChanged(btn, "spell2", e.rightSpell or e.leftSpell)
                    SetAttrIfChanged(btn, "shift-type1", nil)
                    SetAttrIfChanged(btn, "shift-spell1", nil)
                elseif isGreen and e.leftSpell and not e.isSimulated then
                    -- Green tiles are protected on normal left-click so you don't overwrite; Shift+Left forces recast
                    SetAttrIfChanged(btn, "type1", nil)
                    SetAttrIfChanged(btn, "spell1", nil)
                    SetAttrIfChanged(btn, "type2", nil)
                    SetAttrIfChanged(btn, "spell2", nil)
                    SetAttrIfChanged(btn, "shift-type1", "spell")
                    SetAttrIfChanged(btn, "shift-unit1", e.unit)
                    SetAttrIfChanged(btn, "shift-spell1", e.leftSpell)
                else
                    SetAttrIfChanged(btn, "type1", nil)
                    SetAttrIfChanged(btn, "spell1", nil)
                    SetAttrIfChanged(btn, "type2", nil)
                    SetAttrIfChanged(btn, "spell2", nil)
                    SetAttrIfChanged(btn, "shift-type1", nil)
                    SetAttrIfChanged(btn, "shift-spell1", nil)
                end
                if not btn:IsShown() then btn:Show() end
            end
        else
            btn.entry = nil
            if not inCombat then
                btn:Hide()
            end
        end
    end

    -- Update counter text & overall all-green state for auto-fade
    counterText:SetText(string.format("%d/%d", greenCount, eligibleCount))
    local auraOK = currentAuraInfo and currentAuraInfo.state == "OK"
    local rfOK = not (currentRFInfo and currentRFInfo.visible) or (currentRFInfo.state == "OK")
    local rosterOK = (eligibleCount == 0) or (greenCount >= eligibleCount)
    allGreenState = auraOK and rfOK and rosterOK and (nextAutoEntry == nil)

    if eligibleCount > 0 and greenCount >= eligibleCount then
        counterText:SetTextColor(0.25, 0.92, 0.48)
    elseif greenCount == 0 and eligibleCount > 0 then
        counterText:SetTextColor(1.0, 0.32, 0.32)
    else
        counterText:SetTextColor(1.0, 0.80, 0.28)
    end

    -- Update Auto-Buff header button
    if nextAutoEntry then
        autoButton.targetUnit = nextAutoEntry.unit
        autoButton.targetName = nextAutoEntry.shortName
        autoButton.targetSpell = nextAutoEntry.leftSpell
        autoButton.targetDisplay = nextAutoEntry.leftDisplay or nextAutoEntry.leftSpell
        if nextAutoEntry.state == "NEEDS_BUFF" then
            autoButton:SetBackdropColor(0.55, 0.14, 0.16, 0.95)
            autoButton:SetBackdropBorderColor(1.0, 0.35, 0.35, 1.0)
        else
            autoButton:SetBackdropColor(0.45, 0.32, 0.04, 0.95)
            autoButton:SetBackdropBorderColor(0.98, 0.82, 0.14, 1.0)
        end
        if not inCombat and not nextAutoEntry.isSimulated then
            autoButton:SetAttribute("type1", "spell")
            autoButton:SetAttribute("unit1", nextAutoEntry.unit)
            autoButton:SetAttribute("spell1", nextAutoEntry.leftSpell)
        end
    else
        autoButton.targetUnit = nil
        autoButton.targetName = nil
        autoButton.targetSpell = nil
        autoButton.targetDisplay = nil
        autoButton:SetBackdropColor(0.08, 0.36, 0.18, 0.92)
        autoButton:SetBackdropBorderColor(0.20, 0.85, 0.42, 0.95)
        if not inCombat then
            autoButton:SetAttribute("type1", nil)
            autoButton:SetAttribute("spell1", nil)
        end
    end

    if not inCombat then
        local count = math.min(#displayEntries, MAX_TILES)
        local minHeaderWidth = (currentRFInfo and currentRFInfo.visible) and 284 or 238
        if count == 0 then
            mainFrame:SetSize(minHeaderWidth, 28)
            gridContainer:SetShown(false)
        else
            local usedCols = math.max(1, math.min(cols, count))
            local rows = math.max(1, math.ceil(count / cols))
            local gridWidth = usedCols * tileSize + math.max(0, usedCols - 1) * spacing + 10
            local finalWidth = math.max(minHeaderWidth, gridWidth)
            local finalHeight = collapsed and 28 or (27 + rows * tileSize + math.max(0, rows - 1) * spacing + 5)
            mainFrame:SetSize(finalWidth, finalHeight)
            gridContainer:SetShown(not collapsed)
        end
    end
end

function BuffGrid:OnCombatEnd()
    if pendingSecureRefresh then
        pendingSecureRefresh = false
        self:Refresh()
    end
end

function BuffGrid:ToggleVisibility()
    if InCombatLockdown() then return end
    local db = PaladinBuffsForeverDB
    if not db or not db.settings then return end
    db.settings.hidden = not db.settings.hidden
    self:Refresh()
end

function BuffGrid:UpdateMinimapPosition()
    if not minimapButton then return end
    local db = PaladinBuffsForeverDB or {}
    minimapButton:SetShown(not (db.settings and db.settings.showMinimap == false))
    local angle = math.rad(db.minimapAngle or 215)
    local radius = ((Minimap and Minimap:GetWidth()) or 140) / 2 + 5
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function BuffGrid:InitMinimapButton()
    if minimapButton or not Minimap then return end
    local btn = CreateFrame("Button", "PaladinBuffsForeverMinimapButton", Minimap)
    btn:SetSize(32, 32)
    btn:SetFrameStrata("MEDIUM")
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\PaladinBuffsForever\\Media\\Logo")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT")

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(ns.T("ADDON_TITLE"), 1.0, 0.82, 0.0)
        GameTooltip:AddLine(ns.T("MINIMAP_LINE1"), 1, 1, 1)
        GameTooltip:AddLine(ns.T("MINIMAP_LINE2"), 0.85, 0.85, 0.85)
        GameTooltip:AddLine(ns.T("MINIMAP_LINE3"), 0.70, 0.70, 0.70)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    btn:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            if ns.ConfigFrame then ns.ConfigFrame:Toggle() end
        else
            BuffGrid:ToggleVisibility()
        end
    end)

    local dragging = false
    btn:SetScript("OnDragStart", function() dragging = true end)
    btn:SetScript("OnDragStop", function()
        dragging = false
        BuffGrid:UpdateMinimapPosition()
    end)
    btn:SetScript("OnUpdate", function()
        if not dragging then return end
        local cx, cy = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        cx, cy = cx / scale, cy / scale
        local mx, my = Minimap:GetCenter()
        if cx and cy and mx and my and PaladinBuffsForeverDB then
            PaladinBuffsForeverDB.minimapAngle = math.deg(math.atan2(cy - my, cx - mx))
            BuffGrid:UpdateMinimapPosition()
        end
    end)

    minimapButton = btn
    self:UpdateMinimapPosition()
end

function BuffGrid:Init()
    BuildMainFrame()
    self:RestorePosition()
    self:InitMinimapButton()
    self:Refresh()
end
