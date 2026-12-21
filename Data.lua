local _, ns = ...

local Data = {}
ns.Data = Data

Data.WHITE = "Interface\\Buttons\\WHITE8X8"

-- Ordered list of classes supported on WoW Forever
Data.CLASS_ORDER = {
    "WARLOCK",
    "MAGE",
    "PRIEST",
    "WARRIOR",
    "PALADIN",
    "ROGUE",
    "DRUID",
    "SHAMAN",
    "HUNTER",
}

Data.CLASS_META = {
    WARLOCK = { localeKey = "CLASS_WARLOCK", icon = "Interface\\Icons\\ClassIcon_Warlock", color = { 0.53, 0.53, 0.93 } },
    MAGE    = { localeKey = "CLASS_MAGE",    icon = "Interface\\Icons\\ClassIcon_Mage",    color = { 0.25, 0.78, 0.92 } },
    PRIEST  = { localeKey = "CLASS_PRIEST",  icon = "Interface\\Icons\\ClassIcon_Priest",  color = { 1.00, 1.00, 1.00 } },
    WARRIOR = { localeKey = "CLASS_WARRIOR", icon = "Interface\\Icons\\ClassIcon_Warrior", color = { 0.78, 0.61, 0.43 } },
    PALADIN = { localeKey = "CLASS_PALADIN", icon = "Interface\\Icons\\ClassIcon_Paladin", color = { 0.96, 0.55, 0.73 } },
    ROGUE   = { localeKey = "CLASS_ROGUE",   icon = "Interface\\Icons\\ClassIcon_Rogue",   color = { 1.00, 0.96, 0.41 } },
    DRUID   = { localeKey = "CLASS_DRUID",   icon = "Interface\\Icons\\ClassIcon_Druid",   color = { 1.00, 0.49, 0.04 } },
    SHAMAN  = { localeKey = "CLASS_SHAMAN",  icon = "Interface\\Icons\\ClassIcon_Shaman",  color = { 0.00, 0.44, 0.87 } },
    HUNTER  = { localeKey = "CLASS_HUNTER",  icon = "Interface\\Icons\\ClassIcon_Hunter",  color = { 0.67, 0.83, 0.45 } },
}

Data.CLASS_INDEX = {}
for idx, classFile in ipairs(Data.CLASS_ORDER) do
    Data.CLASS_INDEX[classFile] = idx
end

Data.ROLE_ORDER = { "TANK", "HEALER", "DAMAGER" }

Data.ROLE_META = {
    TANK    = { localeKey = "ROLE_TANK",    color = { 0.35, 0.72, 1.00 }, icon = "Interface\\Icons\\Ability_Warrior_DefensiveStance" },
    HEALER  = { localeKey = "ROLE_HEALER",  color = { 0.30, 0.92, 0.45 }, icon = "Interface\\Icons\\Spell_Holy_FlashHeal" },
    DAMAGER = { localeKey = "ROLE_DAMAGER", color = { 1.00, 0.42, 0.38 }, icon = "Interface\\Icons\\Ability_DualWield" },
}

Data.CLASS_ROLES = {
    WARLOCK = { "DAMAGER" },
    MAGE    = { "DAMAGER" },
    PRIEST  = { "HEALER", "DAMAGER" },
    WARRIOR = { "TANK", "DAMAGER" },
    PALADIN = { "TANK", "HEALER", "DAMAGER" },
    ROGUE   = { "DAMAGER" },
    DRUID   = { "TANK", "HEALER", "DAMAGER" },
    SHAMAN  = { "HEALER", "DAMAGER" },
    HUNTER  = { "DAMAGER" },
}

Data.CLASS_DEFAULT_ROLE = {
    WARLOCK = "DAMAGER",
    MAGE    = "DAMAGER",
    PRIEST  = "HEALER",
    WARRIOR = "DAMAGER",
    PALADIN = "DAMAGER",
    ROGUE   = "DAMAGER",
    DRUID   = "HEALER",
    SHAMAN  = "HEALER",
    HUNTER  = "DAMAGER",
}

function Data.ResolveClassRole(classFile, role)
    local c = classFile or "WARRIOR"
    local validRoles = Data.CLASS_ROLES[c]
    if validRoles and role then
        for _, r in ipairs(validRoles) do
            if r == role then
                return role
            end
        end
    end
    return Data.CLASS_DEFAULT_ROLE[c] or "DAMAGER"
end

function Data.GetPriorityKey(classFile, role)
    local c = classFile or "WARRIOR"
    local r = Data.ResolveClassRole(c, role)
    return c .. "_" .. r
end

