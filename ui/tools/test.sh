#!/bin/sh
# Runs the addon outside WoW. test.sh checks it, test.sh shots <folder> [name ...] draws the settings and previews as PNG.
{ # read whole before it starts, so it can be changed while it runs
here=$(dirname "$(readlink -f "$0")")
addon="$here/../SlideUI"
if [ "$1" = shots ]; then
    out=$2
    shift 2
    mkdir -p "$out"
    # Beside the pictures, from elsewhere rsvg takes nothing.
    for name in "$addon"/*.tga; do name=${name##*/}; magick "$addon/$name" "$out/${name%.tga}.png"; done
    SHOTS="$out/" luajit "$here/sim.lua" "$addon" "$here/shots.lua" &
    SHOTS="$out/" luajit "$here/sim.lua" "$addon" "$here/setup.lua" | grep '^FAIL' &
    SHOTS="$out/" luajit "$here/sim.lua" "$addon" "$here/waiting.lua" | grep '^FAIL' &
    SHOTS="$out/" luajit "$here/sim.lua" "$addon" "$here/parts.lua" | grep '^FAIL' &
    SHOTS="$out/" luajit "$here/sim.lua" "$addon" "$here/asks.lua" | grep '^FAIL' &
    SHOTS="$out/" luajit "$here/sim.lua" "$addon" "$here/clicks.lua" | grep '^FAIL' &
    SHOTS="$out/" luajit "$here/sim.lua" "$addon" "$here/found.lua" | grep '^FAIL' &
    SHOTS="$out/" luajit "$here/sim.lua" "$addon" "$here/showfight.lua" | grep '^FAIL' &
    SHOTS="$out/" FOREVER=1 CLASS=MAGE luajit "$here/sim.lua" "$addon" "$here/showfight.lua" | grep '^FAIL' &
    wait
    # Manrope from the addon, wherever this runs.
    printf '<fontconfig><include>/etc/fonts/fonts.conf</include><dir>%s</dir></fontconfig>' "$(readlink -f "$addon")" > "$out/fonts.conf"
    export FONTCONFIG_FILE="$out/fonts.conf"
    [ $# -gt 0 ] || set -- $(cd "$out" && ls *.svg | sed 's/\.svg$//')
    printf '%s\n' "$@" | xargs -P 16 -I{} rsvg-convert "$out/{}.svg" -o "$out/{}.png"
    exit
fi
# Everything at once, each part into a file of its own.
parts=$(mktemp -d)
drawn=$(mktemp -d)
trap 'rm -rf "$parts" "$drawn"' EXIT
luajit "$here/sim.lua" "$addon" "$here/tests.lua" > "$parts/tests" 2>&1 || echo "FAIL the tests broke off" >> "$parts/tests" &
{ luajit "$here/sim.lua" "$addon" "$here/pages.lua" 2>&1 || echo "FAIL the pages broke off"; } | grep -v '^stubbed' > "$parts/pages" &
{ luajit "$here/sim.lua" "$addon" "$here/fight.lua" 2>&1 || echo "FAIL the fights broke off"; } | sed -n '/^== fights/,$p' | grep '^FAIL\|^luajit' > "$parts/fights" &
for class in DEATHKNIGHT DEMONHUNTER DRUID EVOKER MAGE MONK PALADIN PRIEST ROGUE SHAMAN WARLOCK WARRIOR; do
    { CLASS=$class luajit "$here/sim.lua" "$addon" "$here/classes.lua" 2>&1 || echo "FAIL $class broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/$class" &
done
for class in ROGUE DRUID PALADIN WARLOCK EVOKER DEATHKNIGHT MONK MAGE SHAMAN HUNTER DEMONHUNTER; do
    { CLASS=$class luajit "$here/sim.lua" "$addon" "$here/resource.lua" 2>&1 || echo "FAIL $class resource broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/resource_$class" &
done
{ CLASS=PRIEST FRESH=1 luajit "$here/sim.lua" "$addon" "$here/healer.lua" 2>&1 || echo "FAIL healer broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/healer" &
{ luajit "$here/sim.lua" "$addon" "$here/group.lua" 2>&1 || echo "FAIL group broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/group" &
{ luajit "$here/sim.lua" "$addon" "$here/look.lua" 2>&1 || echo "FAIL look broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/look" &
{ luajit "$here/sim.lua" "$addon" "$here/setup.lua" 2>&1 || echo "FAIL setup broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/setup" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/setup.lua" 2>&1 || echo "FAIL Forever setup broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/setup-forever" &
{ luajit "$here/sim.lua" "$addon" "$here/parts.lua" 2>&1 || echo "FAIL parts broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/parts" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/parts.lua" 2>&1 || echo "FAIL Forever parts broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/parts-forever" &
{ luajit "$here/sim.lua" "$addon" "$here/found.lua" 2>&1 || echo "FAIL found broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/found" &
{ FOREVER=1 CLASS=MAGE luajit "$here/sim.lua" "$addon" "$here/found.lua" 2>&1 || echo "FAIL Forever found broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/found-forever" &
{ luajit "$here/sim.lua" "$addon" "$here/showfight.lua" 2>&1 || echo "FAIL the made-up fight broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/showfight" &
{ FOREVER=1 CLASS=MAGE luajit "$here/sim.lua" "$addon" "$here/showfight.lua" 2>&1 || echo "FAIL Forever the made-up fight broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/showfight-forever" &
{ luajit "$here/sim.lua" "$addon" "$here/browse.lua" 2>&1 || echo "FAIL browsing broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/browse" &
{ FOREVER=1 CLASS=MAGE luajit "$here/sim.lua" "$addon" "$here/browse.lua" 2>&1 || echo "FAIL Forever browsing broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/browse-forever" &
{ SHOTS="$drawn/" luajit "$here/sim.lua" "$addon" "$here/waiting.lua" 2>&1 || echo "FAIL the waiting room broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/waiting" &
{ luajit "$here/sim.lua" "$addon" "$here/lines.lua" 2>&1 || echo "FAIL the lines broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/lines" &
{ luajit "$here/sim.lua" "$addon" "$here/asks.lua" 2>&1 || echo "FAIL the questions broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/asks" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/asks.lua" 2>&1 || echo "FAIL Forever the questions broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/asks-forever" &
{ luajit "$here/sim.lua" "$addon" "$here/builds.lua" 2>&1 || echo "FAIL builds broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/builds" &
{ SHOTS="$drawn/" luajit "$here/sim.lua" "$addon" "$here/shots.lua" 2>&1 || echo "FAIL the previews broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/shots" &
# Turned off, everything has to be as it was before the addon came.
{ sh "$here/turnoff.sh" || echo "FAIL turning off broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/turnoff" &
{ PARTS=1 sh "$here/turnoff.sh" || echo "FAIL turning off with parts given away broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/turnoff_parts" &
{ FOREVER=1 CLASS=MAGE sh "$here/turnoff.sh" || echo "FAIL Forever turning off broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/turnoff_forever" &
# WoW Forever: every class in the open world and in a group, and every page of the settings.
for class in WARRIOR PALADIN HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID; do
    { FOREVER=1 CLASS=$class luajit "$here/sim.lua" "$addon" "$here/forever.lua" 2>&1 || echo "FAIL Forever $class broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/forever_$class" &
done
for class in MAGE HUNTER WARRIOR; do
    { FOREVER=1 CLASS=$class luajit "$here/sim.lua" "$addon" "$here/pages.lua" 2>&1 || echo "FAIL the Forever pages broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/forever_pages_$class" &
done
for count in 10 15 40; do
    { COUNT=$count CLASS=WARLOCK luajit "$here/sim.lua" "$addon" "$here/battle.lua" 2>&1 || echo "FAIL battle $count broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/battle_$count" &
    { FOREVER=1 COUNT=$count CLASS=WARLOCK luajit "$here/sim.lua" "$addon" "$here/battle.lua" 2>&1 || echo "FAIL Forever battle $count broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/battle_forever_$count" &
done
{ luajit "$here/sim.lua" "$addon" "$here/world.lua" 2>&1 || echo "FAIL world broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/world" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/world.lua" 2>&1 || echo "FAIL Forever world broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/world_forever" &
{ FOREVER=1 CLASS=ROGUE luajit "$here/sim.lua" "$addon" "$here/professions.lua" 2>&1 || echo "FAIL professions broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/professions" &
{ luajit "$here/sim.lua" "$addon" "$here/dungeon.lua" 2>&1 || echo "FAIL dungeon broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/dungeon" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/dungeon.lua" 2>&1 || echo "FAIL dungeon broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/dungeon2" &
{ luajit "$here/sim.lua" "$addon" "$here/barpage.lua" 2>&1 || echo "FAIL the page of the first bar broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/barpage" &
{ FOREVER=1 CLASS=WARLOCK luajit "$here/sim.lua" "$addon" "$here/barpage.lua" 2>&1 || echo "FAIL Forever the page of the first bar broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/barpage_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/news.lua" 2>&1 || echo "FAIL news broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/news" &
{ FOREVER=1 CLASS=MAGE luajit "$here/sim.lua" "$addon" "$here/news.lua" 2>&1 || echo "FAIL Forever news broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/news_forever" &
for look in NONE=1 BAGS=1 FOREVER=1; do
    { env "$look" luajit "$here/sim.lua" "$addon" "$here/dressed.lua" 2>&1 || echo "FAIL dressed $look broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/dressed_$look" &
done
{ FOREVER=1 BAGS=1 luajit "$here/sim.lua" "$addon" "$here/dressed.lua" 2>&1 || echo "FAIL dressed Forever with bags broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/dressed_forever_bags" &
for game in CLASS=HUNTER FOREVER=1; do
    { env "$game" luajit "$here/sim.lua" "$addon" "$here/flights.lua" 2>&1 || echo "FAIL flights $game broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/flights_$game" &
done
for game in CLASS=HUNTER FOREVER=1; do
    { env "$game" luajit "$here/sim.lua" "$addon" "$here/queues.lua" 2>&1 || echo "FAIL queues $game broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/queues_$game" &
done
{ CLASS=HUNTER luajit "$here/sim.lua" "$addon" "$here/stuck.lua" 2>&1 || echo "FAIL stuck broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/stuck" &
{ FOREVER=1 CLASS=WARLOCK luajit "$here/sim.lua" "$addon" "$here/stuck.lua" 2>&1 || echo "FAIL stuck broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/stuck_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/drawer.lua" 2>&1 || echo "FAIL drawer broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/drawer" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/drawer.lua" 2>&1 || echo "FAIL drawer broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/drawer_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/measure.lua" 2>&1 || echo "FAIL measure broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/measure" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/measure.lua" 2>&1 || echo "FAIL measure broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/measure_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/plates.lua" 2>&1 || echo "FAIL plates broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/plates" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/plates.lua" 2>&1 || echo "FAIL plates broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/plates_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/returns.lua" 2>&1 || echo "FAIL returns broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/returns" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/returns.lua" 2>&1 || echo "FAIL returns broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/returns_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/healthtext.lua" 2>&1 || echo "FAIL health text broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/healthtext" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/healthtext.lua" 2>&1 || echo "FAIL health text broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/healthtext_forever" &
{ MOTION=1 luajit "$here/sim.lua" "$addon" "$here/motion.lua" 2>&1 || echo "FAIL motion broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/motion" &
{ MOTION=1 FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/motion.lua" 2>&1 || echo "FAIL motion broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/motion_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/tooltip.lua" 2>&1 || echo "FAIL tooltip broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/tooltip" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/tooltip.lua" 2>&1 || echo "FAIL tooltip broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/tooltip_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/tracker.lua" 2>&1 || echo "FAIL tracker broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/tracker" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/tracker.lua" 2>&1 || echo "FAIL tracker broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/tracker_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/overview.lua" 2>&1 || echo "FAIL overview broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/overview" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/overview.lua" 2>&1 || echo "FAIL overview broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/overview_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/search.lua" 2>&1 || echo "FAIL search broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/search" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/search.lua" 2>&1 || echo "FAIL search broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/search_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/order.lua" 2>&1 || echo "FAIL order broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/order" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/order.lua" 2>&1 || echo "FAIL order broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/order_forever" &
{ luajit "$here/sim.lua" "$addon" "$here/meter.lua" 2>&1 || echo "FAIL the damage meter broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/meter" &
{ CLASS=PRIEST luajit "$here/sim.lua" "$addon" "$here/raid.lua" 2>&1 || echo "FAIL raid broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/raid" &
{ FOREVER=1 CLASS=PRIEST luajit "$here/sim.lua" "$addon" "$here/raid.lua" 2>&1 || echo "FAIL Forever raid broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/raid_forever" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/nearby.lua" 2>&1 || echo "FAIL nearby broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/nearby" &
{ FOREVER=1 luajit "$here/sim.lua" "$addon" "$here/way.lua" 2>&1 || echo "FAIL way broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/way" &
for game in CLASS=HUNTER FOREVER=1 CLIQUE=1; do
    { env "$game" luajit "$here/sim.lua" "$addon" "$here/clicks.lua" 2>&1 || echo "FAIL click casting $game broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/clicks_$game" &
done
{ luajit "$here/sim.lua" "$addon" "$here/tabs.lua" 2>&1 || echo "FAIL tabs broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/tabs" &
{ luajit "$here/sim.lua" "$addon" "$here/said.lua" 2>&1 || echo "FAIL said broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/said" &
{ FOREVER=1 CLASS=WARLOCK luajit "$here/sim.lua" "$addon" "$here/said.lua" 2>&1 || echo "FAIL Forever said broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/said-forever" &
{ luajit "$here/sim.lua" "$addon" "$here/channels.lua" 2>&1 || echo "FAIL channels broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/channels" &
{ luajit "$here/sim.lua" "$addon" "$here/recipes.lua" 2>&1 || echo "FAIL recipes broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/recipes" &
{ FOREVER=1 CLASS=MAGE luajit "$here/sim.lua" "$addon" "$here/recipes.lua" 2>&1 || echo "FAIL Forever recipes broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/recipes-forever" &
{ luajit "$here/sim.lua" "$addon" "$here/touch.lua" 2>&1 || echo "FAIL the mouse over everything broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/touch" &
{ FOREVER=1 CLASS=HUNTER luajit "$here/sim.lua" "$addon" "$here/touch.lua" 2>&1 || echo "FAIL Forever the mouse over everything broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/touch-forever" &
{ luajit "$here/sim.lua" "$addon" "$here/language.lua" 2>&1 || echo "FAIL language broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/language" &
for place in arena pvp party none; do
    for forever in "" 1; do
        { FOREVER=$forever PLACE=$place luajit "$here/sim.lua" "$addon" "$here/late.lua" 2>&1 || echo "FAIL reload in $place broke off"; } | sed 's/^ERR/FAIL reload in a fight:/' | grep -A3 '^FAIL\|^luajit' > "$parts/late_$place$forever" &
    done
done
{ python3 "$here/targets.py" --test 2>&1 || echo "FAIL the target table broke off"; } | grep "^FAIL" > "$parts/targets" &
# Other screens and interface sizes: what lies where, and once drawn, because only that finds words that run into each other.
for part in 1 2 3 4 5 6; do
    { PART=$part CLASS=WARLOCK luajit "$here/sim.lua" "$addon" "$here/screens.lua" 2>&1 || echo "FAIL screens $part broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/screens_part$part" &
    { PART=$part FOREVER=1 CLASS=WARLOCK luajit "$here/sim.lua" "$addon" "$here/screens.lua" 2>&1 || echo "FAIL Forever screens $part broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/screens_forever$part" &
done
for screen in 1366x768@0.8 2560x1600@0.8 5120x1440@0.8 2560x1440@1 1920x1080@0.64; do
    { SHOTS="$drawn/" SCREEN=$screen luajit "$here/sim.lua" "$addon" "$here/screens.lua" 2>&1 || echo "FAIL $screen broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/screens_$screen" &
done
for screen in 1366x768@0.8 5120x1440@0.8 2560x1440@1; do
    { SCREEN=$screen COUNT=15 CLASS=WARLOCK luajit "$here/sim.lua" "$addon" "$here/battle.lua" 2>&1 || echo "FAIL battle on $screen broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/battle_$screen" &
done
# Once more with the longest names there are: they may end in three dots, but nothing runs into anything (words.lua).
long() {
    part=$1 script=$2
    shift 2
    { env LONG=1 "$@" luajit "$here/sim.lua" "$addon" "$here/$script.lua" 2>&1 || echo "FAIL overlap $part broke off"; } | grep '^FAIL overlap\|^luajit' | sed "s/^FAIL overlap/FAIL long names,/" > "$parts/long_$part" &
}
for forever in 0 1; do
    [ $forever = 1 ] && game=FOREVER=1 || game=LONG=1
    long pages$forever pages $game CLASS=MAGE
    long world$forever world $game
    long late$forever late $game PLACE=arena
    for count in 10 15 40; do long battle$forever$count battle $game COUNT=$count CLASS=WARLOCK; done
done
long waiting waiting
long parts parts
long found found
long showfight showfight
long clicks clicks
long shots shots SHOTS="$drawn/"
long healer healer CLASS=PRIEST FRESH=1
long tabs tabs
for class in ROGUE PRIEST WARLOCK; do long forever_$class forever FOREVER=1 CLASS=$class; done
long nearby nearby FOREVER=1
long professions professions FOREVER=1 CLASS=ROGUE
# The map is missing: it needs a window that only tests.lua builds.
for key in none $(grep -oh 'ns.module({key = "[a-z]*"' "$addon"/*.lua | sed 's/.*"\(.*\)"/\1/' | sort -u | grep -vx map); do
    { ONLY=$key luajit "$here/sim.lua" "$addon" "$here/alone.lua" 2>&1 || echo "FAIL $key alone broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/alone_$key" &
done
{ OWN=1 luajit "$here/sim.lua" "$addon" "$here/own.lua" 2>&1 || echo "FAIL own broke off"; } | grep -A3 '^FAIL\|^luajit\|attempt' > "$parts/own" &
# The same file here and in the small addon of the app, whose folder lies beside this one.
twin="$here/../../replay/addon/SlideReplay/Replay.lua"
[ ! -e "$twin" ] || cmp -s "$twin" "$addon/Replay.lua" || echo "FAIL Replay.lua differs from $twin" >> "$parts/twin"
letters="$here/../../brand/slide-brush.ttf"
[ ! -e "$letters" ] || cmp -s "$letters" "$addon/slide-brush.ttf" || echo "FAIL slide-brush.ttf is another one than $letters: run tools/brand.py" >> "$parts/twin"
# Settings from before the new name: the empty folder, the old addon still on or off, nothing at all.
for case in stub asleep running sleeping broken fresh late app; do
    { OWN=1 CASE=$case luajit "$here/sim.lua" "$addon" "$here/former.lua" 2>&1 || echo "FAIL former $case broke off"; } | grep -A3 '^FAIL\|^luajit' > "$parts/former_$case" &
done
# With Blizzard's own code, where it is set up: finds what our stand-in answers more kindly than the game.
if [ -e "${SLIDE_WOWLESS:-$HOME/.local/share/slide/wowless}/built" ]; then
    "$here/wowless/run.sh" > "$parts/wowless" &
else
    echo "NOTE Blizzard's own code was left out, tools/wowless/setup.sh sets it up" > "$parts/wowless"
fi
# Every part of Slide is played in the real client too, by a scene (tools/scenes) whose first lines name it.
sed -n 's/^-- covers: //p' "$here"/scenes/*.lua | tr ' ' '\n' | sort -u > "$drawn/scened"
basename -s .lua "$addon"/*.lua | sort > "$drawn/files"
{
    # Data, the old names, and what only the app on the PC needs: nothing of it is seen in the game.
    comm -13 "$drawn/scened" "$drawn/files" | grep -vxE 'FlightData|TrainerData|Former|Replay' | sed 's/.*/FAIL no scene covers &.lua/'
    comm -23 "$drawn/scened" "$drawn/files" | sed 's/.*/FAIL a scene covers &.lua, which is not there/'
} > "$parts/scenes"
wait
cat "$parts"/* | grep -v '^ok' | grep .
! grep -q '^FAIL' "$parts"/*
exit
}
