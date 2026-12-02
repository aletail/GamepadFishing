# Gamepad Fishing

Controller fishing for **WoW Forever**. Two buttons, nothing else.

> **Disclaimer:** Gamepad Fishing was coded by Claude, an AI that has never held a fishing pole, a controller, or a grudge against a bobber that landed behind a rock. All bugs are lovingly AI-generated; all fixes were earned at the water's edge.

- **Pole button:** equips your fishing pole. Press it again to put your weapons back.
- **Fishing button:** press to cast, press again to reel in.

Gamepad Fishing has no frames and no settings panel. It doesn't touch your action bars.

## How it stays out of the way

- The **fishing button only belongs to Gamepad Fishing while your pole is equipped and you're out of combat.** The rest of the time that button does whatever it normally does on your gamepad bar. If something attacks you while you're fishing, the button goes back to its usual action right away.
- **Reeling in** uses the game's own *Interact with Target* with soft targeting, which picks up your bobber without the mouse.
- While your pole is equipped, Gamepad Fishing turns on **auto loot** and **soft-target interact**. When the pole comes off, it puts both settings back the way you had them.

## Setup

1. Unzip into `World of Warcraft\_forever_\Interface\AddOns\` so the folder is `GamepadFishing` and contains `GamepadFishing.toc`.
2. Type `/gfish pole`, then press the controller button you want for the pole.
3. Type `/gfish cast`, then press the button you want for fishing. A button you also use for combat is fine: Gamepad Fishing only uses it while you're holding the pole.

## Commands

| Command | What it does |
| --- | --- |
| `/gfish` | Show your buttons and the commands |
| `/gfish pole` | Set the pole button |
| `/gfish cast` | Set the fishing button |
| `/gfish autoloot` | Turn auto loot while fishing on or off |
| `/gfish clear` | Remove both buttons |
| `/gfish debug` | Show diagnostic info (selectable text, handy for bug reports) |

## Good to know

- If you're using an off hand, you need **one free bag slot** to equip the pole. Gamepad Fishing tells you if you don't have one.
- Your weapons are remembered per character, including across a `/reload`.
- If you have more than one pole, Gamepad Fishing uses the one you used last.
- The pole button works in combat, so you can grab your weapons back fast.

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
