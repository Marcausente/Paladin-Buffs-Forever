local addonName, ns = ...

local Data = ns.Data
local Scanner = ns.Scanner
local BuffGrid = ns.BuffGrid
local ConfigFrame = ns.ConfigFrame

local DEFAULTS = {
    settings = {
        language = "en",
        auraMode = "AUTO",
        preferredAura = "ANY",
        warnOtherAura = true,
        rfMode = "AUTO",
        autoGreaterInRaid = true,
        preferGreaterOnLeft = false,
        reprioritizeOnHigherDrop = true,
        refreshMinutes = 5,
        columns = 10,
        tileSize = 24,
        scale = 0.95,
        sortMode = "NEEDS_FIRST",
        showWhenSolo = true,
        locked = false,
        showPips = true,
        showTimer = true,
        showNames = true,
        hideGreenInRaid = false,
        fadeWhenAllGreen = true,
        onlyPaladin = false,
        showMinimap = true,
        hidden = false,
        testMode = false,
    },
    priorities = Data.CopyDefaultPriorities(),
    auraPriorities = Data.CopyDefaultAuraPriorities(),
    minimapAngle = 215,
    position = nil,
}

local function ApplyDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then
                target[k] = {}
            end
            ApplyDefaults(target[k], v)
        elseif target[k] == nil then
            target[k] = v
        end
    end
end

function PaladinBuffsForever_Compartment(_, button)
    if button == "RightButton" then
        ConfigFrame:Toggle()
    else
        BuffGrid:ToggleVisibility()
    end
end

local function RegisterSlashCommands()
    SLASH_PALADINBUFFSFOREVER1 = "/pbf"
    SLASH_PALADINBUFFSFOREVER2 = "/paladinbuffs"

    SlashCmdList["PALADINBUFFSFOREVER"] = function(msg)
        msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
        local cmd, arg = msg:match("^(%S+)%s*(.-)$")
        cmd = cmd and cmd:lower() or ""
        arg = arg and arg:lower() or ""

        if cmd == "" or cmd == "toggle" then
            BuffGrid:ToggleVisibility()
            return
        elseif cmd == "show" then
            PaladinBuffsForeverDB.settings.hidden = false
            BuffGrid:Refresh()
            return
        elseif cmd == "config" or cmd == "cfg" or cmd == "options" then
            ConfigFrame:Toggle()
            return
        elseif cmd == "test" then
            PaladinBuffsForeverDB.settings.testMode = not PaladinBuffsForeverDB.settings.testMode
            BuffGrid:Refresh()
            ConfigFrame:RefreshValues()
            return
        elseif cmd == "lock" then
            PaladinBuffsForeverDB.settings.locked = not PaladinBuffsForeverDB.settings.locked
            BuffGrid:Refresh()
            ConfigFrame:RefreshValues()
            return
        elseif cmd == "reset" then
            BuffGrid:ResetPosition()
            return
        elseif cmd == "lang" and (arg == "es" or arg == "en") then
            PaladinBuffsForeverDB.settings.language = arg
            BuffGrid:Refresh()
            ConfigFrame:RefreshValues()
            return
        end

        print("|cffF48CBAPaladin Buffs Forever:|r")
        print("  " .. ns.T("HELP_1"))
        print("  " .. ns.T("HELP_2"))
        print("  " .. ns.T("HELP_3"))
        print("  " .. ns.T("HELP_4"))
        print("  " .. ns.T("HELP_5"))
    end
end

local initialized = false
local tickerStarted = false

local function EnsureInitialized()
    if initialized then return end
    if not PaladinBuffsForeverDB then
        PaladinBuffsForeverDB = {}
    end
    ApplyDefaults(PaladinBuffsForeverDB, DEFAULTS)
    if not PaladinBuffsForeverDB.v2Migrated then
        PaladinBuffsForeverDB.v2Migrated = true
        PaladinBuffsForeverDB.settings.onlyPaladin = false
        PaladinBuffsForeverDB.settings.reprioritizeOnHigherDrop = true
        PaladinBuffsForeverDB.settings.hidden = false
    end
    if not PaladinBuffsForeverDB.v3Migrated then
        PaladinBuffsForeverDB.v3Migrated = true
        PaladinBuffsForeverDB.settings.columns = 10
        PaladinBuffsForeverDB.settings.tileSize = 24
        PaladinBuffsForeverDB.settings.scale = 0.95
    end
    if not PaladinBuffsForeverDB.v4Migrated then
        PaladinBuffsForeverDB.v4Migrated = true
        PaladinBuffsForeverDB.settings.language = "en"
    end
    if not PaladinBuffsForeverDB.v5Migrated then
        PaladinBuffsForeverDB.v5Migrated = true
        local ap = PaladinBuffsForeverDB.auraPriorities
        if type(ap) == "table" and not ap[6] then
            local hasConc = false
            for i = 1, 5 do
                if ap[i] == "CONCENTRATION" then
                    hasConc = true
                    break
                end
            end
            if not hasConc then
                ap[6] = "CONCENTRATION"
            end
        end
    end
    if not PaladinBuffsForeverDB.v6Migrated then
        PaladinBuffsForeverDB.v6Migrated = true
        PaladinBuffsForeverDB.priorities = Data.CopyDefaultPriorities()
    end
    if not PaladinBuffsForeverDB.v7Migrated then
        PaladinBuffsForeverDB.v7Migrated = true
        PaladinBuffsForeverDB.auraPriorities = Data.CopyDefaultAuraPriorities()
        local pref = PaladinBuffsForeverDB.settings.preferredAura
        if pref and pref ~= "ANY" and not Data.AURAS[pref] then
            PaladinBuffsForeverDB.settings.preferredAura = "ANY"
        end
    end
    RegisterSlashCommands()
    Scanner:ScanKnownSpells()
    BuffGrid:Init()
    ConfigFrame:RegisterBlizzardOptions()
    initialized = true
    print(ns.T("LOADED"))

    if not tickerStarted then
        tickerStarted = true
        C_Timer.NewTicker(1.0, function()
            if PaladinBuffsForeverDB and PaladinBuffsForeverDB.settings and not PaladinBuffsForeverDB.settings.hidden then
                BuffGrid:Refresh()
            end
        end)
    end
