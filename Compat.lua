local addonName, ns = ...

local API = {}
ns.API = API

local issecret = _G.issecretvalue or function() return false end

function API.IsSecret(val)
    return issecret(val) and true or false
end

function API.CleanString(val, fallback)
    if val == nil or issecret(val) then return fallback end
    if type(val) ~= "string" then return fallback end
    return val
end

function API.CleanNumber(val, fallback)
    if val == nil or issecret(val) then return fallback end
    if type(val) ~= "number" then return fallback end
    return val
end

function API.CleanBool(val, fallback)
    if val == nil or issecret(val) then return fallback end
    return val and true or false
end

local function ValidSpellInput(spell)
    local t = type(spell)
    if t == "number" then return spell > 0 end
    if t == "string" then return spell ~= "" end
    return false
end

function API.GetItemCount(itemID)
    if type(itemID) ~= "number" or itemID <= 0 then return 0 end
    if C_Item and C_Item.GetItemCount then
        local ok, count = pcall(C_Item.GetItemCount, itemID)
        if ok then return API.CleanNumber(count, 0) end
    elseif _G.GetItemCount then
        local ok, count = pcall(_G.GetItemCount, itemID)
        if ok then return API.CleanNumber(count, 0) end
    end
    return 0
end

function API.GetSpellInfo(spell)
    if not ValidSpellInput(spell) then return nil end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, spell)
        if ok and type(info) == "table" then
            return API.CleanString(info.name), API.CleanNumber(info.iconID), API.CleanNumber(info.spellID)
        end
    elseif _G.GetSpellInfo then
        local ok, name, _, icon, _, _, _, spellID = pcall(_G.GetSpellInfo, spell)
        if ok then
            return API.CleanString(name), API.CleanNumber(icon), API.CleanNumber(spellID)
        end
    end
    return nil
end

function API.IsSpellKnown(spellID)
    if type(spellID) ~= "number" or spellID <= 0 then return false end
    if _G.IsPlayerSpell then
        local ok, known = pcall(_G.IsPlayerSpell, spellID)
        if ok and not issecret(known) and known then return true end
    end
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        local ok, known = pcall(C_SpellBook.IsSpellKnown, spellID)
        if ok and not issecret(known) and known then return true end
    end
    if C_SpellBook and C_SpellBook.IsSpellInSpellBook then
        local ok, known = pcall(C_SpellBook.IsSpellInSpellBook, spellID)
        if ok and not issecret(known) and known then return true end
    end
    if _G.IsSpellKnown then
        local ok, known = pcall(_G.IsSpellKnown, spellID)
        if ok and not issecret(known) and known then return true end
    end
    return false
end

function API.IsSpellInRange(spell, unit)
    if not ValidSpellInput(spell) or type(unit) ~= "string" then return nil end
    if C_Spell and C_Spell.IsSpellInRange then
        local ok, r = pcall(C_Spell.IsSpellInRange, spell, unit)
        if not ok or issecret(r) then return nil end
        if type(r) == "boolean" then return r end
        if type(r) == "number" then return r == 1 end
    elseif _G.IsSpellInRange then
        local ok, r = pcall(_G.IsSpellInRange, spell, unit)
        if not ok or issecret(r) then return nil end
        if type(r) == "boolean" then return r end
        if type(r) == "number" then return r == 1 end
    end
    return nil
end

function API.UnitExists(unit)
    if type(unit) ~= "string" then return false end
    local ok, exists = pcall(UnitExists, unit)
    return ok and API.CleanBool(exists, false) or false
end

function API.UnitIsDeadOrGhost(unit)
    if type(unit) ~= "string" then return false end
    local ok, dead = pcall(UnitIsDeadOrGhost, unit)
    return ok and API.CleanBool(dead, false) or false
end

function API.UnitIsConnected(unit)
    if type(unit) ~= "string" then return true end
    local ok, conn = pcall(UnitIsConnected, unit)
    return ok and API.CleanBool(conn, true)
end

function API.UnitIsVisible(unit)
    if type(unit) ~= "string" then return true end
    local ok, vis = pcall(UnitIsVisible, unit)
    return ok and API.CleanBool(vis, true)
end

function API.UnitInRange(unit)
    if type(unit) ~= "string" then return nil end
    if unit == "player" then return true end
    local ok, inRange, checked = pcall(UnitInRange, unit)
    if not ok or issecret(inRange) or issecret(checked) then return nil end
    if checked == false then return nil end
    return inRange and true or false
end

function API.UnitGUID(unit)
    if type(unit) ~= "string" then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    if ok then return API.CleanString(guid) end
    return nil
end

function API.UnitFullName(unit)
    if type(unit) ~= "string" then return nil end
    local ok, name = pcall(GetUnitName, unit, true)
    if ok then
        name = API.CleanString(name)
        if name and name ~= "" then return name end
    end
    local ok2, raw = pcall(UnitName, unit)
    if ok2 then return API.CleanString(raw) end
    return nil
end

function API.UnitShortName(unit)
    local full = API.UnitFullName(unit)
    if not full then return "?" end
    local clean = full:gsub("%-[^%-]+$", "")
    -- Forever characters can have "First Last" surnames; display first name on compact tiles
    local first = clean:match("^(%S+)")
    return first or clean
end

function API.UnitIsPlayer(unit1, unit2)
    if type(unit1) ~= "string" or type(unit2) ~= "string" then return false end
    if unit1 == unit2 then return true end
    local ok, same = pcall(UnitIsUnit, unit1, unit2)
    return ok and API.CleanBool(same, false) or false
end

