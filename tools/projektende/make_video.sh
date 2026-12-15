#!/usr/bin/env bash
# Gameplay-Video für den Projektabschluss: nimmt Clips aus tests/showcase.tscn per Godot-Movie-Maker auf
# (AVI, MJPEG + PCM, bei festen 30 fps; Fenster 1280×720, damit es auf den Bildschirm passt – gerendert
# wird in der Projektauflösung 1920×1080), beschriftet sie (Bauchbinde), blendet im
# Beifahrer-Clip die Handy-Ansicht ein und schneidet alles mit ffmpeg zu einem MP4 (1280×720, H.264/AAC).
#
# Aufruf im Hauptordner (dort sind die GLBs importiert), Git Bash:
#   bash tools/projektende/make_video.sh            # alles
#   bash tools/projektende/make_video.sh schnitt    # nur neu schneiden (Aufnahmen vorhanden)
#   bash tools/projektende/make_video.sh geist ziel # nur diese Clips neu aufnehmen, dann schneiden
# Voraussetzungen: Geist-Datei für den Geist-Clip und Handy-Bild build/video/handy.png
# (beides erzeugt tools/projektende/make_media.sh).
# GODOT_MCP_RUNTIME=0: läuft auch bei geöffnetem Editor (CLAUDE.md, Godot-Startregeln).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TOOLS="${TOOLS:-/d/Claude/THG/claude-projekt}"  # portable Werkzeuge (CLAUDE.md, Setup)
GODOT="${GODOT:-$TOOLS/godot/Godot_v4.8-stable_win64_console.exe}"
FFMPEG="${FFMPEG:-$TOOLS/ffmpeg/bin/ffmpeg.exe}"
FPS=30
FADE=0.35
RAW="$ROOT/build/video"
OUT="$ROOT/docs/projektende/rallye-spiel-gameplay.mp4"
FONT="C\\:/Windows/Fonts/arialbd.ttf"
FONT_R="C\\:/Windows/Fonts/arial.ttf"
cd "$ROOT"
mkdir -p "$RAW" "$(dirname "$OUT")"

# Name | Sekunden | Bauchbinde (Zeile 1 / Zeile 2)
CLIPS=(
	"menue|9.5|Hauptmenü und Fahrzeugwahl|Etappe wählen · 3D-Vorschau · Lackierungen"
	"start|8|Herbstwald · Kompakt|Countdown · Bedienungshilfe · Pace Notes oben"
	"drift|8|Herbstwald · Allrad Turbo|Drift mit Handbremse · Staub je Untergrund · Motor- und Reifenton"
	"cockpit|8|Wüstenpiste · Kompakt|Kamera C: Verfolger ↔ Cockpit"
	"sprung|6|Wüstenpiste · Allrad Turbo|Kuppe mit voller Fahrt · Landestaub"
	"schnee|8|Schnee · Allrad Turbo|Wenig Grip, Tiefschnee neben der Piste"
	"geist|12|Tal · Kompakt gegen Bestzeit-Geist|halbtransparenter Geist der besten Fahrt (10 Hz)"
	"beifahrer|9|Tal · Handy-Beifahrer|Live-Karte im Browser · Antippen → Hinweis im Spiel"
	"ziel|9|Ziel|Zeitnahme · neue Bestzeit"
)

caption() { # $1 = Datei, $2 = Text
	printf '%s' "$2" > "$1"
}

record() { # $1 = Clip, $2 = Bilder
	echo "=== Aufnahme $1 ($2 Bilder)"
	GODOT_MCP_RUNTIME=0 "$GODOT" --path . res://tests/showcase.tscn --resolution 1280x720 \
		--write-movie "$RAW/$1.avi" --fixed-fps "$FPS" --quit-after "$2" -- "clip=$1" \
		> "$RAW/$1.log" 2>&1 || true
	grep -E "^(ERROR|SCRIPT ERROR|WARNING)" "$RAW/$1.log" | grep -v "resources still in use" || true
}

