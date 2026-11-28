local _, ns = ...

local L = {}

L.es = {
    ADDON_TITLE = "Paladin Buffs Forever",
    SHORT_TITLE = "PBF",
    LOADED = "|cffF48CBAPaladin Buffs Forever|r cargado. Usa |cff00d4aa/pbf|r para configurar.",
    MINIMAP_LINE1 = "Clic izquierdo: Mostrar/Ocultar panel",
    MINIMAP_LINE2 = "Clic derecho: Abrir configuración",
    MINIMAP_LINE3 = "Arrastrar: Mover icono",

    -- Blessings
    BUFF_KINGS = "Reyes",
    BUFF_WISDOM = "Sabiduría",
    BUFF_MIGHT = "Poderío",
    BUFF_SALVATION = "Salvación",
    BUFF_LIGHT = "Luz",
    BUFF_SANCTUARY = "Santuario",
    BUFF_NONE = "Ninguno",

    FULL_BUFF_KINGS = "Bendición de los Reyes",
    FULL_BUFF_WISDOM = "Bendición de sabiduría",
    FULL_BUFF_MIGHT = "Bendición de poderío",
    FULL_BUFF_SALVATION = "Bendición de salvación",
    FULL_BUFF_LIGHT = "Bendición de Luz",
    FULL_BUFF_SANCTUARY = "Bendición de santuario",

    FULL_GREATER_KINGS = "Bendición superior de reyes",
    FULL_GREATER_WISDOM = "Bendición superior de sabiduría",
    FULL_GREATER_MIGHT = "Bendición superior de poderío",
    FULL_GREATER_SALVATION = "Bendición superior de salvación",
    FULL_GREATER_LIGHT = "Bendición superior de Luz",
    FULL_GREATER_SANCTUARY = "Bendición superior de santuario",

    -- Auras
    AURA_ANY = "Cualquier Aura",
    AURA_DEVOTION = "Aura de devoción",
    AURA_RETRIBUTION = "Aura de reprensión",
    AURA_CONCENTRATION = "Aura de concentración",
    AURA_SHADOW_RES = "Aura de resistencia a las Sombras",
    AURA_FROST_RES = "Aura de resistencia a la Escarcha",
    AURA_FIRE_RES = "Aura de resistencia al Fuego",
    AURA_SANCTITY = "Aura de santidad",
    AURA_CRUSADER = "Aura de cruzado",

    AURA_MISSING = "SIN AURA",
    AURA_OTHER = "Aura ajena",
    AURA_OK = "Aura activa",
    AURA_TOOLTIP_TITLE = "Estado del Aura de Paladín",
    AURA_TOOLTIP_MISSING = "No tienes ningún aura activa (o no es el aura seleccionada). ¡Haz clic izquierdo para activarla!",
    AURA_TOOLTIP_OTHER = "El aura activa pertenece a otro paladín. Haz clic izquierdo para activar la tuya.",
    AURA_TOOLTIP_OK = "Aura activa y renovada.",
    AURA_TOOLTIP_CONTROLS = "Clic izq: Activar aura | Clic der / Rueda: Cambiar aura",

    -- Classes
    CLASS_WARLOCK = "Brujo",
    CLASS_MAGE = "Mago",
    CLASS_PRIEST = "Sacerdote",
    CLASS_WARRIOR = "Guerrero",
    CLASS_PALADIN = "Paladín",
    CLASS_ROGUE = "Pícaro",
    CLASS_DRUID = "Druida",
    CLASS_SHAMAN = "Chamán",
    CLASS_HUNTER = "Cazador",

    -- Grid & Unit Status
    STATUS_NEEDS_BUFF = "Necesita bendición",
    STATUS_EXPIRING = "Por expirar",
    STATUS_BUFFED_ME = "Tu bufo activo en su puesto de rotación",
    STATUS_ALL_BUFFED = "Ya tiene todos los bufos",
    STATUS_DEAD = "Muerto",
    STATUS_OFFLINE = "Desconectado",
    STATUS_NO_KNOWN = "Sin bendiciones aprendidas",
    OUT_OF_RANGE = "Fuera de rango",
    CAST_BY_YOU = "Por ti",
    CAST_BY_OTHER = "Por otro paladín",
    PRIORITIES_LABEL = "Prioridades:",
    ACTIVE_BUFFS_LABEL = "Bendiciones activas:",
    NONE_ACTIVE = "Ninguna",
    NEXT_CAST_LEFT = "Clic izq: %s",
    NEXT_CAST_RIGHT = "Clic der: %s",
    ALREADY_GREEN_TIP = "Ya está en verde para no sobrescribir. Shift+Clic izq para forzar.",
    LOCKED = "Bloqueado",
    UNLOCKED = "Desbloqueado",
    AUTO_BUFF = "Auto",
    AUTO_TOOLTIP = "Lanza automáticamente la siguiente bendición necesaria en rango.",
    AUTO_NONE = "Todos los jugadores en rango están bufados.",

    -- Config Window
    CFG_TITLE = "Configuración - Paladin Buffs Forever",
    TAB_PRIORITIES = "Prioridades",
    TAB_UI = "Interfaz",
    TAB_AURA = "Aura y Hechizos",

    CFG_PRIO_DESC = "Configura el orden de prioridad (1º -> 2º -> 3º) por clase. Si otro paladín ya aplicó un bufo, el addon rotará automáticamente al siguiente.",
    CFG_PRIO_HINT = "Haz clic en una insignia para cambiar el bufo o usa < > para intercambiar el orden.",
    CFG_RESET_DEFAULTS = "Restaurar por defecto",
    CFG_DEFAULTS_RESTORED = "Prioridades restauradas a los valores por defecto.",

    CFG_COLUMNS = "Columnas del grid",
    CFG_TILE_SIZE = "Tamaño de casilla (px)",
    CFG_SCALE = "Escala del panel",
    CFG_REFRESH_MIN = "Avisar expiración (min)",
    CFG_SORT_MODE = "Ordenación",
    SORT_NEEDS_FIRST = "Necesitan bufo primero",
    SORT_CLASS = "Por clase",
    SORT_GROUP = "Por grupo",

    CFG_SHOW_SOLO = "Mostrar en solitario",
    CFG_LOCK_FRAME = "Bloquear posición del panel",
    CFG_SHOW_PIPS = "Mostrar indicadores (R/S/P)",
    CFG_SHOW_TIMER = "Mostrar tiempo restante",
    CFG_SHOW_NAMES = "Mostrar nombres en casillas",
    CFG_HIDE_GREEN_RAID = "Solo pendientes en Banda/BG (ocultar verdes)",
    CFG_FADE_ALL_GREEN = "Auto-atenuar cuando todo está en verde",
    CFG_ONLY_PALADIN = "Mostrar solo en Paladín",
    CFG_SHOW_MINIMAP = "Mostrar botón del minimapa",
    CFG_TEST_MODE = "Modo prueba (simular banda)",

    CFG_PREF_AURA = "Aura preferida",
    CFG_AURA_WARN_OTHER = "Marcar en rojo si el aura es de otro paladín",
    CFG_AUTO_GREATER_RAID = "Bendición Mayor automática en Banda (si tienes Símbolos)",
    CFG_LEFT_PREFER_GREATER = "Preferir Bendición Mayor siempre en clic izq.",
    CFG_REPRIORITIZE_DROP = "Re-priorizar si cae un bufo superior puesto por otro",
    SYMBOLS_REMAINING = "Símbolos de Reyes: %d",
    CFG_LANGUAGE = "Idioma / Language",
    LANG_ES = "Español",
    LANG_EN = "English",

    HELP_1 = "/pbf — Mostrar/ocultar el panel",
    HELP_2 = "/pbf config — Abrir ventana de configuración",
    HELP_3 = "/pbf test — Activar/desactivar modo prueba de banda",
    HELP_4 = "/pbf lock — Bloquear/desbloquear posición",
    HELP_5 = "/pbf reset — Centrar posición del panel",
}

