#!/bin/bash
# Construit le paquet d'installation autonome de TimeLock, à copier sur un autre Mac :
#   scripts/package.sh [version]      → dist/TimeLock-<version>.pkg
# Sans sudo. Binaires universels (Apple Silicon + Intel), macOS 13 minimum ; le Mac
# cible n'a besoin ni de Swift ni de Xcode.
# Les écrans de l'installeur (accueil, fin) sont dans scripts/pkg : distribution.xml et
# resources/<langue>.lproj, une langue par dossier.
set -euo pipefail
umask 022 # les droits du dossier d'assemblage sont ceux qu'aura le Mac cible

if [[ $EUID -eq 0 ]]; then
    echo "Lancez sans sudo : scripts/package.sh" >&2
    exit 1
fi

cd "$(dirname "$0")/.."

VERSION="${1:-1.0.$(git rev-list --count HEAD 2>/dev/null || echo 0)}"
ARCHS=(arm64 x86_64)
BINARIES=(timelockd timelock-agent timelock-menu timelock-setup timelockctl)
ROOT=".build/pkg/root"
LIBEXEC="$ROOT/usr/local/libexec/timelock"
COMPONENTS=".build/pkg/components"
PKG="dist/TimeLock-$VERSION.pkg"

echo "→ Compilation release (${ARCHS[*]})…"
ARCH_FLAGS=()
for arch in "${ARCHS[@]}"; do
    ARCH_FLAGS+=(--arch "$arch")
done
# Une seule invocation : SwiftPM produit directement des binaires universels.
# (Une invocation par architecture écraserait le résultat de la précédente.)
swift build -c release "${ARCH_FLAGS[@]}"
BIN="$(swift build -c release "${ARCH_FLAGS[@]}" --show-bin-path)"

echo "→ Assemblage du paquet…"
rm -rf "$ROOT" "$COMPONENTS"
install -d -m 755 "$LIBEXEC" "$ROOT/Library/LaunchDaemons" "$ROOT/Library/LaunchAgents" "$COMPONENTS" dist

for bin in "${BINARIES[@]}"; do
    for arch in "${ARCHS[@]}"; do
        if ! lipo "$BIN/$bin" -verify_arch "$arch"; then
            echo "✗ $bin : architecture $arch absente." >&2
            exit 1
        fi
    done
    install -m 755 "$BIN/$bin" "$LIBEXEC/$bin"
    # L'éditeur de liens ne signe que la tranche arm64 : signature ad hoc des deux.
    codesign --force --sign - "$LIBEXEC/$bin" 2>/dev/null
    codesign --verify --all-architectures "$LIBEXEC/$bin"
done

install -m 755 scripts/uninstall.sh "$LIBEXEC/uninstall.sh"
install -m 644 launchd/com.timelock.daemon.plist "$ROOT/Library/LaunchDaemons/"
install -m 644 launchd/com.timelock.agent.plist launchd/com.timelock.menu.plist "$ROOT/Library/LaunchAgents/"

# Le paquet de composants (fichiers + postinstall), puis l'archive produit qui l'habille
# des écrans de l'installeur : accueil et fin en français, anglais et espagnol.
pkgbuild --quiet \
    --root "$ROOT" \
    --scripts scripts/pkg/scripts \
    --identifier com.timelock.pkg \
    --version "$VERSION" \
    --ownership recommended \
    --install-location / \
    "$COMPONENTS/TimeLock-component.pkg"

productbuild --quiet \
    --distribution scripts/pkg/distribution.xml \
    --resources scripts/pkg/resources \
    --package-path "$COMPONENTS" \
    --identifier com.timelock.installer \
    --version "$VERSION" \
    "$PKG"

echo
echo "✓ $PKG ($(du -h "$PKG" | cut -f1 | tr -d ' '), $(lipo -archs "$LIBEXEC/timelockd"))"
echo "  Sur l'autre Mac, depuis le compte administrateur du parent :"
echo "    double-clic sur le paquet : l'installeur ouvre l'assistant (choix de l'enfant"
echo "    surveillé dans la liste des comptes, code parent) ;"
echo "  ou, au Terminal :"
echo "    sudo installer -pkg TimeLock-$VERSION.pkg -target /"
echo "    sudo timelockctl init --weekdays 2h --weekend 3h"
