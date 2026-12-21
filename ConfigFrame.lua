local _, ns = ...

local ConfigFrame = {}
ns.ConfigFrame = ConfigFrame

local Data = ns.Data
local unpack = _G.unpack or table.unpack
local TOOLTIP_BG = "Interface\\Tooltips\\UI-Tooltip-Background"
local TOOLTIP_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
local STATUSBAR_TEX = "Interface\\TargetingFrame\\UI-StatusBar"
local HIGHLIGHT_TEX = "Interface\\Buttons\\ButtonHilight-Square"

local frame = nil
local blizzPanel = nil
local settingsCategory = nil
local refreshCallbacks = {}

local PRIORITY_CHOICES = { "KINGS", "WISDOM", "MIGHT", "NONE" }

local function StylePanel(f, bgR, bgG, bgB, bgA, brR, brG, brB, brA, edgeSize, inset)
    local pad = inset or 2
    f:SetBackdrop({
        bgFile = TOOLTIP_BG,
        edgeFile = TOOLTIP_BORDER,
        tile = true,
        tileSize = 16,
        edgeSize = edgeSize or 10,
        insets = { left = pad, right = pad, top = pad, bottom = pad },
    })
    f:SetBackdropColor(bgR or 0.08, bgG or 0.08, bgB or 0.09, bgA or 0.94)
    f:SetBackdropBorderColor(brR or 0.64, brG or 0.56, brB or 0.42, brA or 0.90)
end

local function AddBlizzardSheen(f, r, g, b, a)
    local tex = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    tex:SetTexture(STATUSBAR_TEX)
    tex:SetPoint("TOPLEFT", 2, -2)
    tex:SetPoint("BOTTOMRIGHT", -2, 2)
    tex:SetVertexColor(r or 0.24, g or 0.20, b or 0.15, a or 0.35)
    return tex
end

local function MakePanelButton(parent, w, h, text, onClick)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(w, h)
    btn:SetNormalFontObject("GameFontNormalSmall")
    btn:SetText(text or " ")
    local fs = btn:GetFontString() or btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    btn.label = fs
    btn:SetScript("OnClick", onClick)
    return btn
end

local function MakeButton(parent, w, h, text, onClick)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(w, h)
    StylePanel(btn, 0.16, 0.13, 0.10, 0.94, 0.64, 0.56, 0.40, 0.92, 8, 2)
    AddBlizzardSheen(btn, 0.26, 0.20, 0.14, 0.40)
    btn:SetHighlightTexture(HIGHLIGHT_TEX, "ADD")
    local hl = btn:GetHighlightTexture()
    if hl then hl:SetAlpha(0.45) end
    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("CENTER")
    fs:SetText(text or "")
    btn.label = fs
    btn:SetScript("OnClick", onClick)
    btn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.64, 0.56, 0.40, 0.92)
    end)
    return btn
end

