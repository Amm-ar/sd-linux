#!/bin/bash
# A second, invisible display running its own niri (or labwc, with SD_COMPOSITOR=labwc) and shell, to test changes away from the real desktop.
#   start [WIDTHxHEIGHT]   default 1920x1080; uses the repo's shell and plugins
#   run COMMAND…           run something inside, e.g. run niri msg windows
#   ipc TARGET FUNCTION…   talk to the shell inside
#   x mousemove X Y click 1, x type TEXT   pointer and keys, by xdotool
#   shot FILE.png          picture of it
#   stop
# Bluetooth is a pretend one too (fakes/fake_bluez.py): kill -USR1 on bluez.pid makes a phone ask to pair.
# No audio, battery or touchscreen inside, and its settings are a throwaway copy. The modem is a pretend one
# (fakes/fake_mm.py): `kill -USR1 $(cat ~/.cache/sd-linux-virtual/mm.pid)` delivers an SMS. 
# SD_SHELL=1 runs sd-shell (the repo's own) instead of inir. CONFIG=default starts from the repo's settings instead of a copy of yours, CONFIG=FILE from that file. SD_VIRTUAL=DIR lets two run side by side.
# Touch: a line (edgeRight, pinch3) in ~/.touch. Needs xvfb, xdotool, grim and niri or labwc.
set -u
B=${SD_VIRTUAL:-${XDG_CACHE_HOME:-$HOME/.cache}/sd-linux-virtual}; R=$B/run; H=$B/home; WM=${SD_COMPOSITOR:-$(cat "$B/wm" 2>/dev/null)}; WM=${WM:-niri}; REPO=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
inside() {
    local w s; w=$(ls "$R" 2>/dev/null | grep -E '^wayland-[0-9]+$' | head -n1); s=$(ls "$R"/niri*.sock 2>/dev/null | head -n1)
    env -i PATH="$B/bin:/usr/local/bin:/usr/bin:/bin" HOME="$H" USER="$USER" LANG=C.UTF-8 XDG_RUNTIME_DIR="$R" XDG_CURRENT_DESKTOP=$([ "$WM" = labwc ] && echo labwc:wlroots || echo niri) \
        XDG_SESSION_TYPE=wayland QT_QPA_PLATFORM=wayland QT_QPA_PLATFORMTHEME=kde LIBGL_ALWAYS_SOFTWARE=1 DBUS_SYSTEM_BUS_ADDRESS=unix:path=$R/system \
        ${w:+WAYLAND_DISPLAY=$w} ${s:+NIRI_SOCKET=$s} ${BUS:+DBUS_SESSION_BUS_ADDRESS=$BUS} "$@"
}
# NAME COMMAND…: in a session of its own, its real process id in NAME.pid and its output in NAME.log
start_inside() { local n=$1; shift; inside setsid sh -c 'echo $$ > "$0"; exec "$@"' "$B/$n.pid" "$@" >"$B/$n.log" 2>&1 & }
stop() {
    for p in shell niri labwc bluez mm system bus xvfb; do
        [ -s "$B/$p.pid" ] && kill -- "-$(cat "$B/$p.pid")" 2>/dev/null && sleep 0.5
    done
    rm -rf "$B"
}
[ -f "$B/bus" ] && BUS=$(cat "$B/bus")
case "${1:-}" in
start)
    size=${2:-1920x1080}; [[ $size =~ ^[0-9]+x[0-9]+$ ]] || { echo "size like 1920x1080"; exit 2; }
    stop; mkdir -p "$R" "$B/bin" "$H"/.config/{niri,quickshell/inir} "$H"/.local/share/inir/plugins; chmod 700 "$B" "$R"
    # Things that would reach the real hardware do nothing inside.
    for c in pkexec sudo brightnessctl ddcutil lisgd ydotool systemctl loginctl nmcli mmcli rfkill swayidle; do printf '#!/bin/sh\nexit 1\n' > "$B/bin/$c"; done
    cat > "$B/bin/mmcli" <<'M'
