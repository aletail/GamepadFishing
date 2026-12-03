# Gamepad Fishing

Controller fishing for **WoW Forever**. A few buttons, nothing else.

> **Disclaimer:** Gamepad Fishing was coded by Claude, an AI that has never held a fishing pole, a controller, or a grudge against a bobber that landed behind a rock. All bugs are lovingly AI-generated; all fixes were earned at the water's edge.

- **Pole button:** equips your fishing pole. Press it again to put your weapons back.
- **X:** while your pole is equipped, press to cast, press again to reel in. Otherwise X works as usual.
- **Lure button:** opens a small list of the lures in your bags; pick one and it goes on your pole. With only one kind of lure, it's applied right away.

Its few settings live in the game's own Options window.

## How it stays out of the way

- **D-pad and face buttons, on any layer:** Gamepad Fishing puts a small macro into that slot of WoW Forever's gamepad bar, the same way DpadHeal does. Forever keeps handling your controller, so LT/RT layers work as usual and the bar shows the icons.
- **X and the lure slot only fish while your pole is equipped and you're out of combat.** The rest of the time they do whatever they held before, and show that icon. While you fish, they show the Fishing icon and the lure.
- **The pole slot** shows your pole, or your weapon while you're fishing. It replaces what was in that slot until you clear it, so pick an empty one.
- **Reeling in** uses the game's own *Interact with Target* with soft targeting, which picks up your bobber without the mouse.
- **Other buttons** (bumpers, stick clicks, keyboard keys) get a plain binding instead.
- While your pole is equipped, Gamepad Fishing turns on **auto loot** and the **louder splash** (if you leave them on). When the pole comes off, those settings go back the way you had them. Soft targeting is left to WoW Forever's gamepad UI.
- Your slots are put back when you log out, so turning the addon off leaves your bars as they were.

## Setup

1. Unzip into `World of Warcraft\_forever_\Interface\AddOns\` so the folder is `GamepadFishing` and contains `GamepadFishing.toc`.
2. Type `/gfish` (or go to **Options → AddOns → Gamepad Fishing**).
3. Click **Pole button**. The settings window closes; press the controller button you want (hold LT or RT to use that layer). The settings window comes back.
4. If you like, do the same for **Lure button**. X fishes automatically; there's nothing to set up for it.

## Settings

- **Pole button** and **Lure button**: click, then press a button (holding a trigger for its layer). **Clear** puts the slot back the way it was.
- **Choose the lure from a list** (on by default): the lure button opens a small window. The d-pad picks a lure, A applies it and B closes (mouse clicks work too). Turn it off to always use the strongest lure.
- **Cast and reel in with X** (on by default): turn it off and X never fishes.
- **Auto loot while fishing** (on by default): catches go straight to your bags while your pole is equipped.
- **Louder bobber splash** (on by default): changes your volumes while your pole is equipped, so you hear the bite. Three sliders set the levels: sound effects (100% by default), music and ambience (0% by default). Your own volumes come back when the pole comes off.
- **Put my weapons back when combat starts** (on by default): if something attacks you while you're fishing, your weapons go back on automatically.

## Commands

| Command | What it does |
| --- | --- |
| `/gfish` | Open settings |
| `/gfish pole` | Set the pole button |
| `/gfish lure` | Set the lure button |
| `/gfish debug` | Show diagnostic info (selectable text, handy for bug reports) |

## Good to know

- If you're using an off hand, you need **one free bag slot** to equip the pole. Gamepad Fishing tells you if you don't have one.
- Your weapons are remembered per character, including across a `/reload`.
- If you have more than one pole, Gamepad Fishing uses the one you used last.
- Lures it knows, strongest first: Aquadynamic Fish Attractor, Bright Baubles, Flesh Eating Worm, Nightcrawlers, Aquadynamic Fish Lens and Shiny Bauble.
- The pole button works in combat too, if you'd rather swap back yourself.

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