-- Exact default priority order per class & role (only Kings, Wisdom, Might exist)
Data.DEFAULT_PRIORITIES = {
    WARLOCK_DAMAGER = { "KINGS", "WISDOM", "MIGHT" },
    MAGE_DAMAGER    = { "WISDOM", "KINGS", "MIGHT" },
    PRIEST_HEALER   = { "WISDOM", "KINGS", "MIGHT" },
    PRIEST_DAMAGER  = { "WISDOM", "KINGS", "MIGHT" },
    WARRIOR_TANK    = { "KINGS", "MIGHT", "WISDOM" },
    WARRIOR_DAMAGER = { "MIGHT", "KINGS", "WISDOM" },
    PALADIN_TANK    = { "KINGS", "WISDOM", "MIGHT" },
    PALADIN_HEALER  = { "WISDOM", "KINGS", "MIGHT" },
    PALADIN_DAMAGER = { "MIGHT", "KINGS", "WISDOM" },
    ROGUE_DAMAGER   = { "KINGS", "MIGHT", "WISDOM" },
    DRUID_TANK      = { "KINGS", "MIGHT", "WISDOM" },
    DRUID_HEALER    = { "WISDOM", "KINGS", "MIGHT" },
    DRUID_DAMAGER   = { "KINGS", "MIGHT", "WISDOM" },
    SHAMAN_HEALER   = { "WISDOM", "KINGS", "MIGHT" },
    SHAMAN_DAMAGER  = { "KINGS", "WISDOM", "MIGHT" },
    HUNTER_DAMAGER  = { "KINGS", "MIGHT", "WISDOM" },
}

-- Blessing definitions (highest rank first so we always cast the best learned rank)
Data.BUFF_ORDER = { "KINGS", "WISDOM", "MIGHT" }
Data.CORE_BUFFS = { "KINGS", "WISDOM", "MIGHT" }

Data.BUFFS = {
    KINGS = {
        key = "KINGS",
        localeKey = "BUFF_KINGS",
        shortES = "R",
        shortEN = "K",
        color = { 0.42, 0.68, 1.00 },
        fallbackIcon = "Interface\\Icons\\Spell_Magic_MageArmor",
        greaterIcon = "Interface\\Icons\\Spell_Magic_GreaterBlessingofKings",
        normalRanks = { 20217 },
        greaterRanks = { 25898 },
    },
    WISDOM = {
        key = "WISDOM",
        localeKey = "BUFF_WISDOM",
        shortES = "S",
        shortEN = "W",
        color = { 0.25, 0.88, 0.98 },
        fallbackIcon = "Interface\\Icons\\Spell_Holy_SealOfWisdom",
        greaterIcon = "Interface\\Icons\\Spell_Holy_GreaterBlessingofWisdom",
        normalRanks = { 27142, 25290, 19854, 19853, 19852, 19850, 19742 },
        greaterRanks = { 27143, 25918, 25894 },
    },
    MIGHT = {
        key = "MIGHT",
        localeKey = "BUFF_MIGHT",
        shortES = "P",
        shortEN = "M",
        color = { 0.98, 0.66, 0.20 },
        fallbackIcon = "Interface\\Icons\\Spell_Holy_FistOfJustice",
        greaterIcon = "Interface\\Icons\\Spell_Holy_GreaterBlessingofKings",
        normalRanks = { 27140, 25291, 19838, 19837, 19836, 19835, 19834, 19740 },
        greaterRanks = { 27141, 25916, 25782 },
        altNamesSpellIDs = { 425600 }, -- Horn of Lordaeron compatibility if present
    },
}

-- Paladin Auras (highest rank first)
Data.AURA_ORDER = {
    "ANY",
    "DEVOTION",
    "RETRIBUTION",
    "CONCENTRATION",
    "SHADOW_RES",
    "FROST_RES",
    "FIRE_RES",
    "SANCTITY",
    "CRUSADER",
}

