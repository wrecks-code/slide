# Slide Replay on Windows

Records your arenas and battlegrounds by itself and shows what decided them. Free, and everything stays on your computer.

**You need** 64-bit Windows 11, or Windows 10 from version 2004 on, and World of Warcraft (Retail).

**This is an alpha.** Every version is installed and tried on Windows by a script, but nobody has used it on a real PC with a graphics card and WoW so far. Please [tell me](https://github.com/wrecks-code/slide/issues) what works and what doesn't.

## Install

1. **Download** [Slide-Replay-Setup.exe](https://github.com/wrecks-code/slide/releases/latest/download/Slide-Replay-Setup.exe).
2. **Windows warns you**, because it doesn't know the publisher. If you want to go on:
   - Edge: open the list of downloads, point at the file, click the three dots and **Keep**. Then click the small arrow beside Delete and **Keep anyway**.
   - Other browsers: open the file, click **More info**, then **Run anyway**.
3. **Click Install.** It takes a few seconds and needs no administrator. Then Slide Replay opens.
4. **Restart WoW once**, so it finds the addon that starts the recordings.
5. Start WoW, click the gear icon in Slide Replay and make a **test recording**. If you see your game, you are done.

Now queue. The match shows up by itself a moment after it is over.

## Good to know

- It starts with Windows. The icon is beside the clock, maybe behind the small arrow there.
- Only the game is recorded. Discord and your voice are off until you switch them on under the gear icon. Tell the others if you do.
- On Windows 11 only the WoW window is recorded, on Windows 10 the whole screen WoW is on, because Windows 10 draws a yellow border around every window that is recorded.
- NVIDIA, AMD and Intel cards make the video themselves. Without one that can, the processor does it and the picture gets a little coarser.
- The command for a terminal is `"%LOCALAPPDATA%\Programs\Slide Replay\slide-replay.cmd"`.
- Videos are never deleted by themselves. They are in `Videos\WoW Arena`, unless you chose another folder.

## Update and remove

- **Update:** a sign at the top says when there is a newer version. Download it and open it. Your matches stay.
- **Remove:** Windows settings, Apps, Installed apps, Slide Replay. The addon in WoW goes too. Your videos and matches stay. If you don't want them any more, delete `Videos\WoW Arena` and `%LOCALAPPDATA%\slide-replay`.

## If something is wrong

| What you see | What helps |
|---|---|
| "World of Warcraft not found" | Start WoW once, or type in its folder |
| "Turn on the WoW addon Slide Replay Helper" | Restart WoW and tick Slide Replay Helper in the list of addons |
| "Smart App Control blocked" the file | Slide Replay can't run on this computer. Windows lets only signed programs through there |
| "a part of Slide Replay is gone" | A virus scanner took it away. Open the installer again and allow it there |
| Something else | The end of `%LOCALAPPDATA%\slide-replay\log.txt` says more. There may be names of players in it, so look through it before you post it |
