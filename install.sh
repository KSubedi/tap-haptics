#!/bin/sh
# Installs tap-haptics for the current user: the program in /usr/local/bin, a
# systemd service, and a starter config. Run as yourself; it asks for root once.
#   SUDO=doas ./install.sh    to use something other than sudo
set -eu
here=$(cd "$(dirname "$0")" && pwd)
user=${SUDO_USER:-$(id -un)}
if [ "$user" = root ]; then
    echo "Run this as the user who uses the touchpad, not as root." >&2; exit 1
fi
uid=$(id -u "$user")
home=$(getent passwd "$user" | cut -d: -f6)
if [ "$(id -u)" = 0 ]; then SUDO=; else SUDO=${SUDO:-sudo}; fi

python3 - <<'PY' || { echo "Missing dependencies; see README." >&2; exit 1; }
import ctypes, sys
missing = []
try:
    import numpy
except ImportError:
    missing.append("python numpy")
for lib in ("libinput.so.10", "libasound.so.2", "libpulse.so.0", "libpulse-simple.so.0"):
    try:
        ctypes.CDLL(lib)
    except OSError:
        missing.append(lib)
if missing:
    print("missing:", ", ".join(missing), file=sys.stderr)
    sys.exit(1)
PY
command -v pactl >/dev/null || { echo "missing: pactl" >&2; exit 1; }

unit=$(mktemp)
trap 'rm -f "$unit"' EXIT
sed -e "s/@USER@/$user/" -e "s/@UID@/$uid/" "$here/tap-haptics.service.in" > "$unit"
chmod 644 "$unit"

$SUDO sh -c "
    install -Dm755 '$here/tap-haptics' /usr/local/bin/tap-haptics &&
    install -Dm644 '$unit' /etc/systemd/system/tap-haptics.service &&
    systemctl daemon-reload &&
    systemctl enable tap-haptics.service &&
    systemctl restart tap-haptics.service"

conf="$home/.config/tap-haptics.conf"
if [ ! -e "$conf" ]; then
    install -Dm644 "$here/tap-haptics.conf.example" "$conf"
    [ "$(id -u)" = 0 ] && chown "$user:" "$conf"
    echo "Wrote $conf"
fi
echo "Installed. Tap the touchpad. \`tap-haptics --check\` shows what was detected."
