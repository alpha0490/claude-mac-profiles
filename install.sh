#!/usr/bin/env bash
#
# claude-mac-profiles: install.sh
#
# Creates Dock-friendly launcher apps that let you run multiple Claude
# Desktop accounts side-by-side on macOS, each with its own isolated
# data directory (chats, tokens, settings).
#
# Usage:
#   ./install.sh                       # Defaults: "Personal", "Work"
#   ./install.sh Home Client1 Client2  # Custom profile names (first uses default data dir)
#   ./install.sh --help                # Show help
#
# The FIRST profile name keeps using Claude's default data directory,
# so your existing login is preserved. Subsequent profiles get their
# own sandboxed data dirs at ~/Library/Application Support/Claude-<Name>.

set -euo pipefail

CLAUDE_APP="/Applications/Claude.app"
INSTALL_DIR="/Applications"
SUPPORT_DIR="$HOME/Library/Application Support"

# ---------- helpers ----------

print_help() {
    cat <<EOF
claude-mac-profiles — run multiple Claude Desktop accounts on macOS

USAGE
  ./install.sh                       Install with default profiles: Personal, Work
  ./install.sh <name1> <name2> ...   Install with custom profile names
  ./install.sh --help                Show this help

EXAMPLES
  ./install.sh
  ./install.sh Personal Work Client
  ./install.sh Home Office

NOTES
  - The FIRST profile name uses Claude's default data directory.
    Your existing login on that account is preserved.
  - Subsequent profiles store their data in:
      ~/Library/Application Support/Claude-<Name>
  - Wrapper apps are installed to /Applications (requires sudo).
EOF
}

err() { echo "Error: $*" >&2; exit 1; }
info() { echo "  $*"; }
ok() { echo "✓ $*"; }

# ---------- arg parsing ----------

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    print_help
    exit 0
fi

if [ $# -eq 0 ]; then
    PROFILES=("Personal" "Work")
else
    PROFILES=("$@")
fi

# ---------- preflight ----------

echo "claude-mac-profiles installer"
echo ""

if [ ! -d "$CLAUDE_APP" ]; then
    err "Claude.app not found at $CLAUDE_APP. Install Claude Desktop from https://claude.ai/download first."
fi

if ! command -v osacompile >/dev/null 2>&1; then
    err "osacompile not found. This script requires macOS."
fi

# Find Claude's icon to reuse on the wrappers
CLAUDE_ICON=""
for candidate in "$CLAUDE_APP/Contents/Resources"/*.icns; do
    if [ -f "$candidate" ]; then
        CLAUDE_ICON="$candidate"
        break
    fi
done

if [ -z "$CLAUDE_ICON" ]; then
    echo "Warning: couldn't find Claude's .icns icon. Wrappers will use the default AppleScript icon."
fi

# Confirm with user
echo "About to install the following Dock launchers to $INSTALL_DIR :"
for i in "${!PROFILES[@]}"; do
    name="${PROFILES[$i]}"
    if [ "$i" -eq 0 ]; then
        info "Claude $name.app   (uses default data dir — keeps current login)"
    else
        info "Claude $name.app   (uses Claude-$name sandbox)"
    fi
done
echo ""
read -p "Proceed? [y/N] " -r reply
echo ""
if [[ ! "$reply" =~ ^[Yy]$ ]]; then
    echo "Cancelled."
    exit 0
fi

# Request sudo upfront so the prompt doesn't appear mid-loop
echo "This requires sudo to write to $INSTALL_DIR."
sudo -v

# ---------- build & install ----------

TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

for i in "${!PROFILES[@]}"; do
    profile="${PROFILES[$i]}"
    wrapper_name="Claude $profile.app"
    wrapper_path="$TMPDIR/$wrapper_name"
    script_file="$TMPDIR/launcher-$profile.applescript"

    # Build the AppleScript. First profile uses default data dir;
    # the rest use Claude-<Name>.
    if [ "$i" -eq 0 ]; then
        cat > "$script_file" <<'APPLESCRIPT'
do shell script "open -n -a \"/Applications/Claude.app\" > /dev/null 2>&1 &"
APPLESCRIPT
    else
        # Use printf to embed the profile name while preserving $HOME literal
        printf 'do shell script "open -n -a \\"/Applications/Claude.app\\" --args --user-data-dir=\\"$HOME/Library/Application Support/Claude-%s\\" > /dev/null 2>&1 &"\n' "$profile" > "$script_file"
    fi

    # Compile to .app bundle
    osacompile -o "$wrapper_path" "$script_file"

    # Replace icon if we found one
    if [ -n "$CLAUDE_ICON" ]; then
        cp "$CLAUDE_ICON" "$wrapper_path/Contents/Resources/applet.icns"
    fi

    # Move to /Applications, replacing any existing wrapper of the same name
    if [ -d "$INSTALL_DIR/$wrapper_name" ]; then
        sudo rm -rf "$INSTALL_DIR/$wrapper_name"
    fi
    sudo mv "$wrapper_path" "$INSTALL_DIR/"

    ok "Installed $INSTALL_DIR/$wrapper_name"
done

# Refresh Finder/Dock icon cache so new icons appear immediately
for profile in "${PROFILES[@]}"; do
    sudo touch "$INSTALL_DIR/Claude $profile.app"
done
killall Dock 2>/dev/null || true
killall Finder 2>/dev/null || true

# ---------- post-install instructions ----------

cat <<EOF

Done.

Next steps:
  1. Open Finder → /Applications and drag each "Claude <Profile>.app" to your Dock.
  2. (Optional) Right-click the original Claude.app in your Dock → Options →
     "Remove from Dock" so you don't launch it directly anymore.
  3. For each profile EXCEPT "${PROFILES[0]}" (which keeps your current login):
     - Quit any running Claude (Cmd+Q in each window).
     - Click "Claude <Profile>" in the Dock — a fresh window opens.
     - Sign in with email → click the magic link in your inbox.
     - Quit.
  4. From now on, always launch via the Dock launchers, never the original Claude.app.

Both accounts can run side-by-side once each is logged in.
EOF
