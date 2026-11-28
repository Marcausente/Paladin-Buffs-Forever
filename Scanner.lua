local _, ns = ...

local Scanner = {}
ns.Scanner = Scanner

local API = ns.API
local Data = ns.Data

local wipe = _G.wipe or function(t)
    for k in pairs(t) do t[k] = nil end
    return t
end

-- Known spells cache (rebuilt on SPELLS_CHANGED / login)
Scanner.knownNormal = {}   -- [buffKey] = { spellID, name, icon }
Scanner.knownGreater = {}  -- [buffKey] = { spellID, name, icon }
Scanner.knownAuras = {}    -- [auraKey] = { spellID, name, icon }
Scanner.spellLookup = {}   -- [spellName or spellID] = { kind = "BUFF"|"AURA"|"SHORT", key = ..., isGreater = bool }

-- Remembered cast state during combat / secret aura windows
local buffMemory = {}      -- [unitKey][buffKey] = { exp, dur, byPlayer, isGreater }
local auraMemory = {}      -- [auraKey] = { active, selfCast }
local pendingCast = nil    -- { unitKey, buffKey, isGreater, at }

local BLESSING_DURATION = 3600 -- 60 minutes on WoW Forever

local function UnitMemoryKey(unit)
    local guid = API.UnitGUID(unit)
    if guid and guid ~= "" then return guid end
    local name = API.UnitFullName(unit)
    if name and name ~= "" then return "NAME:" .. name end
    return "UNIT:" .. tostring(unit)
end

local function RecordSpellNames(spellIDs, entry)
    for _, id in ipairs(spellIDs) do
        Scanner.spellLookup[id] = entry
        local name = API.GetSpellInfo(id)
        if name and name ~= "" then
            Scanner.spellLookup[name] = entry
        end
    end
end

function Scanner:ScanKnownSpells()
    wipe(self.knownNormal)
    wipe(self.knownGreater)
    wipe(self.knownAuras)
    wipe(self.spellLookup)

    for buffKey, meta in pairs(Data.BUFFS) do
        RecordSpellNames(meta.normalRanks, { kind = "BUFF", key = buffKey, isGreater = false })
        RecordSpellNames(meta.greaterRanks, { kind = "BUFF", key = buffKey, isGreater = true })
        if meta.altNamesSpellIDs then
            RecordSpellNames(meta.altNamesSpellIDs, { kind = "BUFF", key = buffKey, isGreater = false })
        end

        for _, id in ipairs(meta.normalRanks) do
            if API.IsSpellKnown(id) then
                local name, icon = API.GetSpellInfo(id)
                if name then
                    self.knownNormal[buffKey] = {
                        spellID = id,
                        name = name,
                        icon = icon or meta.fallbackIcon,
                    }
                    break
                end
            end
        end

        for _, id in ipairs(meta.greaterRanks) do
            if API.IsSpellKnown(id) then
                local name, icon = API.GetSpellInfo(id)
                if name then
                    self.knownGreater[buffKey] = {
                        spellID = id,
                        name = name,
                        icon = icon or meta.greaterIcon or meta.fallbackIcon,
                    }
                    break
                end
            end
        end
    end

    for auraKey, meta in pairs(Data.AURAS) do
        RecordSpellNames(meta.ranks, { kind = "AURA", key = auraKey })
        for _, id in ipairs(meta.ranks) do
            if API.IsSpellKnown(id) then
                local name, icon = API.GetSpellInfo(id)
                if name then
                    self.knownAuras[auraKey] = {
                        spellID = id,
                        name = name,
                        icon = icon or meta.icon,
                    }
                    break
                end
            end
        end
    end

    for _, shortID in ipairs(Data.SHORT_BLESSING_IDS) do
        RecordSpellNames({ shortID }, { kind = "SHORT", key = "SHORT" })
    end
end

function Scanner:GetBuffIcon(buffKey, useGreater)
    if useGreater and self.knownGreater[buffKey] then
        return self.knownGreater[buffKey].icon
    end
    if self.knownNormal[buffKey] then
        return self.knownNormal[buffKey].icon
    end
    local meta = Data.BUFFS[buffKey]
    if meta then
        local _, icon = API.GetSpellInfo(meta.normalRanks[1])
        return icon or meta.fallbackIcon
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local SYMBOL_OF_KINGS_ID = 21177