local function MakeCheckBox(parent, labelKey, getFn, setFn)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(22, 22)

    local fs = cb.Text or cb.text or cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetFontObject("GameFontHighlightSmall")
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    fs:SetText(ns.T(labelKey))
    cb.label = fs

    local function Sync()
        local checked = getFn() and true or false
        cb:SetChecked(checked)
        fs:SetText(ns.T(labelKey))
    end

    cb:SetScript("OnClick", function()
        setFn(not getFn())
        Sync()
        if ns.BuffGrid then ns.BuffGrid:Refresh() end
    end)

    refreshCallbacks[#refreshCallbacks + 1] = Sync
    Sync()
    return cb
end

local function MakeSlider(parent, labelKey, minVal, maxVal, step, isFloat, getFn, setFn)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(240, 42)

    local title = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", 0, 0)

    local valText = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    valText:SetPoint("TOPRIGHT", 0, 0)

    local slider = CreateFrame("Slider", nil, holder, "BackdropTemplate")
    slider:SetPoint("BOTTOMLEFT", 0, 2)
    slider:SetPoint("BOTTOMRIGHT", 0, 2)
    slider:SetHeight(14)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    StylePanel(slider, 0.09, 0.08, 0.07, 0.95, 0.58, 0.50, 0.36, 0.90, 6, 2)

    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(24, 24)
    thumb:SetTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetThumbTexture(thumb)

    local ignoreChange = false
    local function FormatVal(v)
        return isFloat and string.format("%.2f", v) or tostring(math.floor(v + 0.5))
    end

    local function Sync()
        ignoreChange = true
        local v = getFn()
        slider:SetValue(v)
        title:SetText(ns.T(labelKey))
        valText:SetText(FormatVal(v))
        ignoreChange = false
    end

    slider:SetScript("OnValueChanged", function(_, v)
        if ignoreChange then return end
        local rounded = isFloat and (math.floor(v * 20 + 0.5) / 20) or math.floor(v + 0.5)
        valText:SetText(FormatVal(rounded))
        setFn(rounded)
        if ns.BuffGrid then ns.BuffGrid:Refresh() end
    end)

    refreshCallbacks[#refreshCallbacks + 1] = Sync
    Sync()
    return holder
end

local function CycleValue(list, current)
    for i, v in ipairs(list) do
        if v == current then
            return list[(i % #list) + 1]
        end
    end
    return list[1]
end

local function BuildPrioritiesTab(panel)
    local desc = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", 12, -10)
    desc:SetPoint("TOPRIGHT", -12, -10)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(true)
    desc:SetTextColor(0.82, 0.86, 0.94)

    local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -4)
    hint:SetPoint("TOPRIGHT", desc, "BOTTOMRIGHT", 0, -4)
    hint:SetJustifyH("LEFT")

    local scrollFrame = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 8, -54)
    scrollFrame:SetPoint("BOTTOMRIGHT", -28, 40)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(506, 100)
    scrollFrame:SetScrollChild(content)

    local rows = {}
    local rowEntries = {}
    for _, classFile in ipairs(Data.CLASS_ORDER) do
        local roles = Data.CLASS_ROLES[classFile] or { "DAMAGER" }
        for _, role in ipairs(roles) do
            rowEntries[#rowEntries + 1] = {
                classFile = classFile,
                role = role,
                prioKey = Data.GetPriorityKey(classFile, role),
            }
        end
    end

    for idx, info in ipairs(rowEntries) do
        local classFile = info.classFile
        local role = info.role
        local prioKey = info.prioKey

        local row = CreateFrame("Frame", nil, content, "BackdropTemplate")
        row:SetPoint("TOPLEFT", 4, -(idx - 1) * 32)
        row:SetPoint("TOPRIGHT", -4, -(idx - 1) * 32)
        row:SetHeight(28)
        StylePanel(row, 0.12, 0.11, 0.10, 0.90, 0.48, 0.42, 0.32, 0.78, 8, 2)

        local cMeta = Data.CLASS_META[classFile]
        local rMeta = Data.ROLE_META[role]
        local cIcon = row:CreateTexture(nil, "ARTWORK")
        cIcon:SetSize(18, 18)
        cIcon:SetPoint("LEFT", 6, 0)
        cIcon:SetTexture(cMeta.icon)
        cIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        local cName = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cName:SetPoint("LEFT", cIcon, "RIGHT", 6, 0)
        cName:SetWidth(68)
        cName:SetJustifyH("LEFT")
        cName:SetTextColor(cMeta.color[1], cMeta.color[2], cMeta.color[3])

        local rName = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        rName:SetPoint("LEFT", cName, "RIGHT", 2, 0)
        rName:SetWidth(46)
        rName:SetJustifyH("LEFT")
        if rMeta and rMeta.color then
            rName:SetTextColor(rMeta.color[1], rMeta.color[2], rMeta.color[3])
        end

        row.pills = {}
        local baseX = 148

        for slot = 1, 3 do
            local pill = MakeButton(row, 96, 21, "", function()
                local list = PaladinBuffsForeverDB.priorities[prioKey]
                if not list then
                    list = { unpack(Data.DEFAULT_PRIORITIES[prioKey] or { "KINGS", "WISDOM", "MIGHT" }) }
                    PaladinBuffsForeverDB.priorities[prioKey] = list
                end
                list[slot] = CycleValue(PRIORITY_CHOICES, list[slot])
                ConfigFrame:RefreshValues()
                if ns.BuffGrid then ns.BuffGrid:Refresh() end
            end)
            pill:SetPoint("LEFT", baseX + (slot - 1) * 124, 0)

            local pIcon = pill:CreateTexture(nil, "ARTWORK")
            pIcon:SetSize(14, 14)
            pIcon:SetPoint("LEFT", 4, 0)
            pIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            pill.icon = pIcon

            pill.label:ClearAllPoints()
            pill.label:SetPoint("LEFT", pIcon, "RIGHT", 4, 0)
            pill.label:SetPoint("RIGHT", -3, 0)
            pill.label:SetJustifyH("LEFT")

            row.pills[slot] = pill

            if slot < 3 then
                local swapBtn = MakePanelButton(row, 22, 21, "<>", function()
                    local list = PaladinBuffsForeverDB.priorities[prioKey]
                    if not list then
                        list = { unpack(Data.DEFAULT_PRIORITIES[prioKey] or { "KINGS", "WISDOM", "MIGHT" }) }
                        PaladinBuffsForeverDB.priorities[prioKey] = list
                    end
                    list[slot], list[slot + 1] = list[slot + 1], list[slot]
                    ConfigFrame:RefreshValues()
                    if ns.BuffGrid then ns.BuffGrid:Refresh() end
                end)
                swapBtn:SetPoint("LEFT", pill, "RIGHT", 3, 0)
            end
        end

        rows[prioKey] = row
        rows[prioKey].classLabel = cName
        rows[prioKey].roleLabel = rName
    end

    content:SetHeight(math.max(100, #rowEntries * 32 + 4))

    local resetBtn = MakePanelButton(panel, 170, 24, "", function()
        PaladinBuffsForeverDB.priorities = Data.CopyDefaultPriorities()
        ConfigFrame:RefreshValues()
        if ns.BuffGrid then ns.BuffGrid:Refresh() end
        print("|cffffd100PBF:|r " .. ns.T("CFG_DEFAULTS_RESTORED"))
    end)
    resetBtn:SetPoint("BOTTOMRIGHT", -12, 10)

    refreshCallbacks[#refreshCallbacks + 1] = function()
        desc:SetText(ns.T("CFG_PRIO_DESC"))
        hint:SetText(ns.T("CFG_PRIO_HINT"))
        resetBtn.label:SetText(ns.T("CFG_RESET_DEFAULTS"))
        for _, info in ipairs(rowEntries) do
            local r = rows[info.prioKey]
            r.classLabel:SetText(Data.GetClassDisplayName(info.classFile))
            r.roleLabel:SetText(Data.GetRoleDisplayName(info.role))
            local list = Data.GetPrioritiesForClassRole(PaladinBuffsForeverDB, info.classFile, info.role)
            for slot = 1, 3 do
                local bKey = list[slot] or "NONE"
                local pill = r.pills[slot]
                pill.label:SetText(slot .. ". " .. Data.GetBuffDisplayName(bKey))
                local meta = Data.BUFFS[bKey]
                if meta then
                    pill.icon:SetTexture(ns.Scanner:GetBuffIcon(bKey))
                    pill.icon:Show()
                    pill.label:SetTextColor(meta.color[1], meta.color[2], meta.color[3])
                else
                    pill.icon:Hide()
                    pill.label:SetTextColor(0.55, 0.55, 0.60)
                end
            end
        end
    end
end

local function BuildUITab(panel)
    local sCol = MakeSlider(panel, "CFG_COLUMNS", 1, 20, 1, false,
        function() return PaladinBuffsForeverDB.settings.columns end,
        function(v) PaladinBuffsForeverDB.settings.columns = v end)
    sCol:SetPoint("TOPLEFT", 16, -16)

    local sSize = MakeSlider(panel, "CFG_TILE_SIZE", 16, 56, 2, false,
        function() return PaladinBuffsForeverDB.settings.tileSize end,
        function(v) PaladinBuffsForeverDB.settings.tileSize = v end)
    sSize:SetPoint("TOPLEFT", 300, -16)

    local sScale = MakeSlider(panel, "CFG_SCALE", 0.6, 1.6, 0.05, true,
        function() return PaladinBuffsForeverDB.settings.scale end,
        function(v) PaladinBuffsForeverDB.settings.scale = v end)
    sScale:SetPoint("TOPLEFT", 16, -70)

    local sRefresh = MakeSlider(panel, "CFG_REFRESH_MIN", 1, 20, 1, false,
        function() return PaladinBuffsForeverDB.settings.refreshMinutes end,
        function(v) PaladinBuffsForeverDB.settings.refreshMinutes = v end)
    sRefresh:SetPoint("TOPLEFT", 300, -70)

    -- Sort Mode Cycle Button
    local sortLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sortLabel:SetPoint("TOPLEFT", 16, -132)

    local sortBtn = MakePanelButton(panel, 220, 24, "", function()
        local order = { "NEEDS_FIRST", "CLASS", "GROUP" }
        PaladinBuffsForeverDB.settings.sortMode = CycleValue(order, PaladinBuffsForeverDB.settings.sortMode)
        ConfigFrame:RefreshValues()
        if ns.BuffGrid then ns.BuffGrid:Refresh() end
    end)
    sortBtn:SetPoint("TOPLEFT", sortLabel, "BOTTOMLEFT", 0, -6)

    -- Checkboxes
    local checks = {
        { key = "CFG_SHOW_SOLO",       field = "showWhenSolo" },
        { key = "CFG_LOCK_FRAME",      field = "locked" },
        { key = "CFG_SHOW_PIPS",       field = "showPips" },
        { key = "CFG_SHOW_TIMER",      field = "showTimer" },
        { key = "CFG_SHOW_NAMES",      field = "showNames" },
        { key = "CFG_HIDE_GREEN_RAID", field = "hideGreenInRaid" },
        { key = "CFG_FADE_ALL_GREEN",  field = "fadeWhenAllGreen" },
        { key = "CFG_ONLY_PALADIN",    field = "onlyPaladin" },
        { key = "CFG_SHOW_MINIMAP",    field = "showMinimap", extra = function() if ns.BuffGrid then ns.BuffGrid:UpdateMinimapPosition() end end },
        { key = "CFG_TEST_MODE",       field = "testMode" },
    }

    for i, c in ipairs(checks) do
        local cb = MakeCheckBox(panel, c.key,
            function() return PaladinBuffsForeverDB.settings[c.field] end,
            function(val)
                PaladinBuffsForeverDB.settings[c.field] = val
                if c.extra then c.extra() end
            end)
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        cb:SetPoint("TOPLEFT", 16 + col * 276, -190 - row * 28)
    end

    refreshCallbacks[#refreshCallbacks + 1] = function()
        sortLabel:SetText(ns.T("CFG_SORT_MODE"))
        local m = PaladinBuffsForeverDB.settings.sortMode
        local mKey = (m == "CLASS" and "SORT_CLASS") or (m == "GROUP" and "SORT_GROUP") or "SORT_NEEDS_FIRST"
        sortBtn.label:SetText(ns.T(mKey))
    end
end

local function BuildAuraTab(panel)
    local modeLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    modeLabel:SetPoint("TOPLEFT", 16, -14)

    local modeBtn = MakePanelButton(panel, 250, 22, "", function()
        local cur = PaladinBuffsForeverDB.settings.auraMode or "AUTO"
        PaladinBuffsForeverDB.settings.auraMode = (cur == "AUTO") and "MANUAL" or "AUTO"
        ConfigFrame:RefreshValues()
        if ns.BuffGrid then ns.BuffGrid:Refresh() end
    end)
    modeBtn:SetPoint("LEFT", modeLabel, "RIGHT", 10, 0)

    local resetAuraBtn = MakePanelButton(panel, 115, 22, "", function()
        PaladinBuffsForeverDB.auraPriorities = Data.CopyDefaultAuraPriorities()
        PaladinBuffsForeverDB.settings.auraMode = "AUTO"
        ConfigFrame:RefreshValues()
        if ns.BuffGrid then ns.BuffGrid:Refresh() end
    end)
    resetAuraBtn:SetPoint("TOPRIGHT", -14, -10)

    -- Auto Priority Container
    local autoWrap = CreateFrame("Frame", nil, panel)
    autoWrap:SetPoint("TOPLEFT", 14, -38)
    autoWrap:SetPoint("TOPRIGHT", -14, -38)
    autoWrap:SetHeight(172)

    local prioDesc = autoWrap:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    prioDesc:SetPoint("TOPLEFT", 2, 0)
    prioDesc:SetPoint("TOPRIGHT", -2, 0)
    prioDesc:SetJustifyH("LEFT")
    prioDesc:SetWordWrap(true)

    local auraRows = {}
    for slot = 1, 6 do
        local row = CreateFrame("Frame", nil, autoWrap, "BackdropTemplate")
        row:SetPoint("TOPLEFT", 2, -24 - (slot - 1) * 24)
        row:SetPoint("TOPRIGHT", -2, -24 - (slot - 1) * 24)
        row:SetHeight(21)
        StylePanel(row, 0.12, 0.11, 0.10, 0.90, 0.48, 0.42, 0.32, 0.78, 8, 2)

        local slotNum = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        slotNum:SetPoint("LEFT", 8, 0)
        slotNum:SetText(slot .. ".")

        local pill = MakeButton(row, 280, 19, "", function()
            local list = PaladinBuffsForeverDB.auraPriorities
            list[slot] = CycleValue(Data.AURA_PRIORITY_CHOICES, list[slot] or "NONE")
            ConfigFrame:RefreshValues()
            if ns.BuffGrid then ns.BuffGrid:Refresh() end
        end)
        pill:SetPoint("LEFT", 28, 0)

        local pIcon = pill:CreateTexture(nil, "ARTWORK")
        pIcon:SetSize(13, 13)
        pIcon:SetPoint("LEFT", 5, 0)
        pIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        pill.icon = pIcon

        pill.label:ClearAllPoints()
        pill.label:SetPoint("LEFT", pIcon, "RIGHT", 6, 0)
        pill.label:SetPoint("RIGHT", -4, 0)
        pill.label:SetJustifyH("LEFT")

        local upBtn = MakeButton(row, 26, 19, "^", function()
            if slot > 1 then
                local list = PaladinBuffsForeverDB.auraPriorities
                list[slot], list[slot - 1] = list[slot - 1], list[slot]
                ConfigFrame:RefreshValues()
                if ns.BuffGrid then ns.BuffGrid:Refresh() end
            end
        end)
        upBtn:SetPoint("LEFT", pill, "RIGHT", 6, 0)

        local downBtn = MakeButton(row, 26, 19, "v", function()
            if slot < 6 then
                local list = PaladinBuffsForeverDB.auraPriorities
                list[slot], list[slot + 1] = list[slot + 1], list[slot]
                ConfigFrame:RefreshValues()
                if ns.BuffGrid then ns.BuffGrid:Refresh() end
            end
        end)
        downBtn:SetPoint("LEFT", upBtn, "RIGHT", 4, 0)

        auraRows[slot] = { pill = pill, upBtn = upBtn, downBtn = downBtn }
    end

    -- Manual Fixed Aura Container (dynamically creates buttons so custom Forever auras always appear)
    local manualWrap = CreateFrame("Frame", nil, panel)
    manualWrap:SetPoint("TOPLEFT", 14, -38)
    manualWrap:SetPoint("TOPRIGHT", -14, -38)
    manualWrap:SetHeight(172)

    local auraPills = {}
    local function EnsureAuraPill(idx, auraKey)
        local btn = auraPills[auraKey]
        if not btn then
            btn = MakeButton(manualWrap, 250, 23, "", function()
                PaladinBuffsForeverDB.settings.preferredAura = auraKey
                ConfigFrame:RefreshValues()
                if ns.BuffGrid then ns.BuffGrid:Refresh() end
            end)
            local icon = btn:CreateTexture(nil, "ARTWORK")
            icon:SetSize(16, 16)
            icon:SetPoint("LEFT", 6, 0)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            btn.icon = icon

            btn.label:ClearAllPoints()
            btn.label:SetPoint("LEFT", icon, "RIGHT", 8, 0)
            btn.label:SetPoint("RIGHT", -6, 0)
            btn.label:SetJustifyH("LEFT")

            auraPills[auraKey] = btn
        end
        local col = (idx - 1) % 2
        local row = math.floor((idx - 1) / 2)
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", 2 + col * 260, -2 - row * 26)
        local meta = Data.AURAS[auraKey]
        btn.icon:SetTexture(meta and meta.icon or "Interface\\Icons\\Spell_Holy_AuraOfLight")
        return btn
    end

    for idx, auraKey in ipairs(Data.AURA_ORDER) do
        EnsureAuraPill(idx, auraKey)
    end

    local cbWarnOther = MakeCheckBox(panel, "CFG_AURA_WARN_OTHER",
        function() return PaladinBuffsForeverDB.settings.warnOtherAura end,
        function(v) PaladinBuffsForeverDB.settings.warnOtherAura = v end)
    cbWarnOther:SetPoint("TOPLEFT", 16, -218)

    local cbAutoGreaterRaid = MakeCheckBox(panel, "CFG_AUTO_GREATER_RAID",
        function() return PaladinBuffsForeverDB.settings.autoGreaterInRaid end,
        function(v) PaladinBuffsForeverDB.settings.autoGreaterInRaid = v end)
    cbAutoGreaterRaid:SetPoint("TOPLEFT", 16, -246)

    local cbGreater = MakeCheckBox(panel, "CFG_LEFT_PREFER_GREATER",
        function() return PaladinBuffsForeverDB.settings.preferGreaterOnLeft end,
        function(v) PaladinBuffsForeverDB.settings.preferGreaterOnLeft = v end)
    cbGreater:SetPoint("TOPLEFT", 16, -274)

    local cbReprio = MakeCheckBox(panel, "CFG_REPRIORITIZE_DROP",
        function() return PaladinBuffsForeverDB.settings.reprioritizeOnHigherDrop end,
        function(v) PaladinBuffsForeverDB.settings.reprioritizeOnHigherDrop = v end)
    cbReprio:SetPoint("TOPLEFT", 16, -302)

    local rfLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rfLabel:SetPoint("TOPLEFT", 16, -328)

    local rfModeBtn = MakePanelButton(panel, 225, 22, "", function()
        local order = { "AUTO", "ALWAYS", "OFF" }
        PaladinBuffsForeverDB.settings.rfMode = CycleValue(order, PaladinBuffsForeverDB.settings.rfMode or "AUTO")
        ConfigFrame:RefreshValues()
        if ns.BuffGrid then ns.BuffGrid:Refresh() end
    end)
    rfModeBtn:SetPoint("LEFT", rfLabel, "RIGHT", 10, 0)

    local langLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    langLabel:SetPoint("TOPLEFT", 16, -360)

    local langBtn = MakePanelButton(panel, 160, 22, "", function()
        local cur = ns.GetLanguage()
        PaladinBuffsForeverDB.settings.language = (cur == "es") and "en" or "es"
        ConfigFrame:RefreshValues()
        if ns.BuffGrid then ns.BuffGrid:Refresh() end
    end)
    langBtn:SetPoint("LEFT", langLabel, "RIGHT", 12, 0)

    refreshCallbacks[#refreshCallbacks + 1] = function()
        local isAuto = (PaladinBuffsForeverDB.settings.auraMode or "AUTO") == "AUTO"
        modeLabel:SetText(ns.T("CFG_AURA_MODE") .. ":")
        modeBtn.label:SetText(isAuto and ns.T("AURA_MODE_AUTO") or ns.T("AURA_MODE_MANUAL"))
        resetAuraBtn.label:SetText(ns.T("CFG_AURA_RESET"))
        resetAuraBtn:SetShown(isAuto)
        autoWrap:SetShown(isAuto)
        manualWrap:SetShown(not isAuto)
        prioDesc:SetText(ns.T("CFG_AURA_PRIO_DESC"))

        local auraList = PaladinBuffsForeverDB.auraPriorities or Data.DEFAULT_AURA_PRIORITIES
        for slot = 1, 6 do
            local key = auraList[slot] or "NONE"
            local r = auraRows[slot]
            r.pill.label:SetText(Data.GetAuraDisplayName(key))
            local meta = Data.AURAS[key]
            if meta then
                r.pill.icon:SetTexture(meta.icon)
                r.pill.icon:Show()
                r.pill.label:SetTextColor(0.95, 0.96, 1.0)
            else
                r.pill.icon:Hide()
                r.pill.label:SetTextColor(0.55, 0.55, 0.60)
            end
        end

        local selected = PaladinBuffsForeverDB.settings.preferredAura or "ANY"
        for idx, auraKey in ipairs(Data.AURA_ORDER) do
            local b = EnsureAuraPill(idx, auraKey)
            b.label:SetText(Data.GetAuraDisplayName(auraKey))
            if auraKey == selected then
                b:SetBackdropColor(0.10, 0.30, 0.16, 1.0)
                b:SetBackdropBorderColor(0.30, 0.85, 0.42, 1.0)
                b.label:SetTextColor(0.60, 1.0, 0.72)
            else
                b:SetBackdropColor(0.16, 0.13, 0.10, 0.94)
                b:SetBackdropBorderColor(0.58, 0.50, 0.36, 0.90)
                b.label:SetTextColor(0.92, 0.90, 0.84)
            end
        end
        local rfMode = PaladinBuffsForeverDB.settings.rfMode or "AUTO"
        rfLabel:SetText(ns.T("CFG_RF_MODE") .. ":")
        rfModeBtn.label:SetText(ns.T("RF_MODE_" .. rfMode))
        langLabel:SetText(ns.T("CFG_LANGUAGE") .. ":")
        langBtn.label:SetText(ns.GetLanguage() == "es" and ns.T("LANG_ES") or ns.T("LANG_EN"))
    end
end

local function BuildTabbedUI(container, topOffset)
    local localTabButtons = {}
    local localTabPanels = {}

    local function SelectLocalTab(idx)
        for i = 1, 3 do
            localTabPanels[i]:SetShown(i == idx)
            if i == idx then
                localTabButtons[i]:SetBackdropColor(0.34, 0.20, 0.10, 1.0)
                localTabButtons[i]:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
                localTabButtons[i].label:SetTextColor(1.0, 0.86, 0.20)
            else
                localTabButtons[i]:SetBackdropColor(0.14, 0.12, 0.10, 0.92)
                localTabButtons[i]:SetBackdropBorderColor(0.52, 0.45, 0.34, 0.85)
                localTabButtons[i].label:SetTextColor(0.84, 0.80, 0.70)
            end
        end
    end

    local tabKeys = { "TAB_PRIORITIES", "TAB_UI", "TAB_AURA" }
    for i = 1, 3 do
        local tb = MakeButton(container, 175, 26, "", function()
            SelectLocalTab(i)
        end)
        tb:SetPoint("TOPLEFT", 14 + (i - 1) * 184, topOffset)
        tb.localeKey = tabKeys[i]
        localTabButtons[i] = tb

        local panel = CreateFrame("Frame", nil, container, "BackdropTemplate")
        panel:SetPoint("TOPLEFT", 14, topOffset - 32)
        panel:SetPoint("BOTTOMRIGHT", -14, 14)
        StylePanel(panel, 0.07, 0.07, 0.08, 0.94, 0.58, 0.50, 0.36, 0.88, 10, 2)
        localTabPanels[i] = panel
    end

    BuildPrioritiesTab(localTabPanels[1])
    BuildUITab(localTabPanels[2])
    BuildAuraTab(localTabPanels[3])

    refreshCallbacks[#refreshCallbacks + 1] = function()
        for i = 1, 3 do
            localTabButtons[i].label:SetText(ns.T(localTabButtons[i].localeKey))
        end
    end

    SelectLocalTab(1)
end

local function BuildConfigFrame()
    if frame then return end

    frame = CreateFrame("Frame", "PaladinBuffsForeverConfigFrame", UIParent, "BackdropTemplate")
    frame:SetSize(580, 520)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    StylePanel(frame, 0.05, 0.05, 0.06, 0.95, 0.78, 0.68, 0.46, 0.95, 14, 3)
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    tinsert(UISpecialFrames, "PaladinBuffsForeverConfigFrame")

    local header = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    header:SetPoint("TOPLEFT", 4, -4)
    header:SetPoint("TOPRIGHT", -4, -4)
    header:SetHeight(32)
    StylePanel(header, 0.16, 0.12, 0.09, 0.96, 0.64, 0.54, 0.38, 0.90, 8, 2)
    AddBlizzardSheen(header, 0.28, 0.18, 0.12, 0.45)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", 12, 0)
    title:SetTextColor(1.0, 0.82, 0.0)
    frame.titleText = title

    local closeBtn = CreateFrame("Button", nil, header, "UIPanelCloseButton")
    closeBtn:SetSize(26, 26)
    closeBtn:SetPoint("RIGHT", -3, 0)
    closeBtn:SetScript("OnClick", function()
        frame:Hide()
    end)

    local quickLangBtn = MakePanelButton(header, 76, 20, "", function()
        local cur = ns.GetLanguage()
        PaladinBuffsForeverDB.settings.language = (cur == "es") and "en" or "es"
        ConfigFrame:RefreshValues()
        if ns.BuffGrid then ns.BuffGrid:Refresh() end
    end)
    quickLangBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)

    BuildTabbedUI(frame, -44)

    refreshCallbacks[#refreshCallbacks + 1] = function()
        frame.titleText:SetText(ns.T("CFG_TITLE"))
        quickLangBtn.label:SetText(ns.GetLanguage() == "es" and "ES -> EN" or "EN -> ES")
    end

    frame:Hide()
end

function ConfigFrame:RegisterBlizzardOptions()
    if blizzPanel then return end

    blizzPanel = CreateFrame("Frame", "PaladinBuffsForeverOptionsPanel", UIParent, "BackdropTemplate")
    blizzPanel:SetSize(580, 520)
    blizzPanel.name = "Paladin Buffs Forever"

    local headerTitle = blizzPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    headerTitle:SetPoint("TOPLEFT", 16, -12)
    headerTitle:SetTextColor(1.0, 0.82, 0.0)

    local blizzLangBtn = MakePanelButton(blizzPanel, 96, 22, "", function()
        local cur = ns.GetLanguage()
        PaladinBuffsForeverDB.settings.language = (cur == "es") and "en" or "es"
        ConfigFrame:RefreshValues()
        if ns.BuffGrid then ns.BuffGrid:Refresh() end
    end)
    blizzLangBtn:SetPoint("TOPRIGHT", -16, -10)

    local bodyWrap = CreateFrame("Frame", nil, blizzPanel, "BackdropTemplate")
    bodyWrap:SetPoint("TOPLEFT", 4, -38)
    bodyWrap:SetPoint("BOTTOMRIGHT", -4, 4)
    StylePanel(bodyWrap, 0.05, 0.05, 0.06, 0.90, 0.64, 0.56, 0.40, 0.85, 10, 2)

    BuildTabbedUI(bodyWrap, -12)

    refreshCallbacks[#refreshCallbacks + 1] = function()
        headerTitle:SetText(ns.T("ADDON_TITLE"))
        blizzLangBtn.label:SetText(ns.GetLanguage() == "es" and "Idioma: ES" or "Lang: EN")
    end
    self:RefreshValues()

    blizzPanel:SetScript("OnShow", function()
        ConfigFrame:RefreshValues()
    end)

    blizzPanel.default = function()
        if PaladinBuffsForeverDB then
            PaladinBuffsForeverDB.priorities = Data.CopyDefaultPriorities()
            ConfigFrame:RefreshValues()
            if ns.BuffGrid then ns.BuffGrid:Refresh() end
        end
    end
    blizzPanel.OnDefault = blizzPanel.default

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, blizzPanel, "Paladin Buffs Forever")
        if ok and category then
            settingsCategory = category
            pcall(Settings.RegisterAddOnCategory, category)
        end
    elseif InterfaceOptions_AddCategory then
        pcall(InterfaceOptions_AddCategory, blizzPanel)
    end
end

function ConfigFrame:RefreshValues()
    for _, fn in ipairs(refreshCallbacks) do
        fn()
    end
end

function ConfigFrame:Toggle()
    if not frame then BuildConfigFrame() end
    if frame:IsShown() then
        frame:Hide()
    else
        self:RefreshValues()
        frame:Show()
    end
end

function ConfigFrame:Show()
    if not frame then BuildConfigFrame() end
    self:RefreshValues()
    frame:Show()
end
