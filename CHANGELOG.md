PALADIN BUFFS FOREVER - CHANGELOG
==================================

Version 1.0.1 (2026-11-30)
---------------------------

Fixed: Other paladins' blessings were always shown as "By you" due to incorrect
       use of the isFromPlayerOrPlayerPet API field, which returns true for any
       player-cast buff, not just your own. The addon now correctly identifies the
       actual caster via the sourceUnit field and properly rotates to your next
       priority blessing when another paladin has already applied your 1st priority.

Fixed: Auras and Righteous Fury remained shown as active after the player died.
       Cached state is now cleared immediately on death, resurrection, and unghost.

Fixed: Manually removing a blessing or toggling off an aura still showed it as
       active. The addon now detects removal immediately without relying on
       C_Secrets.ShouldAurasBeSecret, which returned incorrect results on this realm.

Added: Concentration Aura now appears in the Aura & Casting priority list as
       slot 6 by default. Existing saved settings are auto-migrated on first login.

Added: Custom in-game icon (Paladin hammer) for the minimap button and addon list.

Improved: UI restyled to match native Blizzard/WoW interface aesthetics, using
          Blizzard tooltip borders, status bar textures, and standard button,
          checkbox, and slider templates.


Version 1.0.0 (2026-11-28)
---------------------------

Initial release.

- Tracks all paladin blessings (Kings, Might, Wisdom, Sanctuary, Light, Salvation)
  and auras (Devotion, Retribution, Concentration, Shadow, Frost, Fire, Crusader).
- Priority-based buff assignment: set your preferred order per blessing and aura slot.
- Buff grid UI showing which buffs are active, missing, or covered by another paladin.
- Minimap button to toggle the main window.
- Righteous Fury tracking with one-click cast button.
- Localization support for English and Spanish.
- Configuration panel with per-slot priority dropdowns, aura selector, and options.
