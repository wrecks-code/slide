# The page on CurseForge

What to paste there. The rules it follows: <https://support.curseforge.com/en/support/solutions/articles/9000197279> and Blizzard's <https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534>.

- **Project:** 1907500, <https://www.curseforge.com/wow/addons/slide-ui>, there since 2026-12-27. Nobody sees it before a moderator has approved it, which needs a first file. To change it: <https://authors.curseforge.com/#/projects/1907500>
- **Name:** Slide UI
- **Picture:** `docs/curseforge.png` (400 x 400)
- **Category:** PvP > Arena, also Unit Frames and Action Bars
- **Licence:** GPL-3.0
- **Source:** <https://github.com/wrecks-code/slide/tree/main/ui>
- **Issues:** <https://github.com/wrecks-code/slide/issues>
- **File:** a tag such as `v0.7.1` packs it on GitHub, and gives it to CurseForge once the repository has the secret `CURSEFORGE_TOKEN`. The variable `CURSEFORGE_PROJECT` is set. By hand: `tools/pack.sh <folder>`, for 12.1.7 and 1.60.1. What changed comes from `CHANGELOG.md`.
- **Gallery:** `docs/gallery/`, in the order of the numbers, the first one featured. Made by `site/tools/gallery.py`, with made-up names over the real ones

## Summary

A complete, clean interface from one addon. Click once and play: frames, nameplates, action bars, bags, map and chat, all in the same look. At its best in arenas, just as handy in the open world.

## Description

**A whole new interface, without spending the evening in addon settings.** Slide UI is one addon for nearly everything on your screen. Install it, log in, click once and play.

### What you get

One clean, flat look for:

- You, your target and your focus, and in arenas both teams
- Nameplates
- Action bars
- Bags, bank, minimap, world map, chat and tooltips
- Damage meter and auction house

Out of combat it fades, so you see more of the game. In a fight you get what you need right then and little else.

### One window, one click

At your first login Slide UI asks a few things, with pictures: how your action bars should stand and when the interface may fade. An answer is already picked for both. If you don't care, press the button and you're done.

The same click switches your other addons off, because you won't need most of them. Boss mods stay on, and the window has a list where you can keep others.

### Change what you like

Type `/slide` to move things, make them bigger or smaller, pick another font or other colours, or switch off whole parts. You can also leave everything as it is.

### If you play arenas

That's what Slide UI was made for first. Trinkets, crowd control and big cooldowns are right on the frames of both teams, your enemies have the same number on their frames, their nameplates and in your macros, and one icon can tell you what to press when it gets tight. Outside arenas all of this stays out of your way.

### The boring stuff

It sells your grey items, repairs your gear and shows how long your queues take, so you can close that window.

### Your old setup is safe

Your other addons are only switched off, with all their settings. If Slide UI isn't for you, press **Turn off Slide UI** in the settings under Profiles, and your addons, your layout and your action bars come back. Do that before you delete it.

### Good to know

- It works in Retail and in WoW Forever, which has no arenas, so those parts are gone there.
- Retail is a beta that has been played in many arenas. WoW Forever is an alpha that has hardly been played yet.
- Boss warnings and quest guides are not included, so keep the addon you use for them. In Retail dungeons and raids, the frames of your group are still the game's own.
- You can read everything without telling colours apart.
- Something is broken, or you miss something? Tell me on [GitHub](https://github.com/wrecks-code/slide/issues).

[Website](https://wrecks-code.github.io/slide/) · [GitHub](https://github.com/wrecks-code/slide) · Made by [wrecks-code](https://github.com/wrecks-code)
