#!/bin/sh
# Fetches wowless (https://github.com/wowless/wowless), which runs the interface code of Blizzard outside the game, and builds it
# for Retail and WoW Forever. Needs docker, git and about 5 GB; the first time takes a quarter of an hour, later half a minute.
# After a new patch of the game: take a newer commit here, run it, and answer what is missing in wowless.patch.
set -e
commit=0e17a0b
here=$(dirname "$(readlink -f "$0")")
home=${SLIDE_WOWLESS:-$HOME/.local/share/slide/wowless}
mkdir -p "$home/home"
[ -d "$home/src" ] || git clone -q --recurse-submodules https://github.com/wowless/wowless "$home/src"
cd "$home/src"
if [ "$(cat "$home/built" 2>/dev/null)" != "$commit $(sha256sum < "$here/wowless.patch")" ]; then
    rm -f "$home/built"
    git reset -q --hard && git clean -qfd
    git cat-file -e $commit 2>/dev/null || git fetch -q
    git checkout -q $commit && git submodule -q update --init --recursive
    git apply "$here/wowless.patch"
fi
docker image inspect slide-wowless >/dev/null 2>&1 || docker build -q -t slide-wowless -f .devcontainer/Dockerfile .
inside() { docker run --rm --cpus "${CORES:-8}" --user "$(id -u):$(id -g)" -e HOME=/home/w -v "$home/home:/home/w" -v "$PWD:/workspaces/wowless" -w /workspaces/wowless slide-wowless "$@"; }
[ -d build ] || inside cmake --preset default
inside cmake --build --preset default --target wowless_wow wow wowless_wowf wowf > "$home/build.log" 2>&1 || { tail -20 "$home/build.log"; exit 1; }
echo "$commit $(sha256sum < "$here/wowless.patch")" > "$home/built"
echo "wowless is ready: Retail $(sed -n "s/^build: '\(.*\)'/\1/p" data/products/wow/build.yaml), WoW Forever $(sed -n "s/^build: '\(.*\)'/\1/p" data/products/wowf/build.yaml)"
