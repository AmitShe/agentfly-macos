# Agentfly for macOS

Agentfly is a macOS menu bar app that shows the status of local Codex conversations and agents. It reads Codex's local SQLite and JSONL files, displays a status color in the menu bar, and sends a named macOS notification when a conversation changes state. It supports Hebrew and English, and shows the reset time when Codex reports a usage limit.

The app requires macOS 13 or later. It runs locally and does not need a network service. It has no external device integration.

## Install

Download `Agentfly-v1.4.0-universal.zip` and `SHA256SUMS-v1.4.0` from the [v1.4.0 release](https://github.com/AmitShe/agentfly-macos/releases/tag/v1.4.0), then verify the archive with `shasum -a 256 -c SHA256SUMS-v1.4.0`. Unzip it, move `Agentfly.app` into Applications, and open it. On first launch, macOS may ask you to allow notifications. If Gatekeeper blocks the unsigned app, open it through Finder's **Open** context menu or System Settings → Privacy & Security → **Open Anyway** after verifying the checksum.

If an older Agentfly or Codex Blink is running, quit it before opening the new app. Remove its old login item if present to prevent two menu bar processes. You can add Agentfly to Login Items in System Settings.

## Build from source

Install Apple's Xcode Command Line Tools, then run:

```sh
bash Scripts/test.sh
python3 Scripts/build.py --universal
open build/Agentfly.app
```

`Scripts/build.py` also accepts `--app /path/to/Agentfly.app` and builds only the app bundle. The build is signed ad hoc, not notarized.

## How it works

Agentfly reads `~/.codex/thread_history_1.sqlite`, `~/.codex/state_5.sqlite`, and the rollout files referenced by the database. It does not write to Codex's databases. Pausing monitoring is stored in `~/Library/Application Support/Agentfly/manual-off`. Notification and language preferences are stored in the app's macOS defaults domain.

Source lives in `Sources/`; tests in `Tests/`. The macOS bundle identifier is `com.amitsheffer.agentfly`.
