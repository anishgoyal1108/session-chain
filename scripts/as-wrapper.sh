#!/bin/bash
# as 'COMMAND STRING': run a command string as __OWNER__ in __PROJECT__, from a root chain session. When __OWNER__ has a desktop session
# running, its display, bus and desktop variables come along (so GUI tools, notify-send and Flatpak work); otherwise a plain login
# environment. Written by session-chain's init-chain.sh; an apostrophe inside the string ends its quoting: put such text in a script.
U=__OWNER__
H=$(getent passwd "$U" | cut -d: -f6); UID_=$(id -u "$U")
P=$(pgrep -u "$U" -x 'plasmashell|gnome-shell|kwin_wayland|sway|Hyprland|niri|xfce4-session|cinnamon|mate-session|lxqt-session' | head -1)
envs=(HOME="$H" USER="$U" LOGNAME="$U" SHELL=/bin/bash LANG="${LANG:-en_US.UTF-8}"
      PATH="/usr/local/bin:/usr/bin:/bin:$H/.local/bin:/var/lib/flatpak/exports/bin:$H/.local/share/flatpak/exports/bin"
      XDG_RUNTIME_DIR="/run/user/$UID_" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$UID_/bus")
if [ -n "$P" ]; then
    for k in WAYLAND_DISPLAY DISPLAY XAUTHORITY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP KDE_FULL_SESSION KDE_SESSION_VERSION \
             DESKTOP_SESSION YDOTOOL_SOCKET; do
        v=$(tr '\0' '\n' < "/proc/$P/environ" 2>/dev/null | sed -n "s/^$k=//p" | head -1)
        [ -n "$v" ] && envs+=("$k=$v")
    done
    # GNOME keeps the display variables in the systemd user environment, not in gnome-shell's own.
    for kv in $(sudo -u "$U" XDG_RUNTIME_DIR="/run/user/$UID_" systemctl --user show-environment 2>/dev/null | grep -E '^(WAYLAND_DISPLAY|DISPLAY|XAUTHORITY)='); do
        case " ${envs[*]} " in *" ${kv%%=*}="*) ;; *) envs+=("$kv") ;; esac
    done
fi
exec sudo -u "$U" env -i "${envs[@]}" bash -c "cd '__PROJECT__' && $*"