end

local refreshQueued = false
local function QueueRefresh(delay)
    if refreshQueued then return end
    if PaladinBuffsForeverDB and PaladinBuffsForeverDB.settings and PaladinBuffsForeverDB.settings.hidden then
        return
    end
    refreshQueued = true
    C_Timer.After(delay or 0.15, function()
        refreshQueued = false
        if initialized then
            BuffGrid:Refresh()
        end
    end)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("SPELLS_CHANGED")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("UNIT_AURA")
eventFrame:RegisterEvent("UNIT_FLAGS")
eventFrame:RegisterEvent("UNIT_CONNECTION")
eventFrame:RegisterEvent("UNIT_SPELLCAST_SENT")
eventFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("PLAYER_DEAD")
eventFrame:RegisterEvent("PLAYER_ALIVE")
eventFrame:RegisterEvent("PLAYER_UNGHOST")
eventFrame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("PLAYER_ROLES_ASSIGNED")
eventFrame:RegisterEvent("UNIT_INVENTORY_CHANGED")
pcall(eventFrame.RegisterEvent, eventFrame, "PLAYER_SPECIALIZATION_CHANGED")

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4)
    if event == "ADDON_LOADED" and arg1 == addonName then
        PaladinBuffsForeverDB = PaladinBuffsForeverDB or {}
        ApplyDefaults(PaladinBuffsForeverDB, DEFAULTS)
        RegisterSlashCommands()
        if IsLoggedIn and IsLoggedIn() then
            EnsureInitialized()
        end
    elseif event == "PLAYER_LOGIN" then
        EnsureInitialized()
    elseif event == "PLAYER_ENTERING_WORLD" then
        EnsureInitialized()
        Scanner:ScanKnownSpells()
        ConfigFrame:RefreshValues()
        QueueRefresh(0.25)
    elseif event == "SPELLS_CHANGED" or event == "PLAYER_SPECIALIZATION_CHANGED" then
        Scanner:ScanKnownSpells()
        ConfigFrame:RefreshValues()
        QueueRefresh(0.2)
    elseif event == "GROUP_ROSTER_UPDATE" or event == "UNIT_CONNECTION" or event == "UPDATE_SHAPESHIFT_FORM" or event == "BAG_UPDATE_DELAYED" or event == "PLAYER_ROLES_ASSIGNED" then
        QueueRefresh(0.15)
    elseif event == "UNIT_INVENTORY_CHANGED" then
        if arg1 == "player" then
            QueueRefresh(0.15)
        end
    elseif event == "UNIT_AURA" or event == "UNIT_FLAGS" then
        if type(arg1) == "string" and (arg1 == "player" or arg1:match("^party") or arg1:match("^raid")) then
            QueueRefresh(0.15)
        end
    elseif event == "UNIT_SPELLCAST_SENT" then
        -- arg1=unit, arg2=target, arg3=castGUID, arg4=spellID
        Scanner:OnSpellCastSent(arg1, arg2, arg4)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        -- arg1=unit, arg2=castGUID, arg3=spellID
        Scanner:OnSpellCastSucceeded(arg1, arg3)
        if arg1 == "player" then
            QueueRefresh(0.2)
        end
    elseif event == "PLAYER_DEAD" then
        Scanner:OnPlayerDied()
        QueueRefresh(0.1)
    elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        if ns.API.UnitIsDeadOrGhost("player") then
            Scanner:OnPlayerDied()
        end
        QueueRefresh(0.15)
    elseif event == "PLAYER_REGEN_ENABLED" then
        BuffGrid:OnCombatEnd()
        QueueRefresh(0.1)
    end
end)
