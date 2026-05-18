#!/usr/bin/env bash
#
# claude-mac-profiles: uninstall.sh
#
# Removes the Dock launcher apps created by install.sh. Optionally
# purges sandboxed account data with --purge.
#
# Usage:
#   ./uninstall.sh                       # Remove launchers, keep data
#   ./uninstall.sh --purge               # Remove launchers AND sandboxed data
#   ./uninstall.sh Personal Work         # Remove specific named launchers
#   ./uninstall.sh --purge Personal Work # Remove specific launchers AND their data
#   ./uninstall.sh --help                # Show help

set -euo pipefail

INSTALL_DIR="/Applications"
SUPPORT_DIR="$HOME/Library/Application Support"

print_help() {
    cat <<EOF
claude-mac-profiles uninstaller

USAGE
  ./uninstall.sh                       Remove Personal & Work launchers (data preserved)
  ./uninstall.sh --purge               Also delete sandboxed data folders
  ./uninstall.sh <name1> <name2> ...   Target specific profile names
  ./uninstall.sh --purge <name1> ...   Specific names + delete their data
  ./uninstall.sh --help                Show this help

NOTE
  - Without --purge, your account chats and tokens in
    ~/Library/Application Support/Claude-<Name>/ are kept.
  - The first profile uses Claude's default data directory
    (~/Library/Application Support/Claude/), which is NEVER touched
    by --purge to avoid wiping your original account by accident.
EOF
}

ok() { echo "✓ $*"; }
info() { echo "  $*"; }

PURGE=0
PROFILES=()

for arg in "$@"; do
    case "$arg" in
        --help|-h) print_help; exit 0 ;;
        --purge)   PURGE=1 ;;
        *)         PROFILES+=("$arg") ;;
    esac
done

if [ ${#PROFILES[@]} -eq 0 ]; then
    PROFILES=("Personal" "Work")
fi

echo "claude-mac-profiles uninstaller"
echo ""
echo "Will remove these Dock launchers:"
for p in "${PROFILES[@]}"; do
    info "$INSTALL_DIR/Claude $p.app"
done
if [ "$PURGE" -eq 1 ]; then
    echo ""
    echo "Will also DELETE these sandboxed data folders:"
    for p in "${PROFILES[@]:1}"; do
        info "$SUPPORT_DIR/Claude-$p"
    done
    echo ""
    echo "(The default data folder $SUPPORT_DIR/Claude is NEVER touched.)"
fi
echo ""
read -p "Proceed? [y/N] " -r reply
echo ""
if [[ ! "$reply" =~ ^[Yy]$ ]]; then
    echo "Cancelled."
    exit 0
fi

echo "This requires sudo to remove from $INSTALL_DIR."
sudo -v

for p in "${PROFILES[@]}"; do
    wrapper="$INSTALL_DIR/Claude $p.app"
    if [ -d "$wrapper" ]; then
        sudo rm -rf "$wrapper"
        ok "Removed $wrapper"
    else
        info "Skipped (not present): $wrapper"
    fi
done

if [ "$PURGE" -eq 1 ]; then
    # Skip index 0 — that's the profile using the default data dir
    for p in "${PROFILES[@]:1}"; do
        datadir="$SUPPORT_DIR/Claude-$p"
        if [ -d "$datadir" ]; then
            rm -rf "$datadir"
            ok "Purged $datadir"
        else
            info "Skipped (not present): $datadir"
        fi
    done
fi

killall Dock 2>/dev/null || true
killall Finder 2>/dev/null || true

echo ""
echo "Done."
