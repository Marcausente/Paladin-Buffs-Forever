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
Scanner.knownRF = nil      -- { spellID, name, icon }
Scanner.spellLookup = {}   -- [spellName or spellID] = { kind = "BUFF"|"AURA"|"RF"|"SEAL"|"SHORT", key = ..., isGreater = bool }

-- Remembered cast state during combat / secret aura windows
local buffMemory = {}      -- [unitKey][buffKey] = { exp, dur, byPlayer, isGreater }
local auraMemory = {}      -- [auraKey] = { active, selfCast }
local rfMemory = nil       -- { exp, dur }
local pendingCast = nil    -- { unitKey, buffKey, isGreater, at }

local BLESSING_DURATION = 3600 -- 60 minutes on WoW Forever
local RF_DURATION = 1800       -- 30 minutes on WoW Forever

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

    -- Discover any Paladin auras directly from the player's Stance Bar (handles custom Forever IDs & ranks)
    local _, playerClass = UnitClass("player")
    if API.CleanString(playerClass) == "PALADIN" and _G.GetNumShapeshiftForms and _G.GetShapeshiftFormInfo then
        local okN, num = pcall(_G.GetNumShapeshiftForms)
        num = okN and API.CleanNumber(num, 0) or 0
        for i = 1, num do
            local ok, barIcon, _, _, spellID = pcall(_G.GetShapeshiftFormInfo, i)
            spellID = ok and API.CleanNumber(spellID, 0) or 0
            if spellID > 0 then
                local sName, sIcon = API.GetSpellInfo(spellID)
                if sName and sName ~= "" then
                    local matchedKey = nil
                    local existing = self.spellLookup[spellID] or self.spellLookup[sName]
                    if existing and existing.kind == "AURA" then
                        matchedKey = existing.key
                    end

                    if not matchedKey then
                        -- Dynamic custom Forever Paladin aura (e.g. "Aura de castigo" / custom stance aura)
                        matchedKey = "CUSTOM_" .. tostring(spellID)
                        if not Data.AURAS[matchedKey] then
                            Data.AURAS[matchedKey] = {
                                key = matchedKey,
                                customName = sName,
                                icon = sIcon or API.CleanNumber(barIcon) or "Interface\\Icons\\Spell_Holy_AuraOfLight",
                                ranks = { spellID },
                            }
                            Data.AURA_ORDER[#Data.AURA_ORDER + 1] = matchedKey
                            Data.AURA_PRIORITY_CHOICES[#Data.AURA_PRIORITY_CHOICES] = matchedKey
                            Data.AURA_PRIORITY_CHOICES[#Data.AURA_PRIORITY_CHOICES + 1] = "NONE"
                        end
                    end

                    local entry = { kind = "AURA", key = matchedKey }
                    self.spellLookup[spellID] = entry
                    self.spellLookup[sName] = entry
                    if not self.knownAuras[matchedKey] then
                        self.knownAuras[matchedKey] = {
                            spellID = spellID,
                            name = sName,
                            icon = sIcon or API.CleanNumber(barIcon) or Data.AURAS[matchedKey].icon,
                        }
                    end
                end
            end
        end
    end

    for _, shortID in ipairs(Data.SHORT_BLESSING_IDS) do
        RecordSpellNames({ shortID }, { kind = "SHORT", key = "SHORT" })
    end

    self.knownRF = nil
    RecordSpellNames({ Data.RIGHTEOUS_FURY_ID }, { kind = "RF", key = "RF" })
    if API.IsSpellKnown(Data.RIGHTEOUS_FURY_ID) then
        local rfName, rfIcon = API.GetSpellInfo(Data.RIGHTEOUS_FURY_ID)
        if rfName then
            self.knownRF = {
                spellID = Data.RIGHTEOUS_FURY_ID,
                name = rfName,
                icon = rfIcon or "Interface\\Icons\\Spell_Holy_SealOfFury",
            }
        end
    end

    RecordSpellNames({ Data.SEAL_OF_FURY_ID }, { kind = "SEAL", key = "SEAL_OF_FURY" })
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

    local leftSpell, rightSpell, leftIcon, leftIsGreater, rightIsGreater, leftSpellID
    if useGreater then
        leftSpell = great.name
        leftSpellID = great.spellID
        leftIcon = great.icon
        leftIsGreater = true
        rightSpell = norm and norm.name or great.name
        rightIsGreater = (norm == nil)
    else
        leftSpell = norm and norm.name or (great and great.name)
        leftSpellID = (norm and norm.spellID) or (great and great.spellID)
        leftIcon = (norm and norm.icon) or (great and great.icon)
        leftIsGreater = (norm == nil and great ~= nil)
        rightSpell = (great and hasReagent) and great.name or (norm and norm.name)
        rightIsGreater = (great ~= nil and hasReagent) or (norm == nil and great ~= nil)
    end
    return leftSpell, rightSpell, leftIcon, leftIsGreater, rightIsGreater, leftSpellID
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
    elseif info.kind == "RF" then
        if API.IsAurasRestricted("player") then
            rfMemory = { exp = GetTime() + RF_DURATION, dur = RF_DURATION }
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

    if info.kind == "RF" then
        rfMemory = { exp = GetTime() + RF_DURATION, dur = RF_DURATION }
        return
    end

    if (info.kind == "BUFF" or info.kind == "SHORT") then
        local targetKey = pendingCast and (GetTime() - pendingCast.at) <= 8 and pendingCast.unitKey or nil
        local targetClass = pendingCast and (GetTime() - pendingCast.at) <= 8 and pendingCast.targetClass or nil
        pendingCast = nil

        -- Fallback target detection for Greater Blessings cast outside addon buttons (macros/bars)
        if not targetKey and info.kind == "BUFF" and info.isGreater then
            local fallbackUnit = nil
            if API.UnitExists("target") and UnitIsFriend("player", "target") then
                fallbackUnit = "target"
            elseif API.UnitExists("mouseover") and UnitIsFriend("player", "mouseover") then
                fallbackUnit = "mouseover"
            elseif API.UnitExists("player") then
                fallbackUnit = "player"
            end
            if fallbackUnit then
                targetKey = UnitMemoryKey(fallbackUnit)
                targetClass = API.CleanString(select(2, UnitClass(fallbackUnit)))
            end
        end

        if targetKey then
            local targetKeys = { targetKey }

            -- Greater Blessings apply to every visible alive group/raid member of the target's class
            if info.kind == "BUFF" and info.isGreater and targetClass then
                local seen = { [targetKey] = true }
                local function CollectIfClass(u)
                    if API.UnitExists(u) and not API.UnitIsDeadOrGhost(u) and API.UnitIsConnected(u) and API.UnitIsVisible(u) then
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
    local sawRestricted = false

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
                elseif aura.isFromPlayer ~= nil then
                    byPlayer = aura.isFromPlayer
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

-- Wipe cached self state on death so stale aura/RF/buff memory never persists across death/res
function Scanner:OnPlayerDied()
    wipe(auraMemory)
    rfMemory = nil
    local pKey = UnitMemoryKey("player")
    if pKey then
        buffMemory[pKey] = nil
    end
end

-- Check Paladin Aura status on player and group/raid paladins
-- Returns: { state = "OK"|"SWAP"|"OTHER"|"MISSING", activeKey, selfCast, targetKey, otherAuras, priorities, mode, castSpellName, castIcon }
function Scanner:ScanPlayerAura()
    local db = PaladinBuffsForeverDB
    local settings = db and db.settings
    local auraMode = (settings and settings.auraMode) or "AUTO"
    local prefKey = (settings and settings.preferredAura) or "ANY"
    local warnOther = settings and settings.warnOtherAura
    local priorities = (db and db.auraPriorities) or Data.DEFAULT_AURA_PRIORITIES

    local myName = API.UnitFullName("player") or ""
    local playerDead = API.UnitIsDeadOrGhost("player")
    local sawRestricted = false
    local numForms = 0
    if _G.GetNumShapeshiftForms then
        local okF, n = pcall(_G.GetNumShapeshiftForms)
        if okF then numForms = API.CleanNumber(n, 0) or 0 end
    end
    local currentForm = API.GetShapeshiftFormSafe()
    local stanceOff = (numForms > 0 and currentForm == 0)
    local barAuraKey = nil
    if not playerDead and not stanceOff then
        local barSpellID = API.GetActiveShapeshiftSpellID()
        if barSpellID then
            local bInfo = self.spellLookup[barSpellID]
            if bInfo and bInfo.kind == "AURA" then
                barAuraKey = bInfo.key
            end
        end
    else
        wipe(auraMemory)
    end

    local myAuraKey = barAuraKey
    local playerAuraSources = {} -- [auraKey] = { hasSelf = bool, hasOther = bool, otherName = string }
    local otherAuras = {}        -- [auraKey] = { byName = string, onPlayerBuff = bool }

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
                if playerDead or stanceOff then
                    isMine = false
                elseif aura.sourceUnit ~= nil then
                    isMine = API.UnitIsPlayer(aura.sourceUnit, "player")
                elseif barAuraKey then
                    isMine = (barAuraKey == info.key)
                else
                    local mem = auraMemory[info.key]
                    isMine = (mem ~= nil and mem.selfCast ~= false)
                end

                local src = playerAuraSources[info.key] or { hasSelf = false, hasOther = false }
                if isMine and not playerDead then
                    src.hasSelf = true
                    if not myAuraKey then myAuraKey = info.key end
                elseif not isMine then
                    src.hasOther = true
                    local oName = aura.sourceUnit and API.UnitFullName(aura.sourceUnit) or "?"
                    src.otherName = oName
                    otherAuras[info.key] = { byName = oName, onPlayerBuff = true }
                end
                playerAuraSources[info.key] = src
            end
        end
    end

    -- Scan other Paladins in our party / same raid subgroup to detect duplicate or active auras
    local function ScanOtherPaladin(unit)
        if not API.UnitExists(unit) or API.UnitIsPlayer(unit, "player") then return end
        if API.UnitIsDeadOrGhost(unit) or not API.UnitIsConnected(unit) then return end
        local _, classFile = UnitClass(unit)
        if API.CleanString(classFile) ~= "PALADIN" then return end
        local pName = API.UnitFullName(unit) or unit
        for i = 1, 64 do
            local aura = API.GetHelpfulAuraByIndex(unit, i)
            if not aura then break end
            if not aura.restricted then
                local info = (aura.spellId and aura.spellId > 0 and self.spellLookup[aura.spellId])
                    or (aura.name and self.spellLookup[aura.name])
                if info and info.kind == "AURA" then
                    local isOwnAura = aura.sourceUnit and API.UnitIsPlayer(aura.sourceUnit, unit)
                    if isOwnAura and not otherAuras[info.key] then
                        otherAuras[info.key] = { byName = pName, onPlayerBuff = false }
                    end
                end
            end
        end
    end

    if IsInRaid() then
        local mySubgroup = 1
        local total = GetNumGroupMembers()
        for i = 1, total do
            local u = "raid" .. i
            if API.UnitIsPlayer(u, "player") then
                mySubgroup = select(3, GetRaidRosterInfo(i)) or 1
                break
            end
        end
        for i = 1, total do
            local u = "raid" .. i
            local sub = select(3, GetRaidRosterInfo(i)) or 1
            if sub == mySubgroup then
                ScanOtherPaladin(u)
            end
        end
    elseif IsInGroup() then
        for i = 1, GetNumSubgroupMembers() do
            ScanOtherPaladin("party" .. i)
        end
    end

    -- Update / fallback auraMemory for combat & secret aura windows
    if playerDead or stanceOff then
        wipe(auraMemory)
        myAuraKey = nil
    elseif myAuraKey then
        wipe(auraMemory)
        auraMemory[myAuraKey] = { active = true, selfCast = true }
    elseif sawRestricted then
        for key, mem in pairs(auraMemory) do
            if mem.active and mem.selfCast then
                myAuraKey = key
                break
            end
        end
    else
        wipe(auraMemory)
    end

    -- Helper: does another paladin already cover `auraKey` cleanly (without causing ping-pong)?
    local function IsCoveredByOther(auraKey)
        local other = otherAuras[auraKey]
        if not other then return false end
        if myAuraKey ~= auraKey then return true end
        -- If both have the same aura: yield if their aura is on our buff bar OR alphabetically first
        if other.onPlayerBuff and not (playerAuraSources[auraKey] and playerAuraSources[auraKey].hasSelf) then
            return true
        end
        if other.byName and myName ~= "" and other.byName ~= "?" and other.byName < myName then
            return true
        end
        return false
    end

    local state, targetKey, activeKey, selfCast
    activeKey = myAuraKey
    selfCast = (myAuraKey ~= nil)

    if auraMode == "MANUAL" then
        local function PickManualFallback()
            if prefKey ~= "ANY" and self.knownAuras[prefKey] then
                return prefKey
            end
            for _, key in ipairs(Data.AURA_ORDER) do
                if key ~= "ANY" and self.knownAuras[key] then
                    return key
                end
            end
            return nil
        end

        targetKey = PickManualFallback()
        if prefKey == "ANY" then
            if myAuraKey then
                state = "OK"
            elseif next(otherAuras) then
                local firstOther = next(otherAuras)
                activeKey = firstOther
                selfCast = false
                state = warnOther and "OTHER" or "OK"
            else
                state = "MISSING"
            end
        else
            if myAuraKey == prefKey then
                state = "OK"
            elseif otherAuras[prefKey] and not myAuraKey then
                activeKey = prefKey
                selfCast = false
                state = warnOther and "OTHER" or "OK"
            elseif not self.knownAuras[prefKey] and myAuraKey then
                state = "OK"
            else
                state = myAuraKey and "SWAP" or "MISSING"
            end
        end
    else
        -- AUTO PRIORITY MODE:
        -- Walk priorities (default: Devotion -> Retribution -> Elementals)
        -- If another paladin covers an aura ahead of ours (or duplicates ours), rotate to next!
        -- In the elemental tier, if you already have one free elemental active, keep it (green);
        -- otherwise pick any free elemental (or fallback elemental if all are taken).
        local chosenKey = nil
        local reachedElementalTier = false

        for _, key in ipairs(priorities) do
            if key and key ~= "NONE" and self.knownAuras[key] then
                if Data.ELEMENTAL_AURAS[key] then
                    reachedElementalTier = true
                end
                if not IsCoveredByOther(key) then
                    if Data.ELEMENTAL_AURAS[key] and myAuraKey and Data.ELEMENTAL_AURAS[myAuraKey]
                        and self.knownAuras[myAuraKey] and not IsCoveredByOther(myAuraKey) then
                        chosenKey = myAuraKey
                    else
                        chosenKey = key
                    end
                    break
                end
            end
        end

        if not chosenKey then
            -- All configured priorities are already covered by other paladins!
            -- Prefer keeping player's active elemental (or any active aura), else pick any known elemental.
            if myAuraKey and (Data.ELEMENTAL_AURAS[myAuraKey] or not reachedElementalTier) then
                chosenKey = myAuraKey
            else
                for _, key in ipairs(priorities) do
                    if key and key ~= "NONE" and self.knownAuras[key] and Data.ELEMENTAL_AURAS[key] then
                        chosenKey = key
                        break
                    end
                end
                if not chosenKey then
                    for _, key in ipairs(priorities) do
                        if key and key ~= "NONE" and self.knownAuras[key] then
                            chosenKey = key
                            break
                        end
                    end
                end
            end
        end

        targetKey = chosenKey
        if not targetKey then
            state = myAuraKey and "OK" or "MISSING"
        elseif myAuraKey == targetKey then
            state = "OK"
        elseif myAuraKey == nil then
            state = "MISSING"
        else
            state = "SWAP"
        end
    end

    local targetSpell = targetKey and self.knownAuras[targetKey] or nil
    local displayIcon
    if (state == "MISSING" or state == "SWAP" or state == "OTHER") and targetSpell then
        displayIcon = targetSpell.icon
    elseif activeKey and self.knownAuras[activeKey] then
        displayIcon = self.knownAuras[activeKey].icon
    elseif targetSpell then
        displayIcon = targetSpell.icon
    elseif activeKey and Data.AURAS[activeKey] then
        displayIcon = Data.AURAS[activeKey].icon
    else
        displayIcon = Data.AURAS.DEVOTION.icon
    end

    return {
        mode = auraMode,
        state = state,
        activeKey = activeKey,
        selfCast = selfCast,
        targetKey = targetKey,
        otherAuras = otherAuras,
        priorities = priorities,
        castSpellName = targetSpell and targetSpell.name or nil,
        castIcon = displayIcon,
        hasAnyKnown = (targetSpell ~= nil),
    }
end

-- Detect whether the player is currently fulfilling a Tank role/spec
function Scanner:IsPlayerTank(hasSealOfFury, hasRFActive)
    local db = PaladinBuffsForeverDB
    local _, playerClass = UnitClass("player")
    if API.CleanString(playerClass) ~= "PALADIN" then
        return (db and db.settings and db.settings.testMode) and true or false
    end

    -- 1. Explicit Dungeon/Raid role assignment takes top precedence
    local role = API.UnitGroupRolesAssigned("player")
    if role == "TANK" then return true end
    if role == "HEALER" or role == "DAMAGER" then return false end

    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local u = "raid" .. i
            if API.UnitIsPlayer(u, "player") then
                local raidRole = select(10, GetRaidRosterInfo(i))
                if API.CleanString(raidRole) == "MAINTANK" then
                    return true
                end
                break
            end
        end
    end

    -- 2. Talent Specialization API if supported
    local specRole = API.GetPlayerSpecRole()
    if specRole == "TANK" then return true end
    if specRole == "HEALER" or specRole == "DAMAGER" then return false end

    -- 3. Classic/Forever fallback: Protection tank talent + Shield, or Tank Seal / RF active
    if hasSealOfFury or hasRFActive then
        return true
    end
    if API.HasShieldEquipped() then
        for _, sid in ipairs(Data.TANK_TALENT_SPELL_IDS) do
            if API.IsSpellKnown(sid) then
                return true
            end
        end
    end

    return false
end

-- Check Righteous Fury status for Tank alert
function Scanner:ScanPlayerRF()
    local db = PaladinBuffsForeverDB
    local settings = db and db.settings
    local rfMode = (settings and settings.rfMode) or "AUTO"
    local threshold = ((settings and settings.refreshMinutes) or 5) * 60

    local now = GetTime()
    local playerDead = API.UnitIsDeadOrGhost("player")
    local sawRestricted = false
    local hasRF, rfRemaining = false, nil
    local hasSealOfFury = false

    for i = 1, 64 do
        local aura = API.GetHelpfulAuraByIndex("player", i)
        if not aura then break end
        if aura.restricted then
            sawRestricted = true
        else
            local info = (aura.spellId and aura.spellId > 0 and self.spellLookup[aura.spellId])
                or (aura.name and self.spellLookup[aura.name])
            if info and info.kind == "RF" and not playerDead then
                hasRF = true
                if aura.expirationTime and aura.expirationTime > 0 then
                    rfRemaining = math.max(0, aura.expirationTime - now)
                    rfMemory = { exp = aura.expirationTime, dur = aura.duration and aura.duration > 0 and aura.duration or RF_DURATION }
                else
                    rfMemory = { exp = now + RF_DURATION, dur = RF_DURATION }
                end
            elseif info and info.kind == "SEAL" and not playerDead then
                hasSealOfFury = true
            end
        end
    end

    if playerDead then
        rfMemory = nil
        hasRF = false
        rfRemaining = nil
    elseif not hasRF and sawRestricted and rfMemory and rfMemory.exp > now then
        hasRF = true
        rfRemaining = rfMemory.exp - now
    elseif not hasRF and not sawRestricted then
        rfMemory = nil
    end

    local isTank = self:IsPlayerTank(hasSealOfFury, hasRF)
    local isSim = settings and settings.testMode
    local canKnowRF = (self.knownRF ~= nil) or isSim
    local visible = canKnowRF and ((rfMode == "ALWAYS") or (rfMode == "AUTO" and isTank))

    local state
    if not hasRF then
        state = "MISSING"
    elseif rfRemaining and rfRemaining < threshold then
        state = "EXPIRING"
    else
        state = "OK"
    end

    local _, defaultRFIcon = API.GetSpellInfo(Data.RIGHTEOUS_FURY_ID)
    return {
        visible = visible,
        isTank = isTank,
        state = state,
        remaining = rfRemaining,
        castSpellName = self.knownRF and self.knownRF.name or nil,
        icon = (self.knownRF and self.knownRF.icon) or defaultRFIcon or "Interface\\Icons\\Spell_Holy_SealOfFury",
    }
end

-- Role-identifying spell IDs for hybrid classes when UnitGroupRolesAssigned is NONE
local ROLE_AURA_SPELLS = {
    -- Druid
    [5487]    = "TANK",    -- Bear Form
    [9634]    = "TANK",    -- Dire Bear Form
    [768]     = "DAMAGER", -- Cat Form
    [24858]   = "DAMAGER", -- Moonkin Form
    [24907]   = "DAMAGER", -- Moonkin Aura
    [33891]   = "HEALER",  -- Tree of Life
    [65139]   = "HEALER",  -- Tree of Life (alt)
    -- Paladin
    [25780]   = "TANK",    -- Righteous Fury
    [1311656] = "TANK",    -- Seal of Fury
    -- Priest
    [15473]   = "DAMAGER", -- Shadowform
    [15286]   = "DAMAGER", -- Vampiric Embrace
}

-- Detect unit role ("TANK", "HEALER", or "DAMAGER")
function Scanner:DetectUnitRole(unit, classFile, raidIndex)
    local c = classFile or "WARRIOR"

    -- 1. Explicit Dungeon/Raid role assignment
    local assigned = API.UnitGroupRolesAssigned(unit)
    if assigned == "TANK" or assigned == "HEALER" or assigned == "DAMAGER" then
        return Data.ResolveClassRole(c, assigned)
    end

    if raidIndex and IsInRaid() then
        local raidRole = select(10, GetRaidRosterInfo(raidIndex))
        if API.CleanString(raidRole) == "MAINTANK" then
            return Data.ResolveClassRole(c, "TANK")
        end
    end

    -- 2. Player's own specialization / tank detection
    if API.UnitIsPlayer(unit, "player") then
        local specRole = API.GetPlayerSpecRole()
        if specRole == "TANK" or specRole == "HEALER" or specRole == "DAMAGER" then
            return Data.ResolveClassRole(c, specRole)
        end
        if c == "PALADIN" and self:IsPlayerTank(false, false) then
            return "TANK"
        end
    end

    -- 3. Pure DPS classes
    if c == "WARLOCK" or c == "MAGE" or c == "ROGUE" or c == "HUNTER" then
        return "DAMAGER"
    end

    -- 4. Buff / Shapeshift / PowerType heuristics for hybrids
    for i = 1, 64 do
        local aura = API.GetHelpfulAuraByIndex(unit, i)
        if not aura then break end
        if not aura.restricted and aura.spellId and aura.spellId > 0 then
            local inferred = ROLE_AURA_SPELLS[aura.spellId]
            if inferred then
                return Data.ResolveClassRole(c, inferred)
            end
        end
    end

    if c == "DRUID" then
        local pType = API.UnitPowerType(unit)
        if pType == 1 then
            return "TANK"
        elseif pType == 3 then
            return "DAMAGER"
        end
    end

    return Data.CLASS_DEFAULT_ROLE[c] or "DAMAGER"
end

-- Evaluate a single unit against configured class & role priorities
function Scanner:EvaluateUnit(unit, classFile, name, shortName, subgroup, isDead, isOffline, preScannedBuffs, isSimulated, classCtx, role)
    local db = PaladinBuffsForeverDB
    local threshold = ((db and db.settings and db.settings.refreshMinutes) or 5) * 60
    local reprioritizeOnDrop = db and db.settings and db.settings.reprioritizeOnHigherDrop
    local resolvedRole = Data.ResolveClassRole(classFile, role)
    local priorities = Data.GetPrioritiesForClassRole(db, classFile, resolvedRole)

    local activeBuffs = preScannedBuffs or self:ScanUnitBlessings(unit)
    local function CanCastOrSim(buffKey)
        if self:CanCastBuff(buffKey) then return true end
        return isSimulated and Data.BUFFS[buffKey] ~= nil
    end

    local entry = {
        unit = unit,
        isPlayer = (not isSimulated and API.UnitIsPlayer(unit, "player")) or (isSimulated and unit == "player") or false,
        name = name or shortName or unit,
        shortName = shortName or name or unit,
        classFile = classFile or "WARRIOR",
        role = resolvedRole,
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

    -- Check if the player already maintains one of this class's priority buffs on the unit,
    -- or any other blessing cast by the player (even outside the priority list).
    local myBuffKey, myBuffData
    for _, buffKey in ipairs(priorities) do
        if buffKey and buffKey ~= "NONE" and activeBuffs[buffKey] and activeBuffs[buffKey].byPlayer then
            myBuffKey = buffKey
            myBuffData = activeBuffs[buffKey]
            break
        end
    end

    local anyMyBuffKey, anyMyBuffData = myBuffKey, myBuffData
    if not anyMyBuffKey then
        for _, buffKey in ipairs(Data.BUFF_ORDER) do
            if activeBuffs[buffKey] and activeBuffs[buffKey].byPlayer then
                anyMyBuffKey = buffKey
                anyMyBuffData = activeBuffs[buffKey]
                break
            end
        end
    end

    entry.myActiveBuff = anyMyBuffKey
    entry.myRemaining = anyMyBuffData and anyMyBuffData.remaining or nil

    -- Walk class priorities in order:
    -- 1. If buff is active by YOU and above threshold -> GREEN_MINE (do not overwrite)
    -- 2. If buff is active by SOMEONE ELSE -> rotate to the next priority buff!
    -- 3. If buff is missing (or yours is expiring) -> NEEDS_BUFF / WRONG_BUFF / EXPIRING (unless you already maintain a lower-priority buff and reprioritizeOnDrop is off)
    -- 4. If all priority buffs are active -> GREEN_ALL!
    local allPresent = true
    local chosenBuff = nil
    local chosenState = nil

    for _, buffKey in ipairs(priorities) do
        if buffKey and buffKey ~= "NONE" then
            local bData = activeBuffs[buffKey]
            if not bData then
                -- If another paladin already maintains this higher priority across the class
                -- and WE maintain a Greater Blessing on this class, don't overwrite our Greater
                -- Blessing for a single straggler: rotate them to our class's Greater Blessing.
                local classCoveredByOther = classCtx and classCtx.myGreaterBuff and (classCtx.myGreaterBuff ~= buffKey)
                    and classCtx.otherActive and classCtx.otherActive[buffKey]
                if not classCoveredByOther then
                    allPresent = false
                    if not chosenBuff and CanCastOrSim(buffKey) then
                        chosenBuff = buffKey
                        chosenState = "NEEDS_BUFF"
                    end
                else
                    allPresent = false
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
        -- Red only when the unit has NO blessing from us; yellow when they have one of ours that isn't the priority
        entry.state = anyMyBuffKey and "WRONG_BUFF" or "NEEDS_BUFF"
        entry.recommendedBuff = chosenBuff
    else
        -- No known blessings match remaining missing priorities (e.g., low level paladin)
        entry.state = myBuffKey and "GREEN_MINE" or "NO_KNOWN"
        entry.recommendedBuff = myBuffKey
    end

    if entry.recommendedBuff and entry.recommendedBuff ~= "NONE" then
        local leftSpell, rightSpell, icon, leftIsGreater, rightIsGreater, leftSpellID = self:GetCastSpells(entry.recommendedBuff)
        if isSimulated and not leftSpell then
            leftSpell = Data.GetFullBuffDisplayName(entry.recommendedBuff, false)
            rightSpell = leftSpell
        end
        entry.leftSpell = leftSpell
        entry.rightSpell = rightSpell
        entry.leftDisplay = Data.GetFullBuffDisplayName(entry.recommendedBuff, leftIsGreater)
        entry.rightDisplay = Data.GetFullBuffDisplayName(entry.recommendedBuff, rightIsGreater)
        entry.icon = icon or self:GetBuffIcon(entry.recommendedBuff)

        -- Range check using the spell we would cast (plus UnitIsVisible fallback for far/cross-zone units)
        if not isSimulated and unit ~= "player" then
            if not API.UnitIsVisible(unit) then
                entry.inRange = false
            else
                local inRange = leftSpell and API.IsSpellInRange(leftSpell, unit)
                if inRange == nil and leftSpellID then
                    inRange = API.IsSpellInRange(leftSpellID, unit)
                end
                if inRange == nil then
                    inRange = API.UnitInRange(unit)
                end
                if inRange ~= nil then
                    entry.inRange = inRange
                end
            end
        end
    elseif not isSimulated and unit ~= "player" then
        if not API.UnitIsVisible(unit) then
            entry.inRange = false
        else
            local inRange = API.UnitInRange(unit)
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
        { name = "Arthas",   class = "PALADIN",   role = "TANK",    group = 1, buffs = { KINGS = { byPlayer = true, remaining = 3420 } } },
        { name = "Bolvar",   class = "WARRIOR",   role = "TANK",    group = 1, buffs = {} },
        { name = "Jaina",    class = "MAGE",      role = "DAMAGER", group = 1, buffs = { WISDOM = { byPlayer = false, remaining = 2900 } } },
        { name = "Anduin",   class = "PRIEST",    role = "HEALER",  group = 1, buffs = { WISDOM = { byPlayer = true, remaining = 180 } } },
        { name = "Valeera",  class = "ROGUE",     role = "DAMAGER", group = 1, buffs = { KINGS = { byPlayer = false, remaining = 2400 }, MIGHT = { byPlayer = false, remaining = 2400 }, WISDOM = { byPlayer = false, remaining = 2400 } } },
        { name = "Guldan",   class = "WARLOCK",   role = "DAMAGER", group = 2, buffs = { KINGS = { byPlayer = false, remaining = 3100 } } },
        { name = "Malfurion",class = "DRUID",     role = "HEALER",  group = 2, buffs = { KINGS = { byPlayer = false, remaining = 3500 } } },
        { name = "Broll",    class = "DRUID",     role = "TANK",    group = 2, buffs = {} },
        { name = "Thrall",   class = "SHAMAN",    role = "HEALER",  group = 2, buffs = {} },
        { name = "Rexxar",   class = "HUNTER",    role = "DAMAGER", group = 2, buffs = { KINGS = { byPlayer = false, remaining = 2200 }, MIGHT = { byPlayer = true, remaining = 3100 } } },
        { name = "Varian",   class = "WARRIOR",   role = "DAMAGER", group = 2, buffs = {}, dead = true },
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
            true,
            nil,
            spec.role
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
        local rawUnits = {}
        local classContexts = {}

        local function CollectUnit(unit, subgroup, raidIndex)
            if not API.UnitExists(unit) then return end
            local _, classFile = UnitClass(unit)
            classFile = API.CleanString(classFile) or "WARRIOR"
            local fullName = API.UnitFullName(unit) or unit
            local shortName = API.UnitShortName(unit)
            local isDead = API.UnitIsDeadOrGhost(unit)
            local isOffline = not API.UnitIsConnected(unit)
            local scanned = (not isDead and not isOffline) and self:ScanUnitBlessings(unit) or {}
            local role = (not isOffline) and self:DetectUnitRole(unit, classFile, raidIndex) or (Data.CLASS_DEFAULT_ROLE[classFile] or "DAMAGER")

            rawUnits[#rawUnits + 1] = {
                unit = unit,
                classFile = classFile,
                role = role,
                fullName = fullName,
                shortName = shortName,
                subgroup = subgroup,
                isDead = isDead,
                isOffline = isOffline,
                scanned = scanned,
            }

            if not isDead and not isOffline then
                local ctx = classContexts[classFile]
                if not ctx then
                    ctx = { myGreaterBuff = nil, otherActive = {} }
                    classContexts[classFile] = ctx
                end
                for bKey, bData in pairs(scanned) do
                    if bData.byPlayer and bData.isGreater then
                        ctx.myGreaterBuff = bKey
                    elseif not bData.byPlayer then
                        ctx.otherActive[bKey] = true
                    end
                end
            end
        end

        if IsInRaid() then
            local total = GetNumGroupMembers()
            for i = 1, total do
                local unit = "raid" .. i
                local _, _, subgroup = GetRaidRosterInfo(i)
                CollectUnit(unit, subgroup or 1, i)
            end
        elseif IsInGroup() then
            CollectUnit("player", 1)
            local count = GetNumSubgroupMembers()
            for i = 1, count do
                CollectUnit("party" .. i, 1)
            end
        elseif db and db.settings and db.settings.showWhenSolo then
            CollectUnit("player", 1)
        end

        for _, u in ipairs(rawUnits) do
            results[#results + 1] = self:EvaluateUnit(
                u.unit, u.classFile, u.fullName, u.shortName, u.subgroup,
                u.isDead, u.isOffline, u.scanned, false, classContexts[u.classFile], u.role
            )
        end
    end

    local sortMode = (db and db.settings and db.settings.sortMode) or "NEEDS_FIRST"
    local stateRank = {
        NEEDS_BUFF = 1,
        EXPIRING = 2,
        WRONG_BUFF = 3,
        NO_KNOWN = 4,
        GREEN_MINE = 5,
        GREEN_ALL = 6,
        DEAD = 7,
        OFFLINE = 8,
    }

    table.sort(results, function(a, b)
        if a.isPlayer ~= b.isPlayer then
            return a.isPlayer
        end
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
