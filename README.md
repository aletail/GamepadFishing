# Gamepad Fishing

Controller fishing for **WoW Forever**. Two buttons, nothing else.

> **Disclaimer:** Gamepad Fishing was coded by Claude, an AI that has never held a fishing pole, a controller, or a grudge against a bobber that landed behind a rock. All bugs are lovingly AI-generated; all fixes were earned at the water's edge.

- **Pole button:** equips your fishing pole. Press it again to put your weapons back.
- **Fishing button:** press to cast, press again to reel in.

It has no on-screen frames and doesn't touch your action bars. Its few settings live in the game's own Options window.

## How it stays out of the way

- The **fishing button only belongs to Gamepad Fishing while your pole is equipped and you're out of combat.** The rest of the time that button does whatever it normally does on your gamepad bar. If something attacks you while you're fishing, the button goes back to its usual action right away.
- **Reeling in** uses the game's own *Interact with Target* with soft targeting, which picks up your bobber without the mouse.
- While your pole is equipped, Gamepad Fishing turns on **soft-target interact** (and, if you leave them on, **auto loot** and the **louder splash**). When the pole comes off, every setting goes back the way you had it.

## Setup

1. Unzip into `World of Warcraft\_forever_\Interface\AddOns\` so the folder is `GamepadFishing` and contains `GamepadFishing.toc`.
2. Type `/gfish` (or go to **Options → AddOns → Gamepad Fishing**).
3. Click **Pole button**, then press the controller button you want for the pole.
4. Click **Fishing button**, then press the button you want for fishing. A button you also use for combat is fine: Gamepad Fishing only uses it while you're holding the pole.

## Settings

- **Pole button** and **Fishing button**: click, then press a key or controller button. **Clear** removes it.
- **Auto loot while fishing** (on by default): catches go straight to your bags while your pole is equipped.
- **Louder bobber splash** (on by default): sound effects go to full and music and ambience go off while your pole is equipped, so you hear the bite. Your volumes come back when the pole comes off.
- **Put my weapons back when combat starts** (on by default): if something attacks you while you're fishing, your weapons go back on automatically.

## Commands

| Command | What it does |
| --- | --- |
| `/gfish` | Open settings |
| `/gfish pole` | Set the pole button |
| `/gfish cast` | Set the fishing button |
| `/gfish debug` | Show diagnostic info (selectable text, handy for bug reports) |

## Good to know

- If you're using an off hand, you need **one free bag slot** to equip the pole. Gamepad Fishing tells you if you don't have one.
- Your weapons are remembered per character, including across a `/reload`.
- If you have more than one pole, Gamepad Fishing uses the one you used last.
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
