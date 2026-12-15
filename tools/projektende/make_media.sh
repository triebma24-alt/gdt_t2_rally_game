#!/usr/bin/env bash
# Vorbereitung für Video + Präsentation (im Hauptordner, Git Bash):
#  1. Geist-Datei für den Geist-Clip: Autopilot (Turbo, Tal) headless → user://showcase_tal_turbo.geist
#  2. Handy-Ansicht: Autopilot in Echtzeit mit Beifahrer-Server (nur 127.0.0.1), währenddessen
#     Screenshots der mobilen Seite mit dem lokal installierten Edge/Chrome (headless, eigenes Profil; 500 px breit – schmaler lässt Headless-Edge nicht zu)
#     → build/video/handy.png (Video) und build/video/handy-*.png (Präsentation)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TOOLS="${TOOLS:-/d/Claude/THG/claude-projekt}"  # portable Werkzeuge (CLAUDE.md, Setup)
GODOT="${GODOT:-$TOOLS/godot/Godot_v4.8-stable_win64_console.exe}"
BROWSER="${BROWSER:-/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe}"
RAW="$ROOT/build/video"
PORT=18840
cd "$ROOT"
mkdir -p "$RAW"

echo "=== Geist (Turbo, Tal)"
GODOT_MCP_RUNTIME=0 "$GODOT" --headless --fixed-fps 120 --path . res://tests/autopilot.tscn -- \
	auto=turbo etappe=tal_01 geist=user://showcase_tal_turbo.geist | grep -E "AUTOPILOT|Geist"

echo "=== Handy-Ansicht (Echtzeit, Tal, Turbo – passend zum Beifahrer-Clip)"
LOG="$RAW/beifahrer.log"
GODOT_MCP_RUNTIME=0 "$GODOT" --path . --resolution 1280x720 res://tests/autopilot.tscn -- \
	auto=turbo etappe=tal_01 "beifahrer=$PORT" > "$LOG" 2>&1 &
PID=$!
for _ in $(seq 60); do grep -q "^BEIFAHRER" "$LOG" 2>/dev/null && break; sleep 0.5; done
URL=$(grep -m1 "^BEIFAHRER" "$LOG" | cut -d' ' -f2)
echo "    $URL"
PROFILE_DIR="$(cygpath -w "$RAW/browser-profil")"
shot() { # $1 = Datei, $2 = Wartezeit vorher (s), $3 = URL-Zusatz
	sleep "$2"
	"$BROWSER" --headless=new --disable-gpu --hide-scrollbars --no-first-run --user-data-dir="$PROFILE_DIR" \
		--window-size=500,1000 --force-device-scale-factor=2 --virtual-time-budget=2500 \
		--screenshot="$(cygpath -w "$RAW/$1")" "$URL${3:-}" > /dev/null 2>&1 || true
	ls -l "$RAW/$1" | awk '{print "    " $5 " B  " $NF}'
}
shot handy-1.png 14
shot handy.png 18
shot handy-2.png 22
wait $PID || true
grep -E "^(ERROR|SCRIPT ERROR)|AUTOPILOT|Server beendet" "$LOG" | grep -v "resources still in use" || true
