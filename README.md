# Paladin Buffs Forever

A modern, compact Decursive-style Paladin Blessing & Aura manager built for **WoW Forever** (`Interface: 16001`). Designed to stay clean and non-invasive across solo play, 5-player dungeons, 40-player raids, and battlegrounds.

## Features

- **Compact Decursive-style Micro-Unit Grid**: Clickable secure unit tiles (`SecureActionButtonTemplate`) color-coded by status:
  - **Red**: Unit needs a blessing according to its class priority list.
  - **Amber**: Your active blessing is below the refresh threshold.
  - **Green**: Unit already has **your** blessing in the right rotation slot (normal left-click is protected so you don't accidentally overwrite it; `Shift+Left-Click` forces a recast) **or** already has **all** priority buffs active.
  - **Gray**: Dead, offline, or out of range.
- **Automatic Rotation Across Paladins**: If another Paladin already applied a class's #1 priority buff, the addon automatically rotates to the next priority buff for you.
- **Configurable Per-Class Priorities** (saved in `PaladinBuffsForeverDB`), with defaults:
  - **Warlock**: Kings → Wisdom → Might
  - **Mage**: Wisdom → Kings → Might
  - **Priest**: Wisdom → Kings → Might
  - **Warrior**: Kings → Might → Wisdom
  - **Paladin**: Kings → Might → Wisdom
  - **Rogue**: Kings → Might → Wisdom
  - **Druid**: Kings → Might → Wisdom
  - **Shaman**: Kings → Wisdom → Might
  - **Hunter**: Kings → Might → Wisdom
- **Red Aura Alert**: Dedicated header button that pulses **red** when your Paladin Aura is missing (or owned by another Paladin, configurable). Left-click activates your aura; right-click or mouse wheel cycles your preferred aura.
- **Bilingual UI (English / Español)**: English by default, switchable anytime in Settings (`Esc -> Options -> AddOns -> Paladin Buffs Forever` or `/pbf config`) or via `/pbf lang en` / `/pbf lang es`.
- **WoW Forever Combat & Secret-Aura Safe**: Protected against `issecretvalue` restrictions in combat and instances, with cast memory tracking.

## Slash Commands

- `/pbf` — Show or hide the HUD panel
- `/pbf show` — Force-show the HUD panel
- `/pbf config` — Open the configuration window
- `/pbf test` — Toggle simulated raid test mode
- `/pbf lock` — Lock or unlock panel position
- `/pbf reset` — Center panel position
- `/pbf lang en` / `/pbf lang es` — Switch language between English and Spanish

---

## Español

Addon compacto estilo Decursive para gestionar bendiciones y auras de Paladín en **WoW Forever** (`Interface: 16001`), configurable desde **Esc → Opciones → AddOns → Paladin Buffs Forever** o `/pbf config`, con cambio de idioma instantáneo entre **English** y **Español** (`/pbf lang es`).
