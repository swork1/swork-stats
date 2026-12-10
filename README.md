# SworkStats

A small from-scratch tooltip addon for WoW Forever 1.60. It replaces both
RatingBuster and StatLogic.

RatingBuster is dead on Forever because its tooltip pre-call runs before the
item link and tooltip lines exist, so it bails out immediately. RatingBuster's
post-call patch proves the fix: work after the lines are set. SworkStats is
written fresh around that lesson, in one Lua file, with no libraries.

## Features

- Inline conversions appended to the item's own stat lines, using each
  displayed line's own amount. Strength shows attack power, Agility shows
  crit and dodge, Stamina shows health, Intellect shows mana and spell crit,
  Spirit shows MP5, and Defense shows dodge, parry, block, miss, and crit
  avoidance.
- An attributed summary block on the main tooltip (`Σ SworkStats`). Each row
  shows the candidate item's total and the delta against the equipped item in
  the same slot, for example `418 (+89)` or `0 (-4)`. Derived stats are nested
  under their source stat: `Attack Power (Strength)`, `Crit Chance (Agility)`,
  `Spell Crit (Intellect)`, `MP5 (Spirit)`, `Health (Stamina)`, and so on.
  Armor includes the armor gained from Agility, and a combined
  `Avoidance (Agility+Defense)` row sums dodge, parry, block, and miss.
- The whole summary is hidden when every delta is zero, which includes
  hovering the exact item you already have equipped.
- No settings menu and no options UI, by design. Everything is on by default.

## Install

1. Copy the `SworkStats` folder into
   `_forever_\Interface\AddOns`.
2. In the addon selection panel, disable **both** RatingBuster and StatLogic.
   SworkStats replaces both.
3. Keep Cashbringer and Polestar enabled if you use them. SworkStats only
   appends conversions and its own summary block; it does not rely on load
   order tricks beyond running as a tooltip post-call.

## Usage

Type `/ss toggle` to switch SworkStats off or back on. The setting is
runtime-only and is not saved: the addon starts on every login. Typing `/ss`
alone prints the current state.

## Limits

- No talent effects. Conversions use base class values only, so talents that
  improve a conversion (for example extra attack power per Strength) are not
  counted.
- Set bonus lines (`(3) Set: ...`) and `Use:` lines never count toward item
  stats. Only plain stat lines and `Equip:` lines are parsed.
- Finger and trinket comparisons use the first equipped slot only (ring 1,
  trinket 1). If your better ring is in the second slot, the delta is still
  computed against the first slot.
- Base regeneration is excluded. MP5 and HP5 rows only count regeneration
  derived from the item's Spirit (plus flat MP5 on the item), so an item with
  no Spirit contributes zero MP5/HP5 from Spirit.
- Two-hand weapons compare against the main hand only. The offhand that a
  two-hander would displace is not subtracted.
- Armor damage reduction uses the classic fallback constants
  (`armor / (armor + 85*level + 400)`). CamelotLogic has no armor-to-reduction
  formula, so this row is unverified on Forever.
- Localization: parsing works on English stat lines.

## Development

Edit the addon in this repo under `SworkStats\`. To test in game, either copy
the `SworkStats` folder over `_forever_\Interface\AddOns\SworkStats` after
each change, or replace that folder with a directory junction pointing back
to the repo folder so edits go live directly:

```powershell
mklink /J "C:\...\World of Warcraft\_forever_\Interface\AddOns\SworkStats" "C:\Users\swork\git\swork-stats\SworkStats"
```

Restart the game client (or reload the UI) after changing Lua files.

## License

MIT. See [LICENSE](LICENSE). Copyright (c) 2026 Swork.
