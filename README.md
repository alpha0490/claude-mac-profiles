# claude-mac-profiles

Run multiple Claude Desktop accounts side-by-side on macOS, each with its own Dock icon and isolated data.

Built because Claude Desktop only supports one logged-in account at a time, and switching means logging out and losing context. This is a community workaround using a flag Electron exposes — not officially supported by Anthropic.

## What you get

After running `./install.sh`:

- A `Claude Personal.app` launcher in `/Applications` → opens your existing account
- A `Claude Work.app` launcher in `/Applications` → opens a separate sandboxed account
- Both visible in your Dock, both running side-by-side, each with independent chats, settings, and tokens
- Custom profile names supported (`./install.sh Home Office Client`)

## Requirements

- macOS (tested on macOS 14+)
- [Claude Desktop](https://claude.ai/download) installed at `/Applications/Claude.app`
- An admin password (the script needs `sudo` to write to `/Applications`)

## Install

```bash
git clone https://github.com/alpha0490/claude-mac-profiles.git
cd claude-mac-profiles
chmod +x install.sh uninstall.sh
./install.sh
```

Or with custom profile names:

```bash
./install.sh Home Office
./install.sh Personal Work Client1 Client2
```

The **first** profile name uses Claude's default data directory, so your existing login is preserved. All other profiles get their own isolated data folders at `~/Library/Application Support/Claude-<Name>/`.

## After install

1. Drag the new launchers from `/Applications` to your Dock.
2. Remove the original Claude.app from your Dock if it's pinned — you should only launch via the wrappers from now on.
3. For each new profile (except the first), click its Dock launcher → a fresh Claude window opens → sign in with email → click the magic link in your inbox.
4. From now on, click `Claude Personal` for one account and `Claude Work` for the other. Both can run at the same time.

## Uninstall

```bash
./uninstall.sh              # Remove launchers, keep data
./uninstall.sh --purge      # Remove launchers AND delete sandboxed data
```

The original `Claude.app` and its default data directory are never touched, so your primary account survives a `--purge`.

## How it works

Claude Desktop is an [Electron](https://www.electronjs.org/) app. Electron supports a command-line flag, `--user-data-dir`, that tells the app to read and write its state from a different folder than the default. Different folder = different sandbox = different account.

The complication on macOS: clicking an already-running app's icon doesn't spawn a new process — macOS just brings the existing window to the front, regardless of any flags. So we need:

1. **`open -n`** to force macOS to spawn a second process of the same `.app` bundle.
2. **`--user-data-dir=<path>`** to point each instance at its own sandbox.
3. A pair of **AppleScript wrapper apps** that bake those flags in, so each Dock icon launches the right account consistently.

The install script:
- Generates a tiny AppleScript for each profile with the appropriate `open -n` command
- Compiles each script to a `.app` bundle using `osacompile`
- Copies Claude's `.icns` icon over so the wrappers look native
- Installs them to `/Applications` (via `sudo`)
- Refreshes the Dock icon cache

Each wrapper is about 50 KB. The actual Claude binary still lives at `/Applications/Claude.app` and is used by all launchers — updates to Claude apply normally and all profiles inherit them.

## Login flow (why magic-link is easier than OAuth)

Claude Desktop uses `claude://` deep links to receive auth tokens from the browser. When two Claude instances are running, macOS can route deep links to the wrong one. To avoid this:

- **First-time login for any new profile**: make sure no other Claude instance is running, click the new launcher, sign in via **email + magic link**, then quit.
- After login, the token is stored in that profile's sandbox folder. Future launches don't need any auth flow, and both instances can run simultaneously without conflict.

Magic-link is preferred over Google SSO because it doesn't depend on which browser/account is the default — the link in your inbox authenticates the *email*, not the browser session.

## Troubleshooting

**The wrong account opened.** You probably clicked the original `Claude.app` instead of a launcher. Quit it, click the right Dock launcher.

**`Error -5000` when running `install.sh`.** You don't have permission to write to `/Applications`. The script uses `sudo` — make sure you typed your password correctly when prompted.

**Wrappers show generic AppleScript icon, not Claude's.** The script couldn't find Claude's `.icns` file. Reinstall Claude Desktop, then re-run `./install.sh`.

**Magic link opened in the wrong Claude instance.** Quit all Claude instances. Launch only the launcher you want to authenticate. Click the magic link. Other launchers should be closed during this step.

**"Can't be opened because Apple cannot check it for malicious software."** Right-click the wrapper → Open → confirm. macOS only asks once for unsigned apps you built yourself.

**A profile's session got logged out unexpectedly.** Tokens occasionally expire. Quit all Claude instances, launch only the affected profile, sign in again.

## Caveats

- This relies on Electron's `--user-data-dir` flag, which is a supported Electron feature but not an Anthropic-documented one. If Claude Desktop ever switches off Electron or sandboxes its launch behavior differently, this could break.
- This is a community workaround. Anthropic has open feature requests for native multi-account support; once that ships, this repo becomes unnecessary.
- Not affiliated with or endorsed by Anthropic.

## License

MIT — see [LICENSE](LICENSE).
