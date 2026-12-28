# The page on CurseForge

What to paste there. The rules it follows: <https://support.curseforge.com/en/support/solutions/articles/9000197279> and Blizzard's <https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534>.

- **Project:** 1907500, <https://www.curseforge.com/wow/addons/slide-ui>, there since 2026-12-27. Nobody sees it before a moderator has approved it, which needs a first file. To change it: <https://authors.curseforge.com/#/projects/1907500>
- **Name:** Slide UI
- **Picture:** `docs/curseforge.png` (400 x 400)
- **Category:** PvP > Arena, also Unit Frames and Action Bars
- **Licence:** GPL-3.0
- **Source:** <https://github.com/wrecks-code/slide/tree/main/ui>
- **Issues:** <https://github.com/wrecks-code/slide/issues>
- **File:** a tag such as `v0.7.1` packs it on GitHub, which makes the release. CurseForge gets it only by hand: on GitHub under Actions start "CurseForge" with the version, such as `0.8.0`. It takes the zip and what is new from that release, for the patches in `SlideUI.toc`.
- **Gallery:** `docs/gallery/`, in the order of the numbers, the first one featured. Made by `site/tools/gallery.py`, with made-up names over the real ones

## Summary

Your whole WoW interface in one addon: arena frames, nameplates, unit frames, action bars, bags, map and chat, all in one clean look. Made for arena, good everywhere. One click and you play.

## Description

Pictures stand in brackets: the file from `docs/gallery/` that belongs there.

**Your whole interface in one addon. Install it, click once, play.**

Slide UI replaces the standard World of Warcraft interface with one clean design. It is made for arena first, and you keep it on for everything else.

[1-arena.jpg]

### One addon instead of a whole list

You don't need a separate addon for each of these any more:

- **Arena frames** with trinkets, diminishing returns, casts and big cooldowns
- **Nameplates** that show your debuffs, their cooldowns and the cast to interrupt
- **Unit frames** for you, your target, your focus and your party
- **Action bars** in four layouts, one of them for a mouse with 12 buttons
- **Cooldowns, procs and crowd control** next to your character, where you are looking anyway
- **Bags and bank**, each in one window
- **Minimap, world map, chat, tooltips, auction house and damage meter**

They all share one look, one settings window and one update.

### Made for arena

[4-fight.jpg]

- **Know what to kick.** When your interrupt is ready and in range, it appears next to the cast. Stripes and a lock mean the cast can't be interrupted.
- **Always hit the right target.** The enemy healer has the same number in every arena: on the frame, on the nameplate and in your macros.
- **Land your CC.** One icon tells you when your crowd control is ready and the enemy healer is in range and not on diminishing returns.
- **Don't die with a defensive ready.** The same icon tells you when it is time to press one.
- **Less on your screen.** During a round the minimap, chat and your own buffs step back.

### Set up in one click

[2-setup.jpg]

At your first login one window asks how your action bars should look and when the interface may fade. Both are already answered, so you can just press the button. No profiles to import, no other addons to install.

### Easy to change, if you want to

[6-settings.jpg]

Want something bigger, somewhere else or gone? Type `/slide` and press **Preview**. Click what you want to change and you are at its settings. You never have to find out which addon it belongs to.

### Good out in the world too

[3-world.jpg]

While you quest, enemies you need are marked on their nameplates, queue times stay on your screen, and everything fades when nothing happens. Selling grey items, automatic repairs and faster looting are there as well: switch on **Quality of life** in the settings.

### Try it, your old setup is safe

Your other addons are only switched off, and their settings stay. If Slide UI isn't for you, press **Turn off Slide UI** in the settings, and your addons, layout and action bars are back. Do that before you delete it.

### Good to know

- Slide UI is a beta for Retail and has been played in many arenas, mostly on a hunter. Every class has its own spell lists, but the others have been tested far less.
- It also runs in WoW Forever, without the arena parts. That version is an early alpha.
- Boss mods stay on. Boss warnings and quest guides are not part of Slide UI, and in Retail dungeons and raids you keep the game's group frames.
- Everything can be read without telling colours apart, and there are colour sets for colour blindness.
- Something is broken, or you miss something? Tell me on [GitHub](https://github.com/wrecks-code/slide/issues).

[Website](https://wrecks-code.github.io/slide/) · [GitHub](https://github.com/wrecks-code/slide) · Free and open source, made by [wrecks-code](https://github.com/wrecks-code)
