1.1.0

- Added role detection (Tank, Healer, DPS) on top of class detection for buff priorities (e.g. Druid Healer: Wisdom > Kings > Might; Druid Tank: Kings > Might > Wisdom; Druid DPS: Kings > Might > Wisdom).
- Added role-based priority configuration with a scrollable Priorities tab and role display in unit tooltips.
- Restricted available blessings and priority choices to Kings, Wisdom, and Might only.
- Restricted available Paladin Auras to the 5 WoW Forever auras (Devotion, Retribution, Shadow Resistance, Frost Resistance, Fire Resistance).
- Added SavedVariables migration (`v6Migrated`) and updated `/pbf test` roster with role examples.

1.0.1

Fixed blessings cast by other paladins being shown as cast by you, preventing the addon from suggesting your next priority blessing correctly.

1.0.0

Initial release.
