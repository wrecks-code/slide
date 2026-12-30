# The small addon on CurseForge

What to paste there. The rules are the same as for Slide UI, see `ui/docs/curseforge.md`. The app brings the same addon along, so nobody has to fetch it here. On CurseForge it gets new patches of WoW without a new version of the app. The app never replaces a newer one with its own.

- **Project:** not there yet. Afterwards its number goes into `SlideReplay.toc` (`X-Curse-Project-ID`) and into the variable `CURSEFORGE_HELPER_PROJECT` on GitHub.
- **Name:** Slide Replay Helper
- **Summary:** For the free app Slide Replay on your PC: combat log in arenas and battlegrounds, ratings and queue pops. Not needed with Slide UI.
- **Picture:** `docs/curseforge.png` (400 x 400)
- **Category:** PvP > Arena, also Battleground
- **Licence:** GPL-3.0
- **Source:** <https://github.com/wrecks-code/slide/tree/main/replay/addon>
- **Game:** Retail
- **File:** by hand, on GitHub under Actions "CurseForge" with the released version and "Slide Replay Helper". What is new comes from `docs/addon-changes.md`. Only when the number in `SlideReplay.toc` is a new one.

## The text

**Slide Replay Helper** is the small addon for Slide Replay, a free app for your PC that records your arenas and battlegrounds. It is only useful with the app: without it, it just writes files that nobody reads.

What it does for the app:

- **Combat log:** switched on when you enter an arena or battleground
- **Ratings and scoreboard:** written down when a match ends
- **Queue pops:** passed on with a screenshot, so your phone can ring

`/slidereplay` opens its two switches, Recording and Phone alert.

**Do you use Slide UI?** Then you don't need this addon, Slide UI does the same. If you have both, they share their settings, and you can delete either one at any time.

Slide Replay runs on Linux and records Retail. What it can do is shown on <https://wrecks-code.github.io/slide/replay/>.
