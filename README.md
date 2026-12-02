# Gamepad Fishing

Controller fishing for **WoW Forever**. A few buttons, nothing else.

> **Disclaimer:** Gamepad Fishing was coded by Claude, an AI that has never held a fishing pole, a controller, or a grudge against a bobber that landed behind a rock. All bugs are lovingly AI-generated; all fixes were earned at the water's edge.

- **Pole button:** equips your fishing pole. Press it again to put your weapons back.
- **Fishing button:** press to cast, press again to reel in.
- **Lure button:** puts the best lure in your bags on your pole.

It doesn't change your action bars. It just shows its icons on your gamepad bar while its buttons are doing something. Its few settings live in the game's own Options window.

## How it stays out of the way

- The **fishing and lure buttons only belong to Gamepad Fishing while your pole is equipped and you're out of combat.** The rest of the time that button does whatever it normally does on your gamepad bar. If something attacks you while you're fishing, the button goes back to its usual action right away.
- **Reeling in** uses the game's own *Interact with Target* with soft targeting, which picks up your bobber without the mouse.
- While your pole is equipped, Gamepad Fishing turns on **soft-target interact** (and, if you leave them on, **auto loot** and the **louder splash**). When the pole comes off, every setting goes back the way you had it.

## Setup

1. Unzip into `World of Warcraft\_forever_\Interface\AddOns\` so the folder is `GamepadFishing` and contains `GamepadFishing.toc`.
2. Type `/gfish` (or go to **Options → AddOns → Gamepad Fishing**).
3. Click **Pole button**, then press the controller button you want for the pole.
4. Click **Fishing button**, then press the button you want for fishing. A button you also use for combat is fine: Gamepad Fishing only uses it while you're holding the pole.
5. Optionally, click **Lure button** and press a button for applying lures.

**Trigger combos:** hold a trigger while you press the button (for example LT + A). If your triggers act as modifiers in the gamepad settings, the combo is saved and shown as "LT + A".

## Settings

- **Pole button**, **Fishing button** and **Lure button**: click, then press a key, controller button or trigger combo. **Clear** removes it.
- **Auto loot while fishing** (on by default): catches go straight to your bags while your pole is equipped.
- **Louder bobber splash** (on by default): sound effects go to full and music and ambience go off while your pole is equipped, so you hear the bite. Your volumes come back when the pole comes off.
- **Put my weapons back when combat starts** (on by default): if something attacks you while you're fishing, your weapons go back on automatically.
- **Show icons on the gamepad bar** (on by default): each button's icon appears on its d-pad or face button while it does something. The pole button shows your pole, or your weapon while fishing. The fishing button shows a fishing icon, or a fish while your line is out. The lure button shows the lure it will use. Icons for trigger combos appear while you hold the trigger. Bumpers, stick clicks and other buttons that aren't on the gamepad bar don't get an icon.

## Commands

| Command | What it does |
| --- | --- |
| `/gfish` | Open settings |
| `/gfish pole` | Set the pole button |
| `/gfish cast` | Set the fishing button |
| `/gfish lure` | Set the lure button |
| `/gfish debug` | Show diagnostic info (selectable text, handy for bug reports) |

## Good to know

- If you're using an off hand, you need **one free bag slot** to equip the pole. Gamepad Fishing tells you if you don't have one.
- Your weapons are remembered per character, including across a `/reload`.
- If you have more than one pole, Gamepad Fishing uses the one you used last.
- The lure button uses the strongest lure in your bags: Aquadynamic Fish Attractor, then Bright Baubles or Flesh Eating Worm, then Nightcrawlers or Aquadynamic Fish Lens, then Shiny Bauble.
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
