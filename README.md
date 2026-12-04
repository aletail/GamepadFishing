# Gamepad Fishing

Controller fishing for **WoW Forever**'s gamepad UI. One button swaps your fishing pole and your weapons, **X** casts and reels in, and a lure button puts a lure on your pole.

> **Disclaimer:** Gamepad Fishing was coded by Claude, an AI that has never held a fishing pole, a controller, or a grudge against a bobber that landed behind a rock. All bugs are lovingly AI-generated; all fixes were earned at the water's edge.

Gamepad Fishing adds to the game's own UI instead of replacing it. It has no frames of its own except a small lure list, and its settings live in the game's Options window.

## Features

- **Pole button:** equips your fishing pole. Press it again to put your weapons back (main hand, then off hand). It uses the pole you used last, and remembers your weapons per character, even across a `/reload`.
- **X casts and reels in:** while your pole is equipped and you're out of combat, press X to cast and press it again to reel in. If there's something to interact with (an NPC, a mailbox, a chest), X interacts with it instead, so you can still talk and loot while holding your pole. The rest of the time X works as usual. Reeling in uses the game's own *Interact with Target*, so there's no hunting for the bobber with a mouse.
- **Lure button:** opens a small list of the lures in your bags. The d-pad picks one, A puts it on your pole, B closes (mouse clicks work too). With only one kind of lure, it's applied right away.
- **Any button, any layer:** put the pole and lure buttons on the d-pad or face buttons, on any LT/RT layer (for example LT + RT + d-pad Left). Bumpers, stick clicks and keyboard keys work too.
- **Auto loot while fishing:** catches go straight to your bags while your pole is equipped.
- **Louder bobber splash:** while your pole is equipped, your sound effects, music and ambience go to the levels you set, so you hear the bite. Your own volumes come back when the pole comes off.
- **Weapons back in combat:** if something attacks you while you're fishing, your weapons go back on automatically.
- **Minimap addon menu entry** and a settings page under **Options → AddOns → Gamepad Fishing**.

## Important: what Gamepad Fishing changes

Gamepad Fishing makes a few changes. All of them can be undone in one step.

1. **The bar slots you pick** for the pole and lure buttons get a small macro (`GF Pole`, `GF Lure`). The lure slot still does what it did before whenever you aren't fishing. The pole slot replaces what was there until you clear it, so pick an empty one.
2. **X** gets a fishing binding, only while your pole is equipped and you're out of combat.
3. **Your volumes** change while your pole is equipped, if **Louder bobber splash** is on.

**To undo everything,** type `/gfish reset` or click **Reset Gamepad Fishing...** in the settings. Your bar slots go back to how they were, the macros are deleted, and X stops fishing. Your slots are also put back when you log out, so disabling the addon leaves your bars as they were.

## Install

1. Download the latest release and unzip it into:
   `World of Warcraft\_forever_\Interface\AddOns\`
2. Make sure the folder is called `GamepadFishing` and contains `GamepadFishing.toc`.
3. Turn on the gamepad UI and log in.
4. Type `/gfish`, click **Pole button**, and press the button you want (hold LT or RT to use that layer). The settings window closes while you press, then comes back. Do the same for **Lure button** if you like.

## Commands

| Command | What it does |
| --- | --- |
| `/gfish` | Open settings |
| `/gfish pole` | Set the pole button |
| `/gfish lure` | Set the lure button |
| `/gfish reset` | Undo all of Gamepad Fishing's changes |
| `/gfish debug` | Show diagnostic info (selectable text, handy for bug reports) |

## Settings

- **Pole button** and **Lure button:** click, then press a button (holding a trigger for its layer). **Clear** puts the slot back the way it was.
- **Choose the lure from a list** (on by default): turn it off to always use the strongest lure.
- **Cast and reel in with X** (on by default): turn it off and X never fishes.
- **Auto loot while fishing** (on by default).
- **Louder bobber splash** (on by default), with sliders for sound effects (100% by default), music and ambience (0% by default).
- **Put my weapons back when combat starts** (on by default).

## Known limitations

- Built for WoW Forever's **gamepad UI**. It reads the gamepad bar to find your slots.
- WoW Forever's gamepad bar doesn't put actions on the face buttons, so X fishes through a binding and has no icon on the bar.
- Changing volumes causes a short hitch in WoW Forever. If you notice it when swapping to your pole, set the music and ambience sliders to your normal levels (nothing to change means no hitch), or turn **Louder bobber splash** off.
- While picking a button, an ability already in that slot goes off once.
- Lures it knows, strongest first: Aquadynamic Fish Attractor, Bright Baubles, Flesh Eating Worm, Nightcrawlers, Aquadynamic Fish Lens and Shiny Bauble. Missing one? Open an issue with its name.
- If you're using an off hand, you need **one free bag slot** to equip the pole.
- Buttons can't be changed during combat.

## Reporting bugs

Please open an issue with:
- what you did and what happened instead,
- the output of `/gfish debug` (it opens already selected, so just press Ctrl+C),
- any Lua error text (`/console scriptErrors 1` shows errors in game).

## Updating for new patches

Each WoW Forever patch changes the interface number. If the game lists Gamepad Fishing as *out of date*, update the `## Interface:` line in `GamepadFishing.toc`. You can find the current number with:

```
/run print(select(4, GetBuildInfo()))
```

## License

MIT. See [LICENSE](LICENSE).
