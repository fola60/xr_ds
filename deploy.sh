#!/bin/sh
set -e
HEADSET=${HEADSET:-192.168.0.160:5555}
cd "$(dirname "$0")"
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-debug "Android" build/xr_ds.apk
for i in 1 2 3; do
	adb connect "$HEADSET" >/dev/null 2>&1
	[ "$(adb -s "$HEADSET" get-state 2>/dev/null)" = device ] && break
	[ "$i" = 3 ] && echo "Can't reach $HEADSET. Wake the headset, or plug in and run: adb tcpip 5555" && exit 1
	sleep 2
done
adb -s "$HEADSET" install -r build/xr_ds.apk
adb -s "$HEADSET" shell am start -n com.fola60.xrds/com.godot.game.GodotAppLauncher