#!/bin/sh
f=$HOME/.mode; now=$(cat $f 2>/dev/null || echo "allowed: 4g; preferred: none")
case "$*" in *set-allowed-modes=*) echo "$*" >> $HOME/mmcli.log; [ -e $HOME/.refuse ] && { echo "error: couldn't set current modes: 'refused'" >&2; exit 1; }; sleep 2
a=$(echo "$*" | sed -n 's/.*allowed-modes=\([^ ]*\).*/\1/p' | sed 's/|/, /g'); p=$(echo "$*" | sed -n 's/.*preferred-mode=\([^ ]*\).*/\1/p'); echo "allowed: $a; preferred: ${p:-none}" > $f ;;
*"-i any"*) printf 'sim.properties.operator-code : 00101\nsim.properties.operator-name : Test SIM\n' ;;
*-K*) printf 'modem.generic.state : connected\nmodem.generic.signal-quality.value : 61\n'; case "$now" in "allowed: 3g;"*) echo "modem.generic.access-technologies.value[1] : umts" ;; *) echo "modem.generic.access-technologies.value[1] : lte" ;; esac; printf 'modem.generic.primary-sim-slot : 1\nmodem.generic.sim-slots.length : 2\nmodem.3gpp.operator-name : Test Net\nmodem.3gpp.registration-state : home\n'
printf 'modem.generic.supported-modes.value[1] : allowed: 3g; preferred: none\nmodem.generic.supported-modes.value[2] : allowed: 4g; preferred: none\nmodem.generic.supported-modes.value[3] : allowed: 3g, 4g; preferred: 4g\nmodem.generic.supported-modes.value[4] : allowed: 3g, 4g; preferred: 3g\n'; echo "modem.generic.current-modes : $now" ;;
*) exit 1 ;; esac
M
    cat > "$B/bin/nmcli" <<'M'
#!/bin/sh
hot=$HOME/.hotspot
saved=$HOME/.saved; act=$HOME/.act; log=$HOME/nmcli.log   # uuid|type|auto|name|ssid|method|address|gateway|dns
[ -e $saved ] || { printf '%s\n' 'w1|802-11-wireless|yes|Home|Home|auto|||' 'w2|802-11-wireless|yes|Cafe: upstairs|Cafe: upstairs|auto|||' 'w3|802-11-wireless|no|Old office|Old office|auto|||' 'e1|802-3-ethernet|yes|Wired connection 1||auto|||' > $saved; echo w1 > $act; }
case "$*" in *" wifi list"*|*"connection show"*|*"device show"*|"-t -f "*|radio*) ;; *) echo "$*" >> $log ;; esac
set_field() { awk -F'|' -v OFS='|' -v u="$1" -v n="$2" -v v="$3" '$1==u{$n=v}1' $saved > $saved.n && mv $saved.n $saved; }
case "$*" in
"-t -f UUID,TYPE,AUTOCONNECT,TIMESTAMP,STATE,DEVICE,NAME connection show") while IFS='|' read -r u t a n r; do on=; d=; grep -qx $u $act && { on=activated; d=wlan0; [ $u = e1 ] && d=eth0; }
 echo "$u:$t:$a:1700000000:$on:$d:$(echo "$n" | sed 's/:/\\:/g')"; done < $saved; exit ;;
