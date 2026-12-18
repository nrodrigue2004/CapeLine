#!/usr/bin/env bash
# The UI and menu audit: every screen and panel drawn headless at five device sizes, then checked
# (tests/ui_audit.py). Writes notes/UI Audit.md.
#   bash tests/ui_audit.sh [build/Capeline.rbxl]
set -eu
PLACE="${1:-build/Capeline.rbxl}"
OUT="${UI_AUDIT_DIR:-build/ui_audit}" # (UI_AUDIT_REUSE=1 checks the last drawn shots again)
mkdir -p "$OUT"
SCENES="hud menu gear loadout shop shop:emotes settings settings:popups journal journal:jobs journal:rogues journal:rep journal:lore map creator creator:body creator:suit creator:head creator:visage creator:hair creator:weapon pass world contracts badges daily emotes photo loading qte combo help join welcome busy duel"
ARGS=""
for dev in "PC:1280x720" "Tablet:1024x768" "Phone:667x375" "SmallPhone:568x320" "TallPhone:844x390"; do
	name="${dev%%:*}"
	size="${dev#*:}"
	if [ "${UI_AUDIT_REUSE:-0}" != "1" ] || [ ! -f "$OUT/$name.json" ]; then
		UISHOT_SIZE="$size" lune run tests/uishot.luau "$PLACE" "$OUT/$name.json" $SCENES >"$OUT/$name.log" 2>&1 || true
	fi
	ARGS="$ARGS $OUT/$name.json:$name"
done
python3 tests/ui_audit.py "notes/UI Audit.md" $ARGS
