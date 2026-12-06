# terminal-skinner

We don’t need an agent orchestrator. iTerm2 is enough.

[![@mkagenius on Twitter](docs/twitter-badge.svg)](https://twitter.com/mkagenius)

Make multiple **personal-use clones of a macOS app** (built for **iTerm2**), each with its
own name, Dock/Finder icon, menu-bar (tray) icon, and bundle identifier — so they install
side by side and coexist with your real terminal, each keeping its own preferences.

No fork, no build toolchain. It copies an app you already have installed, rebrands the copy,
and ad-hoc re-signs it so macOS will launch it.

> Example clones (Dock icons), each with a colored bezel so they're easy to tell apart:
>
> | Kiro | Codex | Copilot |
> |:---:|:---:|:---:|
> | <img src="docs/kiro.png" width="96"> | <img src="docs/codex.png" width="96"> | <img src="docs/copilot.png" width="96"> |
> | purple bezel | teal bezel | amber bezel |

## Why

You don't want to force anyone off their terminal. Instead you spin up lightweight,
differently-branded terminals (e.g. one per AI coding tool) that sit next to whatever
you already use.

## Requirements

- macOS
- **iTerm2** installed at `/Applications/iTerm.app` (default source; the tray-icon feature is iTerm2-specific)
- Python 3 with Pillow (`pip3 install Pillow`) — only for the icon helpers
- Built-in tools: `iconutil`, `sips`, `codesign`, `PlistBuddy` (ship with macOS)

## Quick start

```bash
# 1. get your logos as square PNGs into icons/ (see "Icons" below)
# 2. compose Dock tiles with colored bezels
python3 make-tiles.py

# 3a. build one clone
./clone-terminal.sh --name "Kiro" --id com.you.kiroterm \
    --icon icons/kiro-tile.png --tray icons/kiro.png

# 3b. or build many from a brands file
cp brands.example.txt brands.txt   # edit it
./build-all.sh brands.txt
```

Each clone lands in `/Applications`. If a Dock icon looks stale, log out/in once
(macOS caches icons aggressively — the script already gives each clone a unique
icon filename and removes the app's `Assets.car` to minimize this).

## Use a separate Claude Code profile

With Claude Code installed, run `./claude-codex` from this checkout in any terminal.
It starts `claude` with `~/.claude-codex` as its configuration directory and forwards
any arguments. To use a second account, sign in to that account from this profile.

To run the command from any directory, copy it to a directory on your `PATH`.
For example, if `~/.local/bin` is on your `PATH`:

```sh
mkdir -p "$HOME/.local/bin"
install -m 755 claude-codex "$HOME/.local/bin/claude-codex"
claude-codex
```

## How it works

For each clone the script:
1. `ditto`-copies the source `.app`
2. rewrites `CFBundleIdentifier`, `CFBundleName`, `CFBundleDisplayName`
3. installs a **uniquely-named** `.icns` (Dock/Finder) and removes `Assets.car`
   (an asset-catalog icon that would otherwise override the loose icon)
4. rebuilds the menu-bar `StatusItem.tiff` as a macOS **template** image (iTerm2 only)
5. ad-hoc re-signs so Gatekeeper will launch the edited bundle
6. refreshes Launch Services / Dock

A unique bundle id means each clone is a distinct app to macOS, with its own
preferences domain — so their themes/profiles never collide.

## Files

| File | Purpose |
|---|---|
| `clone-terminal.sh` | clone + rebrand one app (`--help` for options) |
| `build-all.sh` | build many from a `brands.txt` |
| `make-tiles.py` | compose a glyph onto a rounded, colored-bezel Dock tile |
| `make-statusitem.py` | glyph → macOS menu-bar template `StatusItem.tiff` |
| `brands.example.txt` | sample brands file |

## Does it work with terminals other than iTerm2?

The rename / Dock-icon / bundle-id / re-sign logic works on **any** macOS `.app`
(pass `--source /Applications/Whatever.app`). The **menu-bar (tray) icon** step is
iTerm2-specific because it targets iTerm2's `StatusItem.tiff`; on other apps that
step is skipped with a warning. Apple's built-in **Terminal.app cannot be cloned
for distribution** (proprietary + signed) — but you can point `--source` at it for
personal, local rename/icon experiments.

## Icons & trademarks (read this)

The Kiro, OpenAI Codex, and GitHub Copilot names/logos are **third-party trademarks**,
shown here only to illustrate what the tool does. This repo **does not ship those logo
files** — bring your own icons (`icons/*.png`). Using such logos on your own machine for
personal use is generally fine; **redistributing them is not**. Don't publish clones that
use others' trademarks.

## Legal / scope

- **Personal use only.** Clones are **ad-hoc signed**, which is fine locally but **not
  distributable** — don't hand the built `.app`s to others.
- This tool does **not** redistribute iTerm2; it operates on the copy already installed
  on your machine. iTerm2 itself is GPL and remains under its own license.
- Provided as-is, no warranty. See `LICENSE`.

## License

MIT — see [LICENSE](LICENSE).
