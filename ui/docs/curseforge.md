# The page on CurseForge

What to paste there. The rules it follows: <https://support.curseforge.com/en/support/solutions/articles/9000197279> and Blizzard's <https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534>.

- **Name:** Slide UI
- **Picture:** `docs/curseforge.png` (400 x 400)
- **Category:** PvP > Arena, also Unit Frames and Action Bars
- **Licence:** GPL-3.0
- **Source:** <https://github.com/wrecks-code/slide/tree/main/ui>
- **Issues:** <https://github.com/wrecks-code/slide/issues>
- **File:** a tag such as `v0.7.0` packs it on GitHub, and gives it to CurseForge once the repository has the secret `CURSEFORGE_TOKEN` and the variable `CURSEFORGE_PROJECT`, the number of the project. By hand: `tools/pack.sh <folder>`, for 12.1.7 and 1.60.1. What changed comes from `CHANGELOG.md`.
- **Gallery:** an arena, nameplates close up, the setup window (`docs/setup.webp`), the settings, WoW Forever

## Summary

One clean interface in one addon, set up with one click: frames, nameplates, action bars, bags and map. Made for arenas, and works in the open world and WoW Forever too.

## Description

**One addon, one click, and you can play.** Slide UI replaces most of your interface, so there is no pile of addons to collect, set up and keep up to date. Everything has the same look and one settings window. You can change all of it, but you don't have to.

It is made for arenas first and brings what you need in the open world too. It works in Retail and in WoW Forever, where the arena parts simply stay away.

### In arenas

- **Frames** for you, your team and the enemies: trinkets, crowd control, diminishing returns and big cooldowns.
- **Nameplates** in the same look, with your debuffs, the cast to kick and the number your macros use. Totems to kill at once are big icons.
- **Ability alerts:** one icon for what to press now, never two at once. The setup asks whether you want none, the important ones or all.
- **Procs, defensives, class resource, health and cast bar** around your character.
- **Rounds, dampening, Shadow Sight,** who is ready before the gates open, and the numbers of each round once it is over.

### Everywhere else

- Player, target, focus, party and raid frames
- Action bars with your own layout, and a macro generator: a spell, who it is for, done
- Bags and bank, minimap, world map, chat, tooltip, damage meter, auction house
- Battlegrounds: score, bases, flag carriers, both teams
- WoW Forever: threat, missing buffs, ammunition, food and water, what the trainer teaches next

### Readable without colours

Nothing is told by colour alone. What matters also has a shape or a sign: a white line around your target, a broken heart on an enemy who is almost dead, stripes over a cast that can't be kicked.

### Start

Log in, and one window asks how you like your bars and how many alerts you want. Something is always chosen already, so one click is enough: it sets up bars, frames and settings and switches off the addons that would show things twice. You can keep the ones you like. `/slide` opens the settings.

### Try it without losing anything

The addons it replaces are only switched off, their settings stay as they are. `/slide test off` brings them back, with the layout, the action bars and the game settings you had. Type it before you remove Slide UI.

### Good to know

- It is a beta for Retail, played in many arenas, and an alpha for WoW Forever, where it has hardly been played yet. Please report mistakes, with the text from `/slide errors`.
- Ideas and wishes are welcome too, on GitHub.
- It uses only what the game allows addons to read in arenas.
- The names of players in the pictures are made up.

---

[Website](https://wrecks-code.github.io/slide/) · [Source](https://github.com/wrecks-code/slide/tree/main/ui) · [Mistakes and wishes](https://github.com/wrecks-code/slide/issues)