function Scanner:GetSymbolCount()
    return API.GetItemCount(SYMBOL_OF_KINGS_ID)
end

function Scanner:CanCastBuff(buffKey)
    return (self.knownNormal[buffKey] ~= nil) or (self.knownGreater[buffKey] ~= nil)
end

function Scanner:GetCastSpells(buffKey)
    local norm = self.knownNormal[buffKey]
    local great = self.knownGreater[buffKey]
    local db = PaladinBuffsForeverDB
    local settings = db and db.settings
    local preferGreater = settings and settings.preferGreaterOnLeft
    local autoGreaterRaid = settings and settings.autoGreaterInRaid and IsInRaid()
    local hasReagent = self:GetSymbolCount() > 0

    local useGreater = (preferGreater or autoGreaterRaid) and great and (hasReagent or not norm)

    local leftSpell, rightSpell, leftIcon, leftIsGreater, rightIsGreater
    if useGreater then
        leftSpell = great.name
        leftIcon = great.icon
        leftIsGreater = true
        rightSpell = norm and norm.name or great.name
        rightIsGreater = (norm == nil)
    else
        leftSpell = norm and norm.name or (great and great.name)
        leftIcon = (norm and norm.icon) or (great and great.icon)
        leftIsGreater = (norm == nil and great ~= nil)
        rightSpell = (great and hasReagent) and great.name or (norm and norm.name)
        rightIsGreater = (great ~= nil and hasReagent) or (norm == nil and great ~= nil)
    end
    return leftSpell, rightSpell, leftIcon, leftIsGreater, rightIsGreater
end

-- Remember clicks / spellcasts so combat or secret-aura windows stay accurate
function Scanner:NoteCastIntent(unit, spellName)
    if not unit or not spellName then return end
    local info = self.spellLookup[spellName]
    if not info then return end
    if info.kind == "BUFF" then
        local _, targetClass = UnitClass(unit)
        pendingCast = {
            unitKey = UnitMemoryKey(unit),
            targetClass = API.CleanString(targetClass),
            buffKey = info.key,
            isGreater = info.isGreater,
            at = GetTime(),
        }
    elseif info.kind == "AURA" then
        if API.IsAurasRestricted("player") then
            wipe(auraMemory)
            auraMemory[info.key] = { active = true, selfCast = true }
        end
    end
end

function Scanner:OnSpellCastSent(unit, targetName, spellID)
    if unit ~= "player" or API.IsSecret(spellID) then return end
    local info = self.spellLookup[spellID]
    if not info then
        local name = API.GetSpellInfo(spellID)
        info = name and self.spellLookup[name]
    end
    if not info then return end

    if info.kind == "BUFF" or info.kind == "SHORT" then
        if pendingCast and (GetTime() - pendingCast.at) < 1.0 then
            return
        end
        local cleanTarget = API.CleanString(targetName)
        if cleanTarget and cleanTarget ~= "" then
            local matchedUnit = self:FindGroupUnitByName(cleanTarget)
            if matchedUnit then
                local matchedClass = select(2, UnitClass(matchedUnit))
                pendingCast = {
                    unitKey = UnitMemoryKey(matchedUnit),
                    targetClass = API.CleanString(matchedClass),
                    buffKey = info.key,
                    isGreater = info.isGreater,
                    at = GetTime(),
                }
            end
        end
    end
end

