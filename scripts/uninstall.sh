#!/bin/bash
# Désinstallation complète de TimeLock : sudo scripts/uninstall.sh
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Lancez avec sudo : sudo scripts/uninstall.sh" >&2
    exit 1
fi

launchctl bootout system/com.timelock.daemon 2>/dev/null || true
rm -f /Library/LaunchDaemons/com.timelock.daemon.plist
rm -f /Library/LaunchAgents/com.timelock.agent.plist
rm -f /Library/LaunchAgents/com.timelock.menu.plist
rm -rf /usr/local/libexec/timelock
rm -f /usr/local/bin/timelockctl
rm -rf "/Library/Application Support/TimeLock"
pkill -f timelock-agent 2>/dev/null || true
pkill -f timelock-menu 2>/dev/null || true

echo "✓ TimeLock désinstallé."
