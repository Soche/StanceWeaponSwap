<img src="media/logo.png" width="128" align="right" alt="">

# Stance Weapon Swap

A World of Warcraft addon for warriors that equips the right weapons when you change stance, including in combat, without writing macros.

Built for **WoW Forever** (interface `16001`), on the modern game client.

## How it works

The game only allows weapon swaps in combat from a key press, the same way a macro's `/equip` works. So for each stance the addon creates a hidden secure button that does `/cast <stance>` and `/equipslot` for the weapons you saved. It then points the keys you already use for your stances at those buttons.

It finds stance keys bound to:

- the stance bar
- the extra action bars
- the main action bar, but only where every stance page has a stance in that position, so a key that's an attack on another page is never taken
- bars from UI addons that use `CLICK` bindings

If it can't find your key, open `/sws`, click **Set key** next to the stance and press a key. Right-click removes it.

Changing stance by clicking the stance bar also swaps weapons, but only out of combat.

## Installation

Copy this folder into your game's `Interface/AddOns/` folder as `StanceWeaponSwap`. For WoW Forever that's `World of Warcraft/_forever_/Interface/AddOns/StanceWeaponSwap`. Then `/reload` or restart the game.

## Usage

Open the settings window from the minimap button, from the addon compartment, or with `/sws`. Each stance has a row where you can:

- drag a weapon onto the main hand or off hand slot
- right-click a slot to clear it
- click **Use equipped** to save the weapons you're holding now
- click **Clear** to forget that stance's weapons

Right-click the minimap button to turn swapping on or off. Settings are locked in combat because the game doesn't let addons change secure buttons mid-fight.

### Slash commands

| Command | What it does |
| --- | --- |
| `/sws` | Open the settings window |
| `/sws save` | Save the weapons you're holding for your current stance |
| `/sws clear` | Forget the weapons for your current stance |
| `/sws list` | Show saved weapons |
| `/sws keys` | Show which keys swap stance and weapons |
| `/sws on`, `/sws off`, `/sws toggle` | Turn swapping on or off |
| `/sws minimap` | Show or hide the minimap button |

## Known limits

- When dual wielding two copies of the same weapon, `/equipslot` may grab the wrong copy.
- Two copies of a random-suffix weapon with different suffixes ("of the Bear", "of the Monkey") count as the same item, so the swap may pick either one.

## License

MIT

## Publishing

Releases are built by [BigWigs Packager](https://github.com/BigWigsMods/packager). Push a version tag to publish:

```bash
git tag v1.2.0
git push origin v1.2.0
```

The zip always goes to GitHub Releases. To also upload to CurseForge and Wago:

1. Create the project on [CurseForge](https://authors.curseforge.com/) and on [Wago Addons](https://addons.wago.io/developers).
2. Add their IDs to `StanceWeaponSwap.toc`:
   ```
   ## X-Curse-Project-ID: 123456
   ## X-Wago-ID: abcd1234
   ```
3. Add the API tokens as repository secrets named `CF_API_KEY` and `WAGO_API_TOKEN` (Settings → Secrets and variables → Actions).