function Scanner:OnSpellCastSucceeded(unit, spellID)
    if unit ~= "player" or API.IsSecret(spellID) then return end
    local info = self.spellLookup[spellID]
    if not info then
        local name = API.GetSpellInfo(spellID)
        info = name and self.spellLookup[name]
    end
    if not info then return end

    if info.kind == "AURA" then
        wipe(auraMemory)
        auraMemory[info.key] = { active = true, selfCast = true }
        return
    end

    if (info.kind == "BUFF" or info.kind == "SHORT") and pendingCast and (GetTime() - pendingCast.at) <= 8 then
        local targetKeys = { pendingCast.unitKey }
        local targetClass = pendingCast.targetClass
        pendingCast = nil

        -- Greater Blessings apply to every group/raid member of the target's class
        if info.kind == "BUFF" and info.isGreater and targetClass then
            local seen = { [targetKeys[1]] = true }
            local function CollectIfClass(u)
                if API.UnitExists(u) and not API.UnitIsDeadOrGhost(u) and API.UnitIsConnected(u) then
                    local _, cFile = UnitClass(u)
                    if API.CleanString(cFile) == targetClass then
                        local k = UnitMemoryKey(u)
                        if not seen[k] then
                            seen[k] = true
                            targetKeys[#targetKeys + 1] = k
                        end
                    end
                end
            end
            if IsInRaid() then
                for i = 1, GetNumGroupMembers() do CollectIfClass("raid" .. i) end
            elseif IsInGroup() then
                CollectIfClass("player")
                for i = 1, GetNumSubgroupMembers() do CollectIfClass("party" .. i) end
            end
        end

        local now = GetTime()
        for _, uKey in ipairs(targetKeys) do
            buffMemory[uKey] = buffMemory[uKey] or {}
            -- A paladin can only maintain ONE blessing per target at a time
            for k, mem in pairs(buffMemory[uKey]) do
                if mem.byPlayer then
                    buffMemory[uKey][k] = nil
                end
            end
            if info.kind == "BUFF" then
                buffMemory[uKey][info.key] = {
                    exp = now + BLESSING_DURATION,
                    dur = BLESSING_DURATION,
                    byPlayer = true,
                    isGreater = info.isGreater,
                }
            end
        end
    end
end

function Scanner:ForgetUnit(unit)
    local uKey = UnitMemoryKey(unit)
    buffMemory[uKey] = nil
end

function Scanner:FindGroupUnitByName(targetName)
    if not targetName or targetName == "" then return nil end
    local shortTarget = targetName:gsub("%-[^%-]+$", "")
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local u = "raid" .. i
            local full = API.UnitFullName(u)
            if full and (full == targetName or full:gsub("%-[^%-]+$", "") == shortTarget) then
                return u
            end
        end
    elseif IsInGroup() then
        local pFull = API.UnitFullName("player")
        if pFull and (pFull == targetName or pFull:gsub("%-[^%-]+$", "") == shortTarget) then
            return "player"
        end
        for i = 1, GetNumSubgroupMembers() do
            local u = "party" .. i
            local full = API.UnitFullName(u)
            if full and (full == targetName or full:gsub("%-[^%-]+$", "") == shortTarget) then
                return u
            end
        end
    else
        return "player"
    end
    return nil
end

-- Scan helpful auras on a unit -> returns activeBuffs[buffKey] = { byPlayer, remaining, duration, isGreater }
function Scanner:ScanUnitBlessings(unit)
    local active = {}
    local uKey = UnitMemoryKey(unit)
    local now = GetTime()
    local sawRestricted = API.IsAurasRestricted(unit)

    for i = 1, 64 do
        local aura = API.GetHelpfulAuraByIndex(unit, i)
        if not aura then break end
        if aura.restricted then
            sawRestricted = true
        else
            local info = (aura.spellId and aura.spellId > 0 and self.spellLookup[aura.spellId])
                or (aura.name and self.spellLookup[aura.name])
            if info and info.kind == "BUFF" then
                local byPlayer = false
                if aura.sourceUnit then
                    byPlayer = API.UnitIsPlayer(aura.sourceUnit, "player")
                else
                    local mem = buffMemory[uKey] and buffMemory[uKey][info.key]
                    if mem and mem.byPlayer and mem.exp > now then
                        byPlayer = true
                    end
                end

                local remaining = nil
                local duration = aura.duration or 0
                if aura.expirationTime and aura.expirationTime > 0 then
                    remaining = math.max(0, aura.expirationTime - now)
                elseif duration == 0 then
                    -- Permanent or hidden expiry in combat
                    local mem = buffMemory[uKey] and buffMemory[uKey][info.key]
                    if mem and mem.exp > now then
                        remaining = mem.exp - now
                        duration = mem.dur
                    else
                        remaining = BLESSING_DURATION
                    end
                end

                -- Prefer recording our own cast if somehow duplicate exists, otherwise latest
                local prev = active[info.key]
                if not prev or byPlayer then
                    active[info.key] = {
                        byPlayer = byPlayer,
                        remaining = remaining,
                        duration = duration > 0 and duration or BLESSING_DURATION,
                        isGreater = info.isGreater,
                    }
                end

                buffMemory[uKey] = buffMemory[uKey] or {}
                buffMemory[uKey][info.key] = {
                    exp = now + (remaining or BLESSING_DURATION),
                    dur = duration > 0 and duration or BLESSING_DURATION,
                    byPlayer = byPlayer,
                    isGreater = info.isGreater,
                }
            end
        end
    end

    if sawRestricted then
        local memUnit = buffMemory[uKey]
        if memUnit then
            for buffKey, mem in pairs(memUnit) do
                if mem.exp > now and not active[buffKey] then
                    active[buffKey] = {
                        byPlayer = mem.byPlayer,
                        remaining = mem.exp - now,
                        duration = mem.dur,
                        isGreater = mem.isGreater,
                    }
                elseif mem.exp <= now then
                    memUnit[buffKey] = nil
                end
            end
        end
    else
        -- Clean stale memory entries that disappeared in a fully readable scan
        local memUnit = buffMemory[uKey]
        if memUnit then
            for buffKey in pairs(memUnit) do
                if not active[buffKey] then
                    memUnit[buffKey] = nil
                end
            end
        end
    end

    return active
end

-- Check Paladin Aura status on player
-- Returns: { state = "OK"|"OTHER"|"MISSING", activeKey, selfCast, targetKey, castSpellName, castIcon }
function Scanner:ScanPlayerAura()
    local db = PaladinBuffsForeverDB
    local prefKey = (db and db.settings and db.settings.preferredAura) or "ANY"
    local warnOther = db and db.settings and db.settings.warnOtherAura

    -- Determine fallback spell to cast when missing
    local function PickFallbackAura()
        if prefKey ~= "ANY" and self.knownAuras[prefKey] then
            return prefKey, self.knownAuras[prefKey]
        end
        for _, key in ipairs(Data.AURA_ORDER) do
            if key ~= "ANY" and self.knownAuras[key] then
                return key, self.knownAuras[key]
            end
        end
        return nil, nil
    end

    local targetKey, targetSpell = PickFallbackAura()
    local sawRestricted = API.IsAurasRestricted("player")
    local foundAnyKey, foundAnySelf = nil, false
    local foundPref, foundPrefSelf = false, false

    for i = 1, 64 do
        local aura = API.GetHelpfulAuraByIndex("player", i)
        if not aura then break end
        if aura.restricted then
            sawRestricted = true
        else
            local info = (aura.spellId and aura.spellId > 0 and self.spellLookup[aura.spellId])
                or (aura.name and self.spellLookup[aura.name])
            if info and info.kind == "AURA" then
                local isMine
                if aura.sourceUnit ~= nil then
                    isMine = API.UnitIsPlayer(aura.sourceUnit, "player")
                else
                    local mem = auraMemory[info.key]
                    isMine = (mem == nil) or (mem.selfCast ~= false)
                end

                auraMemory[info.key] = { active = true, selfCast = isMine }

                if not foundAnyKey or isMine then
                    foundAnyKey = info.key
                    foundAnySelf = isMine
                end
                if prefKey ~= "ANY" and info.key == prefKey then
                    foundPref = true
                    foundPrefSelf = isMine
                end
            end
        end
    end

    if not foundAnyKey and sawRestricted then
        for key, mem in pairs(auraMemory) do
            if mem.active then
                foundAnyKey = key
                foundAnySelf = mem.selfCast
                if prefKey ~= "ANY" and key == prefKey then
                    foundPref = true
                    foundPrefSelf = mem.selfCast
                end
                break
            end
        end
    elseif not sawRestricted then
        for key in pairs(auraMemory) do
            if key ~= foundAnyKey then
                auraMemory[key] = nil
            end
        end
    end

    -- Extra check via shapeshift form if player has no aura at all out of combat
    local form = API.GetShapeshiftFormSafe()
    if form == 0 and not sawRestricted and not foundAnyKey then
        wipe(auraMemory)
    end

    local state, activeKey, selfCast
    if prefKey == "ANY" then
        if foundAnyKey then
            activeKey = foundAnyKey
            selfCast = foundAnySelf
            if not selfCast and warnOther then
                state = "OTHER"
            else
                state = "OK"
            end
        else
            state = "MISSING"
        end
    else
        if foundPref then
            activeKey = prefKey
            selfCast = foundPrefSelf
            if not selfCast and warnOther then
                state = "OTHER"
            else
                state = "OK"
            end
        elseif not self.knownAuras[prefKey] and foundAnyKey then
            -- If preferred aura isn't learned yet, don't false-alarm if another known aura is active
            activeKey = foundAnyKey
            selfCast = foundAnySelf
            state = "OK"
        else
            state = "MISSING"
            activeKey = foundAnyKey
            selfCast = foundAnySelf
        end
    end

    local displayIcon
    if targetSpell then
        displayIcon = targetSpell.icon
    elseif activeKey and Data.AURAS[activeKey] then
        displayIcon = Data.AURAS[activeKey].icon
    else
        displayIcon = Data.AURAS.DEVOTION.icon
    end

    return {
        state = state,
        activeKey = activeKey,
        selfCast = selfCast,
        targetKey = targetKey,
        castSpellName = targetSpell and targetSpell.name or nil,
        castIcon = displayIcon,
        hasAnyKnown = (targetSpell ~= nil),
    }
end

-- Evaluate a single unit against configured class priorities
function Scanner:EvaluateUnit(unit, classFile, name, shortName, subgroup, isDead, isOffline, preScannedBuffs, isSimulated)
    local db = PaladinBuffsForeverDB
    local threshold = ((db and db.settings and db.settings.refreshMinutes) or 5) * 60
    local reprioritizeOnDrop = db and db.settings and db.settings.reprioritizeOnHigherDrop
    local priorities = (db and db.priorities and db.priorities[classFile])
        or Data.DEFAULT_PRIORITIES[classFile]
        or Data.DEFAULT_PRIORITIES.WARRIOR

    local activeBuffs = preScannedBuffs or self:ScanUnitBlessings(unit)
    local function CanCastOrSim(buffKey)
        if self:CanCastBuff(buffKey) then return true end
        return isSimulated and Data.BUFFS[buffKey] ~= nil
    end

    local entry = {
        unit = unit,
        name = name or shortName or unit,
        shortName = shortName or name or unit,
        classFile = classFile or "WARRIOR",
        subgroup = subgroup or 1,
        isDead = isDead and true or false,
        isOffline = isOffline and true or false,
        inRange = true,
        activeBuffs = activeBuffs,
        priorities = priorities,
        state = "GREEN_ALL",
        recommendedBuff = nil,
        myActiveBuff = nil,
        myRemaining = nil,
        leftSpell = nil,
        rightSpell = nil,
        icon = nil,
    }

    if entry.isOffline then
        entry.state = "OFFLINE"
        return entry
    end
    if entry.isDead then
        self:ForgetUnit(unit)
        entry.state = "DEAD"
        return entry
    end

    -- Check if the player already maintains one of this class's priority buffs on the unit
    local myBuffKey, myBuffData
    for _, buffKey in ipairs(priorities) do
        if buffKey and buffKey ~= "NONE" and activeBuffs[buffKey] and activeBuffs[buffKey].byPlayer then
            myBuffKey = buffKey
            myBuffData = activeBuffs[buffKey]
            break
        end
    end

    entry.myActiveBuff = myBuffKey
    entry.myRemaining = myBuffData and myBuffData.remaining or nil

    -- Walk class priorities in order:
    -- 1. If buff is active by YOU and above threshold -> GREEN_MINE (do not overwrite)
    -- 2. If buff is active by SOMEONE ELSE -> rotate to the next priority buff!
    -- 3. If buff is missing (or yours is expiring) -> NEEDS_BUFF / EXPIRING (unless you already maintain a lower-priority buff and reprioritizeOnDrop is off)
    -- 4. If all priority buffs are active -> GREEN_ALL!
    local allPresent = true
    local chosenBuff = nil
    local chosenState = nil

    for _, buffKey in ipairs(priorities) do
        if buffKey and buffKey ~= "NONE" then
            local bData = activeBuffs[buffKey]
            if not bData then
                allPresent = false
                if not chosenBuff and CanCastOrSim(buffKey) then
                    chosenBuff = buffKey
                    chosenState = "NEEDS_BUFF"
                end
            elseif bData.byPlayer then
                if bData.remaining and bData.remaining < threshold then
                    allPresent = false
                    if not chosenBuff and CanCastOrSim(buffKey) then
                        chosenBuff = buffKey
                        chosenState = "EXPIRING"
                    end
                else
                    -- Player already has this priority buff active and fresh
                    if not chosenBuff then
                        chosenBuff = buffKey
                        chosenState = "GREEN_MINE"
                    end
                    break
                end
            else
                -- Active from another Paladin: rotate to the next priority buff!
            end
        end
    end

    -- If player already maintains a buff on this unit (even if a higher priority from another paladin dropped)
    -- keep them GREEN by default so we never overwrite our own active buff unexpectedly.
    if myBuffKey and not reprioritizeOnDrop then
        if myBuffData.remaining and myBuffData.remaining < threshold then
            entry.state = "EXPIRING"
            entry.recommendedBuff = myBuffKey
        else
            entry.state = "GREEN_MINE"
            entry.recommendedBuff = myBuffKey
        end
    elseif allPresent then
        entry.state = myBuffKey and "GREEN_MINE" or "GREEN_ALL"
        entry.recommendedBuff = myBuffKey or priorities[1]
    elseif chosenState == "EXPIRING" then
        entry.state = "EXPIRING"
        entry.recommendedBuff = chosenBuff
    elseif chosenState == "GREEN_MINE" then
        entry.state = "GREEN_MINE"
        entry.recommendedBuff = chosenBuff
    elseif chosenBuff then
        entry.state = "NEEDS_BUFF"
        entry.recommendedBuff = chosenBuff
    else
        -- No known blessings match remaining missing priorities (e.g., low level paladin)
        entry.state = myBuffKey and "GREEN_MINE" or "NO_KNOWN"
        entry.recommendedBuff = myBuffKey
    end

    if entry.recommendedBuff and entry.recommendedBuff ~= "NONE" then
        local leftSpell, rightSpell, icon, leftIsGreater, rightIsGreater = self:GetCastSpells(entry.recommendedBuff)
        if isSimulated and not leftSpell then
            leftSpell = Data.GetFullBuffDisplayName(entry.recommendedBuff, false)
            rightSpell = leftSpell
        end
        entry.leftSpell = leftSpell
        entry.rightSpell = rightSpell
        entry.leftDisplay = Data.GetFullBuffDisplayName(entry.recommendedBuff, leftIsGreater)
        entry.rightDisplay = Data.GetFullBuffDisplayName(entry.recommendedBuff, rightIsGreater)
        entry.icon = icon or self:GetBuffIcon(entry.recommendedBuff)

        -- Range check using the spell we would cast
        if not isSimulated and unit ~= "player" and leftSpell then
            local inRange = API.IsSpellInRange(leftSpell, unit)
            if inRange == nil then
                inRange = API.UnitInRange(unit)
            end
            if inRange ~= nil then
                entry.inRange = inRange
            end
        end
    end

    return entry
end

-- Build simulated raid entries for Test Mode
function Scanner:BuildTestRoster()
    local testSpecs = {
        { name = "Arthas",   class = "PALADIN",   group = 1, buffs = { KINGS = { byPlayer = true, remaining = 3420 } } },
        { name = "Bolvar",   class = "WARRIOR",   group = 1, buffs = {} },
        { name = "Jaina",    class = "MAGE",      group = 1, buffs = { WISDOM = { byPlayer = false, remaining = 2900 } } },
        { name = "Anduin",   class = "PRIEST",    group = 1, buffs = { WISDOM = { byPlayer = true, remaining = 180 } } },
        { name = "Valeera",  class = "ROGUE",     group = 1, buffs = { KINGS = { byPlayer = false, remaining = 2400 }, MIGHT = { byPlayer = false, remaining = 2400 }, WISDOM = { byPlayer = false, remaining = 2400 } } },
        { name = "Guldan",   class = "WARLOCK",   group = 2, buffs = { KINGS = { byPlayer = false, remaining = 3100 } } },
        { name = "Malfurion",class = "DRUID",     group = 2, buffs = { KINGS = { byPlayer = true, remaining = 3500 } } },
        { name = "Thrall",   class = "SHAMAN",    group = 2, buffs = {} },
        { name = "Rexxar",   class = "HUNTER",    group = 2, buffs = { KINGS = { byPlayer = false, remaining = 2200 }, MIGHT = { byPlayer = true, remaining = 3100 } } },
        { name = "Varian",   class = "WARRIOR",   group = 2, buffs = {}, dead = true },
    }

    local list = {}
    for i, spec in ipairs(testSpecs) do
        local unit = (i == 1) and "player" or ("raid" .. i)
        local evaluated = self:EvaluateUnit(
            unit,
            spec.class,
            spec.name,
            spec.name,
            spec.group,
            spec.dead,
            false,
            spec.buffs,
            true
        )
        evaluated.isSimulated = true
        list[#list + 1] = evaluated
    end
    return list
end

-- Gather and evaluate all group/raid units
function Scanner:ScanRoster()
    local db = PaladinBuffsForeverDB
    local results

    if db and db.settings and db.settings.testMode then
        results = self:BuildTestRoster()
    else
        results = {}
        local function AddUnit(unit, subgroup)
            if not API.UnitExists(unit) then return end
            local _, classFile = UnitClass(unit)
            classFile = API.CleanString(classFile) or "WARRIOR"
            local fullName = API.UnitFullName(unit) or unit
            local shortName = API.UnitShortName(unit)
            local isDead = API.UnitIsDeadOrGhost(unit)
            local isOffline = not API.UnitIsConnected(unit)
            results[#results + 1] = self:EvaluateUnit(unit, classFile, fullName, shortName, subgroup, isDead, isOffline)
        end

        if IsInRaid() then
            local total = GetNumGroupMembers()
            for i = 1, total do
                local unit = "raid" .. i
                local _, _, subgroup = GetRaidRosterInfo(i)
                AddUnit(unit, subgroup or 1)
            end
        elseif IsInGroup() then
            AddUnit("player", 1)
            local count = GetNumSubgroupMembers()
            for i = 1, count do
                AddUnit("party" .. i, 1)
            end
        elseif db and db.settings and db.settings.showWhenSolo then
            AddUnit("player", 1)
        end
    end

    local sortMode = (db and db.settings and db.settings.sortMode) or "NEEDS_FIRST"
    local stateRank = {
        NEEDS_BUFF = 1,
        EXPIRING = 2,
        NO_KNOWN = 3,
        GREEN_MINE = 4,
        GREEN_ALL = 5,
        DEAD = 6,
        OFFLINE = 7,
    }

    table.sort(results, function(a, b)
        if sortMode == "NEEDS_FIRST" then
            local ra = stateRank[a.state] or 9
            local rb = stateRank[b.state] or 9
            if ra ~= rb then return ra < rb end
        elseif sortMode == "GROUP" then
            if a.subgroup ~= b.subgroup then return a.subgroup < b.subgroup end
        end
        local ca = Data.CLASS_INDEX[a.classFile] or 99
        local cb = Data.CLASS_INDEX[b.classFile] or 99
        if ca ~= cb then return ca < cb end
        return (a.shortName or "") < (b.shortName or "")
    end)

    return results
end