"-g UUID connection show") cut -d'|' -f1 $saved; exit ;; "-g UUID connection show --active") cat $act; exit ;;
"-e no -t -f 802-11"*) u=${*##* }; awk -F'|' -v u=$u '$1==u{if($5!="")print "802-11-wireless.ssid:"$5"\n802-11-wireless.mode:infrastructure";print "ipv4.method:"$6"\nipv4.addresses:"$7"\nipv4.gateway:"$8"\nipv4.dns:"$9}' $saved; exit ;;
"-t -f DEVICE,TYPE,STATE device") echo wlan0:wifi:$(grep -q w $act && echo connected || echo disconnected); echo eth0:ethernet:unavailable; echo wwan0mbim0:gsm:connected; exit ;;
"-e no -t -f IP4"*) printf 'IP4.ADDRESS[1]:192.168.1.23/24\nIP4.GATEWAY:192.168.1.1\nIP4.DNS[1]:192.168.1.1\n'; exit ;;
*"device wifi list"*|*"dev wifi list"*) for n in "Home:80:5180:WPA2" "Cafe\\: upstairs:55:2437:WPA2" "Neighbour:40:2412:WPA2" "Library:30:2462:"; do k=${n%%:[0-9]*}; r=${n#"$k":}; i=no; grep -qx w1 $act && [ "$k" = Home ] && i=yes
 echo "$i:$(echo $r | cut -d: -f1):$(echo $r | cut -d: -f2):$k:AA\\:BB\\:${#k}:$(echo $r | cut -d: -f3):270 Mbit/s"; done; exit ;;
"radio wifi") echo enabled; exit ;;
"--wait 45 connection up uuid "*) sleep 1; u=$(echo "$*" | cut -d' ' -f6); case "$*" in *passwd-file*) cat /dev/stdin >> $log; [ -e $HOME/.badpass ] && { echo "Error: Connection activation failed: Secrets were required, but not provided." >&2; exit 4; } ;; esac; grep -v '^w' $act > $act.n; echo $u >> $act.n; mv $act.n $act; exit ;;
"--wait 45 connection down uuid "*) sleep 1; grep -vx "${*##* }" $act > $act.n; mv $act.n $act; exit 0 ;;
"connection delete uuid "*) u=${*##* }; grep -v "^$u|" $saved > $saved.n; mv $saved.n $saved; grep -vx $u $act > $act.n; mv $act.n $act; exit 0 ;;
"connection modify uuid "*connection.autoconnect*) set_field $4 3 $6; exit ;;
"connection modify uuid "*ipv4.method*) set_field $4 6 "$6"; set_field $4 7 "$8"; set_field $4 8 "${10}"; set_field $4 9 "${12}"; exit ;;
"connection add type wifi con-name "*) echo "w9|802-11-wireless|yes|$6|$8|auto|||" >> $saved; exit ;;
esac
case "$*" in "radio wwan") echo enabled ;;
"-t -f DEVICE,TYPE,STATE,CONNECTION device") echo "wlan0:wifi:connected:$([ -e $hot ] && echo Hotspot)"; echo wwan0mbim0:gsm:connected:Test Net ;;
*WIFI-PROPERTIES.AP*) echo yes ;; *hotspot*) sleep 1; touch $hot ;; *"connection down"*) rm -f $hot ;;
"-t -f TYPE,STATE device") echo gsm:connected ;;
"-t -f TYPE,DEVICE,STATE,CON-UUID device") echo gsm:wwan0mbim0:connected:u1 ;;
"-t -f UUID,TYPE connection show") printf 'u1:gsm\nu2:gsm\n' ;;
*operator-id*u1) echo 00101 ;; *operator-id*u2) echo 00102 ;; *connection.id*u1) echo "Test Net" ;; *connection.id*u2) echo "Other Net" ;;
*) exit 1 ;; esac
M
    chmod +x "$B"/bin/*
    rsync -a --exclude .git "$HOME/.config/quickshell/inir/" "$H/.config/quickshell/inir/"
    for d in services modules scripts translations assets defaults; do rsync -a "$REPO/$d/" "$H/.config/quickshell/inir/$d/"; done; cp "$REPO"/{shell,GlobalStates}.qml "$H/.config/quickshell/inir/"
    # Touch comes from a file, never from the real touchscreen: a line (edgeRight, pinch3) in ~/.touch.
    touch "$H/.touch"; P=$H/.config/quickshell/inir/scripts/touch/inir-gestures
    rm -f "$P"; printf '#!/bin/sh\nexec tail -n0 -f "$HOME/.touch"\n' > "$P"; chmod +x "$P"
    # The real one would hold the real keyboard.
    P=$H/.config/quickshell/inir/scripts/inir-clean; rm -f "$P"; printf '#!/bin/sh\necho on\nexec sleep "$1"\n' > "$P"; chmod +x "$P"
    rsync -a --delete "$REPO/plugins/" "$H/.local/share/inir/plugins/" # only the repo's
    find "$H/.config/quickshell/inir/modules" -maxdepth 1 -type l | while read -r l; do # plugin links point at the copies
        id=$(basename "$l"); if [ -d "$H/.local/share/inir/plugins/$id" ]; then ln -sfn "$H/.local/share/inir/plugins/$id" "$l"; else rm -f "$l"; fi; done
    cp -r "$HOME/.config/inir" "$H/.config/"; cp "$HOME/.config/kdeglobals" "$H/.config/" 2>/dev/null
    [ "${CONFIG:-}" = default ] && cp "$REPO/defaults/config.json" "$H/.config/inir/config.json"
    [ -f "${CONFIG:-}" ] && cp "$CONFIG" "$H/.config/inir/config.json"
    ln -s inir "$H/.config/illogical-impulse"
    mkdir -p "$H/.local/state/quickshell/user"; cp -r "$HOME/.local/state/quickshell/user/generated" "$H/.local/state/quickshell/user/"
    echo done > "$H/.local/state/quickshell/user/first_run.txt"
    # Fonts and icons are seen, never written: folders of its own, each real entry linked in one by one (the shell's own
    # font folders left out: it links its bundled fonts there, and through a link to the real folder that rewrote the real
    # ones into this display's temporary copy, broken once it was gone).
    for d in fonts icons; do
        mkdir -p "$H/.local/share/$d"
        for e in "$HOME/.local/share/$d"/*; do
            [ -e "$e" ] || continue
            case "$d/$(basename "$e")" in fonts/inir|fonts/inir-*) continue ;; esac
            ln -s "$e" "$H/.local/share/$d/$(basename "$e")"
        done
    done
    for d in accel runtime cli; do [ -e "$HOME/.local/share/inir/$d" ] && ln -s "$HOME/.local/share/inir/$d" "$H/.local/share/inir/$d"; done
    printf 'hotkey-overlay { skip-at-startup; }\nlayout { gaps 16; }\nprefer-no-csd\n' > "$H/.config/niri/config.kdl"
    for n in $(seq 90 120); do [ -e "/tmp/.X11-unix/X$n" ] || break; done
    setsid Xvfb ":$n" -screen 0 "${size}x24" -nolisten tcp >"$B/xvfb.log" 2>&1 & echo $! > "$B/xvfb.pid"; sleep 1
    setsid dbus-daemon --session --nofork --nopidfile --address="unix:path=$R/bus" >"$B/bus.log" 2>&1 & echo $! > "$B/bus.pid"
    setsid dbus-daemon --session --nofork --nopidfile --address="unix:path=$R/system" >>"$B/bus.log" 2>&1 & echo $! > "$B/system.pid"
    BUS=unix:path=$R/bus; echo "$BUS" > "$B/bus"; sleep 0.5
    start_inside mm python3 "$REPO/tests/fakes/fake_mm.py" 
    start_inside bluez python3 "$REPO/tests/fakes/fake_bluez.py"
    [ -n "${FAMILY:-}" ] && python3 - "$H/.config/inir/config.json" "$FAMILY" <<'M'
import json, sys
p, family = sys.argv[1:]; d = json.load(open(p)); d["panelFamily"] = family; json.dump(d, open(p, "w"))
M
    echo "$WM" > "$B/wm"
    if [ "$WM" = labwc ]; then
        mkdir -p "$H/.config/labwc" "$H/.local/share/themes"; cp "$REPO"/defaults/labwc/{rc.xml,environment} "$H/.config/labwc/"; [ -n "${SD_SHELL:-}" ] && cp "$REPO/sd-shell/dots/labwc/rc.xml" "$H/.config/labwc/rc.xml"
        cp -r "$REPO"/defaults/labwc/themes/sd-mac-{dark,light} "$H/.local/share/themes/"; ln -s sd-mac-dark "$H/.local/share/themes/sd-mac" # its autostart would reach the real session
        start_inside labwc env -u QT_QPA_PLATFORM DISPLAY=":$n" WLR_BACKENDS=x11 WLR_RENDERER=pixman labwc
        for _ in $(seq 20); do sleep 0.5; ls "$R"/wayland-[0-9] >/dev/null 2>&1 && break; done; sleep 1
    else
        start_inside niri env -u QT_QPA_PLATFORM DISPLAY=":$n" niri
        for _ in $(seq 20); do sleep 0.5; ls "$R"/niri*.sock >/dev/null 2>&1 && break; done; sleep 1
    fi
    echo ":$n" > "$B/display"
    if [ "$WM" = labwc ]; then win=$(DISPLAY=":$n" xwininfo -root -children | awk '/^ +0x/{print $1; exit}') # it has no name
    else win=$(DISPLAY=":$n" xdotool search --name niri | head -n1); fi
    [ -n "$win" ] && DISPLAY=":$n" xdotool windowmove "$win" 0 0 windowsize "$win" "${size%x*}" "${size#*x}" windowfocus "$win"
    if [ -n "${SD_SHELL:-}" ]; then # sd-shell, our own, with Debian's quickshell
        # its commands, from the repo: they reach this display's shell (its own XDG_RUNTIME_DIR), never the real one
        for c in sd-shell-ipc sd-screenshot sd-terminal sd-lock; do ln -sf "$REPO/sd-shell/bin/$c" "$B/bin/$c"; done
        mkdir -p "$H/.config/sd-shell"; [ -f "$HOME/.config/sd-shell/settings.json" ] && cp "$HOME/.config/sd-shell/settings.json" "$H/.config/sd-shell/"
        start_inside shell env QS_DISABLE_CRASH_HANDLER=1 QML_DISABLE_DISTANCEFIELD=1 qs -n -p "$REPO/sd-shell"
        sleep "${SETTLE:-4}"; echo "shell log: $B/shell.log"; exit 0
    fi
    qs=$(ls -d "$HOME"/.local/share/inir/runtime/*/bin/qs 2>/dev/null | sort -V | tail -n1) # inir brings its own newer Qt
    start_inside shell env QS_DISABLE_CRASH_HANDLER=1 INIR_DISABLE_HOT_RELOAD=1 INIR_LAST_GOOD_WAIT=10 "${qs:-qs}" -n -p "$H/.config/quickshell/inir"
    for _ in $(seq 60); do sleep 0.5; grep -qE "desktop still|\[Plugins\].*failed to load|Failed to load configuration" "$B/shell.log" && break; done; sleep "${SETTLE:-3}"
    [ "$WM" = niri ] && inside niri msg outputs | grep -E 'Output|Logical size'; echo "shell log: $B/shell.log" ;;
run) shift; inside "$@" ;;
ipc) shift; qs=$(ls -d "$HOME"/.local/share/inir/runtime/*/bin/qs | sort -V | tail -n1); inside "$qs" -p "$H/.config/quickshell/inir" ipc call "$@" ;;
x) shift; DISPLAY=$(cat "$B/display") xdotool "$@" ;;
shot) inside grim "$(realpath -m "${2:?file}")" ;;
stop) stop ;;
*) sed -n 2,15p "$0" ;;
esac
