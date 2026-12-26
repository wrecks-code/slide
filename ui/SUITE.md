# Slide UI: rules for every module

Goal: one complete interface that looks like one piece, made for arenas first; bags, normal unit frames and the other windows follow in the same look, only what matters, at the right moment. Own design and own code: other addons show how the game's interface is used, nothing is copied from them (sArena, BetterBlizzFrames and BetterBlizzPlates are All Rights Reserved).

## Philosophy

What every change is measured against.

1. **It looks premium**, all of one piece.
2. **Clear at once**, without an explanation.
3. **Well set from the start.** Settings exist where taste or class really need them.
4. **Together what belongs together**, nothing twice. What shows somewhere is set on the page of that place.
5. **Shows only what helps right now**, and easy to read.

Before a change is done: looked at as a picture, readable without colours, a check in `tools/tests.lua`.

## Design

- Name, sign and colours come from `brand/README.md`, which lies beside this folder. In windows: `blue` for buttons and for what is on or chosen, with white words on it, `lightblue` for thin lines, ticks and blue words, `deepblue` for the quiet part behind. In fights your side keeps its own light blue (`us`): the blue of the sign lies too close to grey there with some colour blindness (`tools/colors.py`). Gold is never decoration, only what needs a hand.
- One thing is painted by hand, once in a window: the big name (`ns.brandName`) in the first window, else the stroke (`ns.stroke`), behind the page you are on in the settings, below the title of a question. Never on the screen in a fight. The pictures are drawn by `tools/brand.py` from there.
- Style Flat: dark back with a 2 px edge and small corners, flat fill in a calmed class colour, white text. Use `ns.bar`, `ns.flatIcon`, `ns.castBar`, `ns.auras`, `ns.outline` from `Blocks.lua`; extend them there instead of drawing something of your own.
- Who is enemy number 1, 2 and 3 comes from `ns.enemies()` and `ns.numberOf(unit)` in `Order.lua`, everywhere.
- Every piece of information once. Little text: icons and numbers, names only on frames. Nothing where nothing happens, a health number only below 100.
- Made to be readable for colour-blind players: a state is never told by colour alone, always also by shape, brightness, place or text. White line = target, four white corners = focus, gold line = low (own team: help), broken heart = an enemy almost dead (`ns.dyingSign`), skull = your DoTs are enough. Casts that can't be kicked: stripes over the whole bar, a line in their colour, a lock over the icon, and never faint. Your own cast is always plain.
- White text needs a contrast of 3 on every bar: colours of classes and units go through `ns.classShade`, `ns.classColor` or `ns.shade`, never straight from the game.
- Own team left, enemies right, mirrored. Nameplates are the small version of the same block. What is summoned stands behind the players: thin, faint, without a name (only the target and under the mouse). Known totems and the like (`ns.TOTEMS`, by creature) have an icon instead, those to kill at once a big one with a thick edge in front of everybody. Against players nothing else of it shows, unless it is your target or under the mouse.
- All texts in the addon are English and short.
- Pages carry words a WoW player knows. Edit mode works like the game's own: a click opens the panel beside the element (`QUICK` in `Settings.lua` says which settings of its page it borrows), Revert changes takes back that element, Revert all changes in the list everything since it was opened, a right click never changes anything.
- Settings window: only the icons are in colour (`ns.picture`, two colours each, set in `tools/icons.py`). Backs and headers stay dark, grey and white; what is on or chosen is blue (`blue`), and always also told by place or a tick. Modules are switched on and off in the list on the left; what is off has a grey icon there. Only a module that is a guest on the page of another (`GUESTS` in `Settings.lua`) has its switch there. The preview is never on by itself and is not remembered.
- Texts in the settings are whole, plain sentences that say what the switch does, for somebody who has never seen it. No hints, no riddles, none of our own words such as block, mate or plate. An icon instead of a word where it is understood, the word then comes with the mouse. What is hard to say gets a small picture (Action bar layout).
- Where a page is about places on the screen, they show on the screen while it is open (`ns.showZones`, every page with `PARTS`; not in a fight, an arena or a battleground): outlined, named, to be pulled. The settings go see-through meanwhile and can be pushed over the edge.
- Fading is one setting for all (`fadeWhen`, `fadeTo`, page Fading) with five tiles for what takes part (`fadeBars`, `fadeFrames`, `fadeMap`, `fadeBuffs`, `fadeMeter`): no amounts per module. Only what is always on the screen fades (`FADES` in `Reminders.lua`), never what comes up for a while. Settings must not grow too mighty: one choice for everything before a choice for each thing.
- What may be a setting: what depends on taste, screen or class (on/off, size, place, colours, sounds). What is right for nearly everyone is fixed. Never per place: one position everywhere, and what differs in arenas has one switch each under "Clean arenas" (`arena`, all on) and is said on the page of the part (`kit.inArenas`). What another part replaces is simply gone and gets no switch.
- Lines we add to item tooltips go through `ns.onItemTip(place, say)`: prices first (vendor and auction together, the game's own sell price is left out then), after a gap who has it. An icon in front of each (`ns.signText`).
- Font, surface of bars and four colours can be chosen: `ns.FONT`, `ns.surface(bar)`, and `ns.COLORS.target`, `low`, `cast`, `fixed` put on through `ns.paint(function)`, so they follow at once. Sets are in `COLOR_SETS` in `Theme.lua`; `tools/colors.py` measures how far apart they stay with colour blindness.
- Who is too far away is fainter (`drawView` in `Frames.lua`). Mates: `UnitInRange`, always secret, so only into an alpha. Enemies: the spell in `ns.reachSpells` (`ClassCalls.lua`).
- Every action answers where it was clicked: `ns.finish(button, seconds, word)` once it is really done (never on failure), `ns.answer` for hover and press, `ns.appear(window)` for a new window. `ns.endFinish(button)` if the button is needed again at once. Not where the result is already in plain sight, such as things dragged into an order: they just stay where you drop them. The one button a window is there for is `ns.shine`: it glows, grows under the mouse and answers a press with a flash and waves.
- A window that comes up by itself and wants one answer (queue ready, take apart) looks like the others of its kind: `ns.topLight` from above, a coloured icon in front of the title, `ns.timeRing` where time runs out, `ns.shine` on the one button, everything else to click in quiet words below it. Never a bare box with text and a rim around the button, and no box inside the box: what can be picked is a big icon with its name (`ns.pickIcon`), which answers under the mouse, and what is only told is a sign with words. The one for a ready queue stays after Enter, in the same place: instead of the button a field for each player, with a tick for who has accepted, and a small line at the top right to put it away. "Who heals?" is asked in the middle of the arena, so it has no box at all: the question and three round icons, written on the screen.

## Modules

- One file per module, listed in the `.toc` before `Settings.lua`, registered with `ns.module{...}` (see `Suite.lua`). Where it stands in the settings: `PAGES` in `Settings.lua`, groups by theme that only open and close in the list, what is most about you first in each (Quality of life, Macro generator, Profiles and About stand alone at the end; `SHORT` leaves out the word the group says already), one page per module, or as a guest on the page where people would look for it (`GUESTS`). Its movable things: `PARTS` there, which gives them size, opacity, text size, position (`<key>Scale`, `Alpha`, `Text`). `App.lua` holds the switches of the separate addon Slide Replay.
- Class data: `ClassCalls.lua` (what to press), `KINDS` in `Resource.lua` (what is built up), `hots` in `Spells.lua` (what healers see), `burst` there (own big cooldowns the game doesn't mark). Nothing else may depend on the class.
- Every class has the same places: hold their healer, crowd control on an attacker, own defensives, running burst, procs, resource. Few spells are fine, an empty place is not. Sources: the arena guides on skill-capped.com, what the best 3v3 players have learned on murlok.io (`/<class>/<spec>/3v3`), the game's own tables (`tools/spells.py`).
- Don't take without giving: what an arena hides needs its replacement switched on, and other addons are only switched off after a question (`ns.ask`).
- Events of units: `ns.unitEvents(names, units, handler)`, not for everybody around.
- Build everything in `start()`, so a module that is off costs nothing. Off means the old addon's part is untouched; on means the module hides that part itself. Don't change other addons' saved settings. Settings of the game are changed with `ns.setCVar(key, cvar, value)`, which puts the old value back once the module is off.
- Whatever a player notices goes into `CHANGELOG.md` under the coming version, in words for players: it is what GitHub and CurseForge show.
- Settings: defaults in `DEFAULTS` in `Reminders.lua`, page built with `ns.kit`. Good defaults first; every element gets the same basic dials, rare ones go on `ns.kit.advanced(on)`. The kit notes every setting for "Reset page" and for the limits of an import; one with its own get and set needs `ns.kit.owns(on, key)`.
- Profiles: `Profiles.lua`. `SlideUIProfiles.list[name]` holds them, `SlideUISettings` is the one in use. What belongs to the account and must not be handed on goes into `PRIVATE`.
- Spell lists live in `Spells.lua` only (`ns.spells(key)`), so a patch means changing one file. What the game marks itself (`CROWD_CONTROL`, `BIG_DEFENSIVE`, `EXTERNAL_DEFENSIVE`, `IMPORTANT`) needs no list. Each list is edited from the page that shows its spells (`kit.spells`), which stores only the differences.
- Windows and panels: `ns.box(frame)` without a colour, or `ns.glassBehind(owner)` behind a frame of the game. Then they follow the one setting for see-through backgrounds. Never an opaque panel. What opens on top of others, such as a tooltip or a menu, passes `top` and stays nearly solid, so no two texts lie over each other.
- No blocks with text in them on the screen, neither windows nor buttons: icons with a number, the words come with the mouse. Healers have one sign everywhere (`ns.healerSign`).
- Names in the settings are the words players know (Latency, Mouseover, Rotate minimap), never a description of our own. A heading stands out more than the settings below it. On or off is a switch, not two pictures.
- Settings show what they do: a choice between looks is `ns.kit.pictures` (one drawn example for each), a list of things to pick is `ns.kit.tiles`. Words alone only for what can't be drawn. Several things to switch on and off on one page are tiles, never a list of switches (the Fading page is the model). An order is `ns.kit.order`, rows dragged up and down. Pictures lie the way the thing does in the game: frames below each other.
- The space above your own character belongs to the nameplates: in a fight up close the target's stands right there. What is about you stands on the character or below it, everything in a place of its own (a check in `tools/tests.lua` measures both). What stands at the top edge lies above the nameplates. The line with the rounds is as plain as the FPS at the top left: no panel and no boxes, texts and signs in the same size with a dark outline. The waiting room is one arrangement: the rounds, with distance the one element for time, who is ready (a tick each) and the one thing missing, with distance the window "Who heals?" (`tools/waiting.lua` measures it with everything showing).
- Procs need an enemy as the target, except what healers heal with.
- Ability alerts are calm: one at a time in one place, always the spell to press with the same still gold edge and the number of whom it is for, the reason small in the corner. What an addon may know goes through `steady` in `Calls.lua` (nothing shorter than a moment, not again within 5 seconds, quiet after 8 seconds nobody pressed it). On from the start are only their healer and your own life; how much shows is one choice in the setup (`LEVELS` in `Suite.lua`).
- Diminishing returns are told by the icon itself, without a line or a coloured rim: cut across with one half dark means half as long, all dark means immune.
- Order: `ns.team()` and `ns.enemies()` in `Order.lua` follow the settings `teamOrder` and `enemyHealer`; frames, nameplates and macros all take it from there. Outside arenas numbered macros with a `[]` take the target.
- Before the gates of an arena open no frame is faint; after that only who can't be reached.
- Show, don't write: no words on the screen where a sign on the frame or nameplate does it (own kick: icon with seconds, or grey and crossed out for a miss; immune: your spell with a shield struck out, `ns.onImmune`).
- An element in a corner gets `anchor.home()` with a corner of the screen, never a place worked out from the width of the screen: that breaks with another resolution. Something of the game that has to stand elsewhere for a while goes through `ns.borrow`, which also puts it back.
- A new one-time change of settings (`if not saved.x`) also goes into `DONE` in `Profiles.lua`, else an imported profile gets it twice.
- What only appears in one kind of place belongs in `PLACE_OF` in `Reminders.lua`, so edit mode shows it there.
- `ns.isSample(key)` means preview, unlocked or the page of that module (or of the element) is open: show made-up players, so everything can be judged outside arenas.

## What the game allows (12.1)

- Health, casts, auras, DR and enemy identity are secret in arenas: into a bar, text, alpha or colour yes, into an `if`, a sum or a table key no. Check with `issecretvalue` / `ns.readable`.
- Enemy buffs can't be filtered by spell id, only by the game's filters (`BIG_DEFENSIVE`, `EXTERNAL_DEFENSIVE`, `IMPORTANT`). Spell lists work for debuffs on enemies and buffs on friends.
- Buttons inside an aura container can't be touched while auras are secret: finish them when they are built.
- Class resources: a power may be secret, so every field is a bar of its own over its step (`Resource.lua`). Buffs with stacks (Maelstrom Weapon, Icicles) can only be asked for where `C_Secrets.ShouldSpellAuraBeSecret` says no.
- The plates of the game never show where ours are on: `quiet` comes first and nothing that fails may keep it from the others. Only creatures nobody controls keep theirs. After an arena the game may keep plates whose unit is gone, all in one place and with an empty bar (seen in the frame stack), so what `quiet` hid only comes back once the plate has a unit that exists (`isUsed`).
- Before calling anything unknown, look it up: `SecretPredicatesDocumentation.lua` in Blizzard's generated API docs says when each function is secret, and Blizzard's own notes are on warcraft.wiki.gg (`Patch_12.0.1/API_changes/notes`, `12.0.5`, `12.1.0`; needs a real browser). Settled so far:
  - Who an enemy targets: `UnitIsUnit("arena1target", "party1")` is refused, against `player` it is allowed. `UnitName` is not secret in PvP since 12.1.0, so names tell it (`ns.showIfTargets`; sArena does the same).
  - Class, role and race of enemies may be secret (12.1.0).
  - Raid marks are always secret, the game draws them (`SetSpriteSheetCell`).
  - Whom your own spell was aimed at (`UNIT_SPELLCAST_SENT`) is secret in arenas, that somebody was immune (`UNIT_COMBAT`) is not. So `ns.onImmune` counts crowd control for any enemy and everything else for the target.
  - What your purge took off can't be known in arenas: the buffs of enemies are secret (`purgeSeen` notes it). Outside it shows.
  - Kinds of diminishing returns are secret in arenas, name and picture too. A secret number can go into bars: one bar for each possible number, stacked, and the uppermost full one shows the right icon (`newKinds` in `Frames.lua`).
  - `UnitCreatureID` of what an enemy summons: maybe secret, maybe nothing at all (`RequiresUnitIdentityAccess`), not yet seen in the game. A secret number picks its picture without being read (`newCards` in `Nameplates.lua`): a bar from one below to one above it is half full at exactly this number, and what hangs on the end of its fill stands in a window only then. Without a number there is the portrait.
  - Psyfiend and Observer count as guardians, so their plates only show with `nameplateShowEnemyGuardians` (`gameGuardiansArena`, on). That brings plates of all the others too, which stay empty but can be clicked.
  - Power: secret unless the type is flagged never secret. Our fields work either way.
  - Stacks that stay readable everywhere: Maelstrom Weapon 344179, Icicles 205473, Tip of the Spear 260286, Void Metamorphosis 1225789, Collapsing Star 1227702.
  - A healer's own buffs were readable until 12.1.0 took them back. Aura containers may still filter them by spell on friends, which is what the healer row does.
  - Cooldowns of mates: not to be known since 12.1.7. No casts of others, no messages between addons in a match, and a running buff no longer tells that it began (MiniAuras took its tracker out). What is left: what runs right now, and the trinket.
  - Battlegrounds: name, side and class on the scoreboard are never secret, health only goes into bars. Bases are signs by number (`textureIndex`) or, in the rated Eye of the Storm and Slayer's Rise, pictures by name (`atlasName`); both are in the tables AreaPOIState and UiTextureAtlasMember. In Blitz a base of Arathi Basin and Deepwind Gorge is open again after 50 seconds, so a pace says nothing there.
- Protected frames (clicks) can't be moved, shown or given another unit in combat.
- New files need a full restart of WoW, changes to old ones `/reload`.

## WoW Forever

- One addon for both games. `ns.forever` says which one it is, `Forever.lua` holds the spell lists and the settings that say nothing there (`ns.lacks`), `Suite.lua` the modules that aren't there (`absent`). Everything else is a branch where it matters.
- Every spell rank has its own id, so a list needs all of them. The game marks nearly none as crowd control, big defensive or important. Lists pick debuffs on enemies and buffs on friends, so crowd control on mates only shows if the game marks it.
- One spec per class, all counted as damage: healers are known by their role in the group only. Icons show the class.
- Nothing may be made for one class only. `tools/test.sh` runs all nine.
- Combo points lie on the target (`GetComboPoints`).
- Some Blizzard addons aren't there: `## ExcludeLoadGameType: camelot` in their toc (GroupFinder with `LFDRoleCheckPopup`, PVPUI, GarrisonUI, PerksProgram). A frame from there is nil, and a nil at login breaks off the whole module.
- The gryphons (system 26) and totems (25) are parts of their own in edit mode. The experience line is `Experience.lua`.
- `Raid.lua` is in both games, in Retail only for battlegrounds. `Others.lua` writes Zygor's and, only in WoW Forever, BigWigs' own settings once per profile and keeps what was there in `SlideUIProfiles.fitted`. `Talk.lua` is the keys for NPC windows.
- PvE is only there: `Threat.lua`, `Needs.lua`, `Learning.lua`, all with the load condition in the TOC. Threat may be secret in instances. What the trainers teach is `TrainerData.lua`, made by `tools/training.lua` from the addon What's Training?, which is MIT licensed: its licence text stays in the folder. `TrainerPages.lua` lays its own pages over the game's in the spellbook and changes nothing of it. `QuestSign.lua` reads the game's own tooltip of a creature.

## Test

`tools/test.sh` on any computer; `./install.sh` puts the working copy into the game where WoW is installed, then `/reload` (new files need a restart). Without the game its errors and pictures can't be read: ask for the text.

In WoW: `/slide test` switches every module on and the addons they replace off, `/slide test off` undoes it, the game settings the modules changed included. `/slide dummy` makes the open world follow arena rules with the target as the enemy and takes screenshots in fights, so a training dummy shows most mistakes (`/slide dummy off`, ends by itself after 30 minutes). Then a Skirmish. Lua errors are kept in `SlideUIProfiles.errors` in `WTF/Account/*/SavedVariables/SlideUI.lua` after `/reload`.

`tools/test.sh` runs the addon outside WoW, `tools/test.sh shots <folder>` draws the settings and previews. `tools/resource.lua` plays every class, `tools/healer.lua` a fresh install and an arena as healer. Add checks for every module to `tools/tests.lua`, and missing game functions to `sim.lua`. The stand-in accepts unknown functions silently, so look up every game function in an installed addon that uses it.
- Nothing ever runs into anything else, whatever stands in it. `tools/words.lua` looks at every window, element and nameplate in every run of the tests, with the real widths of the letters, and `test.sh` plays most of them once more with the longest names there are (`LONG=1`). Our own words are never cut off, names of others may end in three dots. A new window needs a moment in the tests in which it is open.
- Macros: whom it is for (`WHO` in `Sorting.lua`, one of them) and what else it does (`EXTRAS`, any of them) are two questions, the finished macro is the only thing to pull out. The page only offers what fits the spell. What holds you back and can be ended is in `ns.ENDS`. Whom a spell can hit is in `ns.AIMS` (`Spells.lua`, `Forever.lua`), written by `tools/aims.py`; run it after a patch. What it doesn't know is asked from the game.