function API.IsAurasRestricted(unit, skipProbe)
    if not skipProbe and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, 1, "HELPFUL")
        if not ok or issecret(data) then return true end
        if data and issecret(data.name) then return true end
        return false
    end
    local okInst, _, instType = pcall(IsInInstance)
    if unit ~= "player" and okInst and (instType == "pvp" or instType == "arena") then
        return true
    end
    return false
end

local scratchAura = {}
local restrictedAura = { restricted = true }

-- Returns reused scratch table: { name, icon, duration, expirationTime, sourceUnit, isFromPlayer, spellId, restricted }
-- or nil when there are no more auras at `index`. Callers must not retain the returned table across calls.
function API.GetHelpfulAuraByIndex(unit, index)
    if type(index) ~= "number" or index > 64 then return nil end
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, "HELPFUL")
        if not ok or issecret(data) then
            return restrictedAura
        end
        if not data then return nil end
        if issecret(data.name) then
            return restrictedAura
        end
        local sourceUnit = API.CleanString(data.sourceUnit)
        local isMine = nil
        if sourceUnit then
            isMine = API.UnitIsPlayer(sourceUnit, "player")
        elseif C_UnitAuras.IsAuraFilteredOutByInstanceID and data.auraInstanceID and not issecret(data.auraInstanceID) then
            local okF, filteredOut = pcall(C_UnitAuras.IsAuraFilteredOutByInstanceID, unit, data.auraInstanceID, "HELPFUL|PLAYER")
            if okF and not issecret(filteredOut) and type(filteredOut) == "boolean" then
                isMine = not filteredOut
            end
        end
        scratchAura.name = API.CleanString(data.name)
        scratchAura.icon = API.CleanNumber(data.icon)
        scratchAura.duration = API.CleanNumber(data.duration, 0)
        scratchAura.expirationTime = API.CleanNumber(data.expirationTime, 0)
        scratchAura.sourceUnit = sourceUnit
        scratchAura.isFromPlayer = isMine
        scratchAura.spellId = API.CleanNumber(data.spellId, 0)
        scratchAura.restricted = false
        return scratchAura
    elseif _G.UnitBuff then
        local ok, name, icon, _, _, duration, expirationTime, source, _, _, spellId = pcall(_G.UnitBuff, unit, index)
        if not ok then
            return restrictedAura
        end
        if not name then return nil end
        if issecret(name) then
            return restrictedAura
        end
        scratchAura.name = API.CleanString(name)
        scratchAura.icon = API.CleanNumber(icon)
        scratchAura.duration = API.CleanNumber(duration, 0)
        scratchAura.expirationTime = API.CleanNumber(expirationTime, 0)
        scratchAura.sourceUnit = API.CleanString(source)
        scratchAura.isFromPlayer = nil
        scratchAura.spellId = API.CleanNumber(spellId, 0)
        scratchAura.restricted = false
        return scratchAura
    end
    return nil
end

function API.UnitGroupRolesAssigned(unit)
    if type(unit) ~= "string" or not _G.UnitGroupRolesAssigned then return "NONE" end
    local ok, role = pcall(_G.UnitGroupRolesAssigned, unit)
    if ok then return API.CleanString(role, "NONE") or "NONE" end
    return "NONE"
end

function API.UnitPowerType(unit)
    if type(unit) ~= "string" or not _G.UnitPowerType then return nil end
    local ok, powerType = pcall(_G.UnitPowerType, unit)
    if ok then return API.CleanNumber(powerType) end
    return nil
end

function API.GetPlayerSpecRole()
    local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or _G.GetSpecialization
    local getInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or _G.GetSpecializationInfo
    if not (getSpec and getInfo) then return nil end
    local ok1, spec = pcall(getSpec)
    spec = ok1 and API.CleanNumber(spec, 0) or 0
    if spec <= 0 then return nil end
    local ok2, _, _, _, _, role = pcall(getInfo, spec)
    if ok2 then return API.CleanString(role) end
    return nil
end

function API.HasShieldEquipped()
    if not _G.GetInventoryItemID then return false end
    local ok, itemID = pcall(_G.GetInventoryItemID, "player", 17)
    itemID = ok and API.CleanNumber(itemID, 0) or 0
    if itemID <= 0 then return false end
    if C_Item and C_Item.GetItemInfoInstant then
        local ok2, _, _, _, _, _, classID, subclassID = pcall(C_Item.GetItemInfoInstant, itemID)
        if ok2 then
            -- Armor (4), Shield (6)
            return API.CleanNumber(classID, 0) == 4 and API.CleanNumber(subclassID, 0) == 6
        end
    end
    return false
end

function API.GetShapeshiftFormSafe()
    if not _G.GetShapeshiftForm then return 0 end
    local ok, form = pcall(_G.GetShapeshiftForm)
    if ok then return API.CleanNumber(form, 0) end
    return 0
end

function API.GetActiveShapeshiftSpellID()
    if not (_G.GetNumShapeshiftForms and _G.GetShapeshiftFormInfo) then return nil end
    local okN, num = pcall(_G.GetNumShapeshiftForms)
    num = okN and API.CleanNumber(num, 0) or 0
    for i = 1, num do
        local ok, _, isActive, _, spellID = pcall(_G.GetShapeshiftFormInfo, i)
        if ok and API.CleanBool(isActive, false) then
            local sid = API.CleanNumber(spellID, 0)
            if sid and sid > 0 then
                return sid
            end
        end
    end
    return nil
end

function API.GetAddonMetadata(name, field)
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        local ok, val = pcall(C_AddOns.GetAddOnMetadata, name, field)
        if ok then return val end
    elseif _G.GetAddOnMetadata then
        local ok, val = pcall(_G.GetAddOnMetadata, name, field)
        if ok then return val end
    end
    return nil
end
