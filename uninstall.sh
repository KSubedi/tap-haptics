#!/bin/sh
# Removes the service and the program. Your config file is left alone.
set -eu
if [ "$(id -u)" = 0 ]; then SUDO=; else SUDO=${SUDO:-sudo}; fi
$SUDO sh -c "
    systemctl disable --now tap-haptics.service 2>/dev/null
    rm -f /etc/systemd/system/tap-haptics.service /usr/local/bin/tap-haptics
    systemctl daemon-reload"
echo "Removed. ~/.config/tap-haptics.conf was kept."
