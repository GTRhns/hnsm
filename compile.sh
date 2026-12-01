#!/bin/sh
# Usage: ./compile.sh /path/to/amxmodx/scripting
# Compiles the six HNS plugins with the amxxpc in that folder.
set -e
SCR="${1:-.}"
HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$SCR/compiled" "$SCR/include"
cp -f "$HERE"/scripting/include/*.inc "$SCR/include/"
cp -a "$HERE"/scripting/include/hnsm "$SCR/include/"
for p in hnsm_match hnsm_stats hnsm_social hnsm_tools hnsm_staff hnsm_prefog; do
  cp -f "$HERE/scripting/$p.sma" "$SCR/"
  (cd "$SCR" && ./amxxpc "$p.sma" -o"compiled/$p.amxx")
done
echo "Done: see $SCR/compiled/"