L.en = {
    ADDON_TITLE = "Paladin Buffs Forever",
    SHORT_TITLE = "PBF",
    LOADED = "|cffF48CBAPaladin Buffs Forever|r loaded. Use |cff00d4aa/pbf|r to configure.",
    MINIMAP_LINE1 = "Left-click: Toggle HUD",
    MINIMAP_LINE2 = "Right-click: Open Settings",
    MINIMAP_LINE3 = "Drag: Move icon",

    BUFF_KINGS = "Kings",
    BUFF_WISDOM = "Wisdom",
    BUFF_MIGHT = "Might",
    BUFF_SALVATION = "Salvation",
    BUFF_LIGHT = "Light",
    BUFF_SANCTUARY = "Sanctuary",
    BUFF_NONE = "None",

    FULL_BUFF_KINGS = "Blessing of Kings",
    FULL_BUFF_WISDOM = "Blessing of Wisdom",
    FULL_BUFF_MIGHT = "Blessing of Might",
    FULL_BUFF_SALVATION = "Blessing of Salvation",
    FULL_BUFF_LIGHT = "Blessing of Light",
    FULL_BUFF_SANCTUARY = "Blessing of Sanctuary",

    FULL_GREATER_KINGS = "Greater Blessing of Kings",
    FULL_GREATER_WISDOM = "Greater Blessing of Wisdom",
    FULL_GREATER_MIGHT = "Greater Blessing of Might",
    FULL_GREATER_SALVATION = "Greater Blessing of Salvation",
    FULL_GREATER_LIGHT = "Greater Blessing of Light",
    FULL_GREATER_SANCTUARY = "Greater Blessing of Sanctuary",

    AURA_ANY = "Any Aura",
    AURA_DEVOTION = "Devotion Aura",
    AURA_RETRIBUTION = "Retribution Aura",
    AURA_CONCENTRATION = "Concentration Aura",
    AURA_SHADOW_RES = "Shadow Resistance Aura",
    AURA_FROST_RES = "Frost Resistance Aura",
    AURA_FIRE_RES = "Fire Resistance Aura",
    AURA_SANCTITY = "Sanctity Aura",
    AURA_CRUSADER = "Crusader Aura",

    AURA_MISSING = "NO AURA",
    AURA_OTHER = "Other's Aura",
    AURA_OK = "Aura Active",
    AURA_TOOLTIP_TITLE = "Paladin Aura Status",
    AURA_TOOLTIP_MISSING = "No active aura (or selected aura is missing). Left-click to cast!",
    AURA_TOOLTIP_OTHER = "Active aura belongs to another Paladin. Left-click to cast yours.",
    AURA_TOOLTIP_OK = "Aura active and up to date.",
    AURA_TOOLTIP_CONTROLS = "Left-click: Cast aura | Right-click / Wheel: Cycle aura",

    CLASS_WARLOCK = "Warlock",
    CLASS_MAGE = "Mage",
    CLASS_PRIEST = "Priest",
    CLASS_WARRIOR = "Warrior",
    CLASS_PALADIN = "Paladin",
    CLASS_ROGUE = "Rogue",
    CLASS_DRUID = "Druid",
    CLASS_SHAMAN = "Shaman",
    CLASS_HUNTER = "Hunter",

    STATUS_NEEDS_BUFF = "Needs blessing",
    STATUS_EXPIRING = "Expiring soon",
    STATUS_BUFFED_ME = "Your buff active in rotation slot",
    STATUS_ALL_BUFFED = "Has all priority buffs",
    STATUS_DEAD = "Dead",
    STATUS_OFFLINE = "Offline",
    STATUS_NO_KNOWN = "No blessings learned",
    OUT_OF_RANGE = "Out of range",
    CAST_BY_YOU = "By you",
    CAST_BY_OTHER = "By another Paladin",
    PRIORITIES_LABEL = "Priorities:",
    ACTIVE_BUFFS_LABEL = "Active blessings:",
    NONE_ACTIVE = "None",
    NEXT_CAST_LEFT = "Left-click: %s",
    NEXT_CAST_RIGHT = "Right-click: %s",
    ALREADY_GREEN_TIP = "Green to prevent overwriting. Shift+Left-click to force.",
    LOCKED = "Locked",
    UNLOCKED = "Unlocked",
    AUTO_BUFF = "Auto",
    AUTO_TOOLTIP = "Automatically casts the next needed blessing in range.",
    AUTO_NONE = "All in-range players are buffed.",

    CFG_TITLE = "Settings - Paladin Buffs Forever",
    TAB_PRIORITIES = "Priorities",
    TAB_UI = "Interface",
    TAB_AURA = "Aura & Casting",

    CFG_PRIO_DESC = "Configure priority order (1st -> 2nd -> 3rd) per class. When another Paladin already applied a buff, the addon automatically rotates to the next one.",
    CFG_PRIO_HINT = "Click a badge to change the blessing or use < > to swap priority order.",
    CFG_RESET_DEFAULTS = "Reset to Defaults",
    CFG_DEFAULTS_RESTORED = "Priorities restored to defaults.",

    CFG_COLUMNS = "Grid Columns",
    CFG_TILE_SIZE = "Tile Size (px)",
    CFG_SCALE = "HUD Scale",
    CFG_REFRESH_MIN = "Refresh Threshold (min)",
    CFG_SORT_MODE = "Sort Order",
    SORT_NEEDS_FIRST = "Needs Buff First",
    SORT_CLASS = "By Class",
    SORT_GROUP = "By Group",

    CFG_SHOW_SOLO = "Show when solo",
    CFG_LOCK_FRAME = "Lock panel position",
    CFG_SHOW_PIPS = "Show mini buff badges (K/W/M)",
    CFG_SHOW_TIMER = "Show remaining duration",
    CFG_SHOW_NAMES = "Show player names on tiles",
    CFG_HIDE_GREEN_RAID = "Compact Raid/BG (hide green tiles)",
    CFG_FADE_ALL_GREEN = "Auto-fade when all buffs & aura are green",
    CFG_ONLY_PALADIN = "Only show on Paladin",
    CFG_SHOW_MINIMAP = "Show minimap button",
    CFG_TEST_MODE = "Test mode (simulate raid)",

    CFG_PREF_AURA = "Preferred Aura",
    CFG_AURA_WARN_OTHER = "Show red warning if aura belongs to another Paladin",
    CFG_AUTO_GREATER_RAID = "Auto Greater Blessing in Raid (if you have Symbols)",
    CFG_LEFT_PREFER_GREATER = "Always prefer Greater Blessing on Left-click",
    CFG_REPRIORITIZE_DROP = "Re-prioritize if a higher priority buff from another Paladin drops",
    SYMBOLS_REMAINING = "Symbols of Kings: %d",
    CFG_LANGUAGE = "Language / Idioma",
    LANG_ES = "Español",
    LANG_EN = "English",

    HELP_1 = "/pbf — Toggle HUD visibility",
    HELP_2 = "/pbf config — Open configuration window",
    HELP_3 = "/pbf test — Toggle simulated raid test mode",
    HELP_4 = "/pbf lock — Lock/unlock HUD position",
    HELP_5 = "/pbf reset — Reset HUD position to center",
}

function ns.GetLanguage()
    local db = PaladinBuffsForeverDB
    local lang = db and db.settings and db.settings.language
    if lang == "en" or lang == "es" then
        return lang
    end
    return "en"
end

function ns.T(key, ...)
    local lang = ns.GetLanguage()
    local tbl = L[lang] or L.en
    local str = tbl[key] or L.en[key] or key
    if select("#", ...) > 0 then
        return string.format(str, ...)
    end
    return str
end