Data.AURAS = {
    DEVOTION = {
        key = "DEVOTION",
        localeKey = "AURA_DEVOTION",
        icon = "Interface\\Icons\\Spell_Holy_DevotionAura",
        ranks = { 1233344, 17232, 10293, 10292, 1032, 10291, 643, 10290, 8258, 1876, 465 },
    },
    RETRIBUTION = {
        key = "RETRIBUTION",
        localeKey = "AURA_RETRIBUTION",
        icon = "Interface\\Icons\\Spell_Holy_AuraOfLight",
        ranks = { 1232703, 463621, 463620, 449669, 420998, 13008, 10301, 10300, 10299, 10298, 8990, 7294 },
    },
    CONCENTRATION = {
        key = "CONCENTRATION",
        localeKey = "AURA_CONCENTRATION",
        icon = "Interface\\Icons\\Spell_Holy_MindSooth",
        ranks = { 19746 },
    },
    SHADOW_RES = {
        key = "SHADOW_RES",
        localeKey = "AURA_SHADOW_RES",
        icon = "Interface\\Icons\\Spell_Shadow_SealOfKings",
        ranks = { 19896, 19895, 19876 },
    },
    FROST_RES = {
        key = "FROST_RES",
        localeKey = "AURA_FROST_RES",
        icon = "Interface\\Icons\\Spell_Frost_WizardMark",
        ranks = { 19898, 19897, 19888 },
    },
    FIRE_RES = {
        key = "FIRE_RES",
        localeKey = "AURA_FIRE_RES",
        icon = "Interface\\Icons\\Spell_Fire_SealOfFire",
        ranks = { 19900, 19899, 19891 },
    },
    SANCTITY = {
        key = "SANCTITY",
        localeKey = "AURA_SANCTITY",
        icon = "Interface\\Icons\\Spell_Holy_MindVision",
        ranks = { 20218 },
    },
    CRUSADER = {
        key = "CRUSADER",
        localeKey = "AURA_CRUSADER",
        icon = "Interface\\Icons\\Spell_Holy_CrusaderAura",
        ranks = { 32223 },
    },
}

Data.DEFAULT_AURA_PRIORITIES = {
    "DEVOTION",
    "RETRIBUTION",
    "SHADOW_RES",
    "FROST_RES",
    "FIRE_RES",
    "CONCENTRATION",
}

Data.AURA_PRIORITY_CHOICES = {
    "DEVOTION",
    "RETRIBUTION",
    "CONCENTRATION",
    "SHADOW_RES",
    "FROST_RES",
    "FIRE_RES",
    "SANCTITY",
    "CRUSADER",
    "NONE",
}

Data.ELEMENTAL_AURAS = {
    SHADOW_RES = true,
    FROST_RES = true,
    FIRE_RES = true,
}

function Data.CopyDefaultAuraPriorities()
    local copy = {}
    for i, auraKey in ipairs(Data.DEFAULT_AURA_PRIORITIES) do
        copy[i] = auraKey
    end
    return copy
end

function Data.GetAuraDisplayName(auraKey)
    if not auraKey or auraKey == "NONE" then
        return ns.T("BUFF_NONE")
    end
    if auraKey == "ANY" then
        return ns.T("AURA_ANY")
    end
    local meta = Data.AURAS[auraKey]
    if not meta then return tostring(auraKey) end
    if meta.customName then return meta.customName end
    return ns.T(meta.localeKey)
end

Data.RIGHTEOUS_FURY_ID = 25780
Data.SEAL_OF_FURY_ID = 1311656
Data.TANK_TALENT_SPELL_IDS = { 20925, 31935, 53595 } -- Holy Shield, Avenger's Shield, Hammer of the Righteous

Data.SHORT_BLESSING_IDS = {
    1022,  -- Blessing of Protection
    1044,  -- Blessing of Freedom
    6940,  -- Blessing of Sacrifice
}

function Data.CopyDefaultPriorities()
    local copy = {}
    for prioKey, list in pairs(Data.DEFAULT_PRIORITIES) do
        copy[prioKey] = {}
        for i, buffKey in ipairs(list) do
            copy[prioKey][i] = buffKey
        end
    end
    return copy
end

function Data.GetPrioritiesForClassRole(db, classFile, role)
    local prioKey = Data.GetPriorityKey(classFile, role)
    return (db and db.priorities and db.priorities[prioKey])
        or Data.DEFAULT_PRIORITIES[prioKey]
        or Data.DEFAULT_PRIORITIES.WARRIOR_DAMAGER
end

function Data.GetRoleDisplayName(role)
    local meta = Data.ROLE_META[role]
    if not meta then return tostring(role or "") end
    return ns.T(meta.localeKey)
end

function Data.GetBuffShortTag(buffKey)
    local meta = Data.BUFFS[buffKey]
    if not meta then return "?" end
    return ns.GetLanguage() == "es" and meta.shortES or meta.shortEN
end

function Data.GetBuffDisplayName(buffKey)
    if not buffKey or buffKey == "NONE" then
        return ns.T("BUFF_NONE")
    end
    local meta = Data.BUFFS[buffKey]
    if not meta then return tostring(buffKey) end
    return ns.T(meta.localeKey)
end

function Data.GetFullBuffDisplayName(buffKey, isGreater)
    if not buffKey or buffKey == "NONE" then
        return ns.T("BUFF_NONE")
    end
    local prefix = isGreater and "FULL_GREATER_" or "FULL_BUFF_"
    return ns.T(prefix .. buffKey)
end

function Data.GetClassDisplayName(classFile)
    local meta = Data.CLASS_META[classFile]
    if not meta then return tostring(classFile) end
    return ns.T(meta.localeKey)
end