if [[ "${1:-}" != "schnitt" ]]; then
	for entry in "${CLIPS[@]}"; do
		IFS='|' read -r name secs _ _ <<< "$entry"
		[[ $# -gt 0 && " $* " != *" $name "* ]] && continue
		record "$name" "$(awk "BEGIN { print int($secs * $FPS + 0.5) }")"
	done
fi

# Ab hier im Aufnahmeordner: Pfade in ffmpeg-Filtern (textfile=…) werden von Git Bash nicht umgewandelt
cd "$RAW"
ENC=(-c:v libx264 -preset slow -crf 21 -pix_fmt yuv420p -r "$FPS" -c:a aac -b:a 160k -ar 48000 -ac 2)

# Titel- und Abspannkarte (Text auf dunklem Grün, Stille)
card() { # $1 = Name, $2 = Sekunden, $3 = Titel, $4 = Untertitel
	caption "$RAW/$1_t1.txt" "$3"
	caption "$RAW/$1_t2.txt" "$4"
	"$FFMPEG" -hide_banner -loglevel error -y \
		-f lavfi -i "color=c=0x1f2a14:s=1280x720:r=$FPS:d=$2" -f lavfi -i "anullsrc=r=48000:cl=stereo" -t "$2" \
		-vf "drawtext=fontfile='$FONT':textfile='$1_t1.txt':fontcolor=white:fontsize=66:x=(w-tw)/2:y=h/2-90,\
drawtext=fontfile='$FONT_R':textfile='$1_t2.txt':fontcolor=0xffc266:fontsize=30:x=(w-tw)/2:y=h/2+10:line_spacing=12,\
fade=t=in:st=0:d=$FADE,fade=t=out:st=$(awk "BEGIN { print $2 - $FADE }"):d=$FADE" \
		"${ENC[@]}" "$RAW/$1.mp4"
}

card "00-titel" 4 "Rallye Spiel" "Godot 4.8 · entwickelt mit Claude Code
4 Etappen · 2 Autos · Bestzeit-Geist · Pace Notes · Handy-Beifahrer"
card "99-ende" 4 "Rallye Spiel" "353 automatische Prüfungen · 14 ADRs
github.com/triebma24-alt/gdt_t2_rally_game"

LIST="$RAW/concat.txt"
echo "file '00-titel.mp4'" > "$LIST"
for entry in "${CLIPS[@]}"; do
	IFS='|' read -r name secs l1 l2 <<< "$entry"
	caption "$RAW/${name}_t1.txt" "$l1"
	caption "$RAW/${name}_t2.txt" "$l2"
	out_start=$(awk "BEGIN { print $secs - $FADE }")
	# Bauchbinde unten links, blendet nach 0,4 s ein
	vf="scale=1280:720:flags=lanczos,fps=$FPS"
	inputs=(-i "$RAW/$name.avi")
	if [[ "$name" == "beifahrer" && -f "$RAW/handy.png" ]]; then
		inputs+=(-loop 1 -i "$RAW/handy.png")
		vf="[0:v]$vf[g];[1:v]scale=-1:600,format=rgba[h];[g][h]overlay=x=W-w-36:y=(H-h)/2:shortest=1"
	fi
	vf="$vf,\
drawtext=fontfile='$FONT':textfile='${name}_t1.txt':fontcolor=white:fontsize=34:x=40:y=h-128:box=1:boxcolor=0x1f2a14@0.82:boxborderw=12:alpha='min(1,max(0,(t-0.4)/0.3))',\
drawtext=fontfile='$FONT_R':textfile='${name}_t2.txt':fontcolor=0xffc266:fontsize=24:x=40:y=h-70:box=1:boxcolor=0x1f2a14@0.82:boxborderw=10:alpha='min(1,max(0,(t-0.6)/0.3))',\
format=yuv420p,fade=t=in:st=0:d=$FADE,fade=t=out:st=$out_start:d=$FADE"
	"$FFMPEG" -hide_banner -loglevel error -y "${inputs[@]}" -t "$secs" \
		-filter_complex "$vf" -af "afade=t=in:st=0:d=$FADE,afade=t=out:st=$out_start:d=$FADE,aresample=48000" \
		"${ENC[@]}" "$RAW/$name.mp4"
	echo "file '$name.mp4'" >> "$LIST"
done
echo "file '99-ende.mp4'" >> "$LIST"

echo "=== Schnitt -> $OUT"
"$FFMPEG" -hide_banner -loglevel error -y -f concat -safe 0 -i "$LIST" -c copy -movflags +faststart "$OUT"
ls -l "$OUT"

# Standbilder für Präsentation und Repo (docs/screenshots, 1600×900 aus den 1920×1080-Rohaufnahmen)
SHOTS="$ROOT/docs/screenshots"
mkdir -p "$SHOTS"
for spec in menue_etappe:menue:3.0 menue_fahrzeug:menue:8.6 wald_start:start:4.6 wald_drift:drift:5.0 \
	wueste_cockpit:cockpit:4.0 wueste_kuppe:sprung:3.2 schnee:schnee:3.0 tal_geist:geist:7.0 \
	tal_beifahrer:beifahrer:3.5 ziel:ziel:6.5; do
	IFS=':' read -r file clip at <<< "$spec"
	"$FFMPEG" -hide_banner -loglevel error -y -ss "$at" -i "$clip.avi" -frames:v 1 -vf "scale=1600:900:flags=lanczos" "$SHOTS/$file.png"
done
cp handy-1.png handy-2.png "$SHOTS/"
ls "$SHOTS"
