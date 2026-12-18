# Changelog

## 1.0.4 (2026-12-17)

- Changed: Gamepad Fishing no longer auto loots. Looting your catch follows the game's own auto loot setting, the same as everywhere else. The "Auto loot while fishing" option is gone.
- Fixed: right after logging in, the pole button could equip your pole but not put your weapon back (until you equipped the weapon by hand once). The same could happen after a reload, or to your off hand mid-swap. Weapons are now saved only once a swap has finished, and never replaced by an empty slot.

## 1.0.3 (2026-12-05)

- Changed: setting a button keeps the settings window open. Your press is read straight from the controller (the menu ignores it), and the bar slot is worked out the way WoW Forever's bar does it. B cancels.

## 1.0.2 (2026-12-05)

- Fixed: with your pole equipped, a trigger combo on X (for example LT + RT + X) cast Fishing instead of using the action in that bar slot. X now steps aside while LT or RT is held.

## 1.0.1 (2026-12-04)

- Fixed: with your pole equipped, X couldn't talk to NPCs or open things. X now interacts whenever there's something to interact with (an NPC, a mailbox, a chest, your bobber) and casts only when there isn't.

## 1.0.0 (2026-12-02)

First release.

- Pole button: equips your fishing pole and remembers your weapons; press again to put them back (main hand, then off hand).
- X casts and reels in while your pole is equipped and you're out of combat; otherwise X works as usual. Can be turned off.
- Lure button: opens a small list of your lures (d-pad to pick, A to apply, B to close), or applies the strongest one if you turn the list off.
- Pole and lure buttons go into the gamepad bar slot you press, on any LT/RT layer. Bumpers, stick clicks and keyboard keys get a plain binding.
- Auto loot while fishing, louder bobber splash (with volume sliders), and weapons back on when combat starts.
- Settings under Options → AddOns → Gamepad Fishing (or `/gfish`), plus a minimap addon menu entry.
- `/gfish reset` undoes every change; `/gfish debug` for bug reports.
