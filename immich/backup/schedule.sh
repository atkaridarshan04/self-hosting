#!/usr/bin/env bash
# Installs or removes the nightly backup job: launchd on macOS, a systemd user timer on Linux.
# Missed runs (machine asleep or off) run as soon as it is back.
#
# Usage:
#   ./schedule.sh install [HH:MM]   default 03:00 (after Immich's own 02:00 database dump)
#   ./schedule.sh uninstall
#   ./schedule.sh status

set -euo pipefail

NAME="immich-backup"
BACKUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATH_DIRS="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

# macOS: launchd agent
LABEL="local.immich.backup"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

# Linux: systemd user units
UNIT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

parse_time() {
  local time="${1:-03:00}"
  [[ "$time" =~ ^[0-9]{1,2}:[0-9]{2}$ ]] || { echo "time must be HH:MM" >&2; exit 2; }
  HOUR=$((10#${time%%:*}))
  MINUTE=$((10#${time##*:}))
}

install_launchd() {
  mkdir -p "$(dirname "$PLIST")" "$BACKUP_DIR/logs"
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$BACKUP_DIR/backup.sh</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key>
    <string>$PATH_DIRS</string>
  </dict>
  <key>StartCalendarInterval</key>
  <dict>
    <key>Hour</key>
    <integer>$HOUR</integer>
    <key>Minute</key>
    <integer>$MINUTE</integer>
  </dict>
  <key>StandardOutPath</key>
  <string>$BACKUP_DIR/logs/launchd.log</string>
  <key>StandardErrorPath</key>
  <string>$BACKUP_DIR/logs/launchd.log</string>
</dict>
</plist>
EOF
  launchctl bootstrap "gui/$(id -u)" "$PLIST"
  printf 'Scheduled nightly backup at %02d:%02d (launchd: %s)\n' "$HOUR" "$MINUTE" "$PLIST"
}

install_systemd() {
  mkdir -p "$UNIT_DIR" "$BACKUP_DIR/logs"
  cat > "$UNIT_DIR/$NAME.service" <<EOF
[Unit]
Description=Immich nightly backup to restic

[Service]
Type=oneshot
Environment=PATH=$PATH_DIRS
ExecStart=$BACKUP_DIR/backup.sh
EOF
  cat > "$UNIT_DIR/$NAME.timer" <<EOF
[Unit]
Description=Run the Immich backup nightly

[Timer]
OnCalendar=*-*-* $(printf '%02d:%02d:00' "$HOUR" "$MINUTE")
Persistent=true

[Install]
WantedBy=timers.target
EOF
  systemctl --user daemon-reload
  systemctl --user enable --now "$NAME.timer"
  printf 'Scheduled nightly backup at %02d:%02d (systemd: %s)\n' "$HOUR" "$MINUTE" "$UNIT_DIR/$NAME.timer"
  if [[ "$(loginctl show-user "$USER" -p Linger --value 2>/dev/null || echo no)" != "yes" ]]; then
    echo "Note: user timers only run while you are logged in. To run them always: sudo loginctl enable-linger $USER"
  fi
}

uninstall() {
  case "$(uname -s)" in
    Darwin)
      launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
      rm -f "$PLIST"
      ;;
    Linux)
      systemctl --user disable --now "$NAME.timer" 2>/dev/null || true
      rm -f "$UNIT_DIR/$NAME.timer" "$UNIT_DIR/$NAME.service"
      systemctl --user daemon-reload
      ;;
  esac
  echo "Removed the nightly backup job"
}

status() {
  case "$(uname -s)" in
    Darwin) launchctl print "gui/$(id -u)/$LABEL" 2>/dev/null | grep -E 'state|last exit code|runs' || echo "not scheduled" ;;
    Linux) systemctl --user list-timers "$NAME.timer" --all --no-pager 2>/dev/null | grep -q "$NAME.timer" \
      && systemctl --user list-timers "$NAME.timer" --all --no-pager || echo "not scheduled" ;;
  esac
}

case "$(uname -s)" in
  Darwin | Linux) ;;
  *) echo "Unsupported OS $(uname -s). Run $BACKUP_DIR/backup.sh nightly with your own scheduler." >&2; exit 1 ;;
esac

case "${1:-}" in
  install)
    parse_time "${2:-}"
    if [[ "$(uname -s)" == Darwin ]]; then install_launchd; else install_systemd; fi
    ;;
  uninstall) uninstall ;;
  status) status ;;
  *) sed -n '2,9p' "$0"; exit 2 ;;
esac
