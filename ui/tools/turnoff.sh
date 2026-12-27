#!/bin/sh
# A whole life of the addon in twelve logins: set up on two characters, played, turned off, and back once more.
here=$(dirname "$(readlink -f "$0")")
state=$(mktemp)
trap 'rm -f "$state"' EXIT
for step in 1 2 3 4 5 6 7 8 9 10 11 12; do
    FRESH=1 STEP=$step STATE=$state luajit "$here/sim.lua" "$here/../SlideUI" "$here/turnoff.lua" 2>&1 || { echo "FAIL turn off, step $step broke off"; exit 1; }
done
