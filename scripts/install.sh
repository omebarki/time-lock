#!/bin/bash
# Installation de TimeLock. À lancer avec sudo depuis la racine du projet :
#   sudo scripts/install.sh
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Lancez avec sudo : sudo scripts/install.sh" >&2
    exit 1
fi

cd "$(dirname "$0")/.."
BUILD_USER="${SUDO_USER:-$USER}"

echo "→ Compilation (release)…"
sudo -u "$BUILD_USER" swift build -c release

BIN=".build/release"
echo "→ Installation des binaires…"
install -d -m 755 /usr/local/libexec/timelock /usr/local/bin
install -m 755 "$BIN/timelockd" /usr/local/libexec/timelock/timelockd
install -m 755 "$BIN/timelock-agent" /usr/local/libexec/timelock/timelock-agent
install -m 755 "$BIN/timelock-menu" /usr/local/libexec/timelock/timelock-menu
install -m 755 "$BIN/timelock-setup" /usr/local/libexec/timelock/timelock-setup
install -m 755 "$BIN/timelockctl" /usr/local/bin/timelockctl

echo "→ Installation des services launchd…"
install -m 644 -o root -g wheel launchd/com.timelock.daemon.plist /Library/LaunchDaemons/
install -m 644 -o root -g wheel launchd/com.timelock.agent.plist /Library/LaunchAgents/
install -m 644 -o root -g wheel launchd/com.timelock.menu.plist /Library/LaunchAgents/
install -d -m 755 "/Library/Application Support/TimeLock"

echo "→ Démarrage du Gardien…"
launchctl bootout system/com.timelock.daemon 2>/dev/null || true
launchctl bootstrap system /Library/LaunchDaemons/com.timelock.daemon.plist

echo
echo "✓ TimeLock installé."
echo "  Étape suivante : sudo timelockctl init --child <compte_enfant>"
echo "  (ou, en fenêtre : sudo timelockctl init --assistant)"
echo "  (le Bouclier démarrera automatiquement à la prochaine connexion de l'enfant ;"
echo "   le Tableau de bord apparaîtra dans la barre de menus à la prochaine ouverture de session)"
