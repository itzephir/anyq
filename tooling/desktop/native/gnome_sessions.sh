#!/usr/bin/env bash
set -euo pipefail

for session in first second; do
  dbus-run-session -- xvfb-run -a -s '-screen 0 3840x2160x24 -dpi 96 +extension GLX' bash tooling/desktop/native/gnome_session.sh "desktop-shell-results/$session"
done
