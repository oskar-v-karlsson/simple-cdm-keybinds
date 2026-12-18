# Forever CDM Keybinds

A small WoW: Forever addon that shows your action bar keybinds on the Cooldown Manager's
**Essential** and **Utility** icons, including spells cast from **macros**. A **Keybinds** tab on the
Cooldown Manager settings window lets you choose which key is shown when a spell is bound more
than once.

## Install

1. Download `ForeverCDMKeybinds.zip` from the latest release (or copy the `ForeverCDMKeybinds` folder from this repo).
2. Extract it so you have `World of Warcraft/_forever_/Interface/AddOns/ForeverCDMKeybinds/ForeverCDMKeybinds.toc`.
3. Disable other Cooldown Manager keybind addons (e.g. Cooldown Keybinds Forever) so the text doesn't overlap.
4. Make sure the Cooldown Manager is enabled: **Options > Advanced Options > Cooldown Manager**.
5. `/reload`.

## Usage

- Keys appear in the top-right corner of each Cooldown Manager icon.
- Open the Cooldown Manager settings (`/cdm`) and click the **key icon tab** below the Spells/Auras tabs,
  or type `/kb`. Each tracked spell has a dropdown: **Automatic** or one of the keys it's bound to.
- **Automatic** prefers the main action bar, then keys without Shift/Ctrl/Alt, then the lowest button.
- Choices are saved per character by spell name, so they survive rank-ups.

| Command     | Effect                                                         |
| ----------- | -------------------------------------------------------------- |
| `/kb`       | Open the Keybinds tab                                          |
| `/kb debug` | Print, per icon, its spell IDs, every candidate key and the chosen one |
| `/kb reset` | Reset all choices to Automatic                                 |

## Scope

- Blizzard default action bars only (main bar and bars 2–8).
- Spells only; items/trinkets aren't shown.

## How macros are matched

On the modern client a macro that resolves to a spell reports `GetActionInfo(slot)` as
`"macro", spellID, "spell"`; the ID is the spell, not the macro index. Other macro addons pass that
ID to `GetMacroSpell` as if it were a macro index, which fails. This addon uses the spell ID directly,
falls back to `GetMacroSpell` by macro index/name, and then matches Cooldown Manager entries by spell ID,
base/override spell, and finally spell name (so different ranks still line up).

## Development

Offline test against a fake WoW API (requires Lua 5.4):

```sh
lua tests/core_test.lua
```
