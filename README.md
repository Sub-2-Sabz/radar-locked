<div align="center">

<img src="app/assets/brand/logo.png" width="150" alt="Radar Locked">

# Radar Locked

**Beige sniping for Politics & War, with an AI co-pilot.**
Android · Windows · Linux · no server needed

[![Build](https://github.com/Sub-2-Sabz/radar-locked/actions/workflows/build.yml/badge.svg)](https://github.com/Sub-2-Sabz/radar-locked/actions/workflows/build.yml)
[![Release](https://img.shields.io/github/v/release/Sub-2-Sabz/radar-locked?color=3CF614)](https://github.com/Sub-2-Sabz/radar-locked/releases/latest)

[Download](https://github.com/Sub-2-Sabz/radar-locked/releases/latest) · [Changelog](app/assets/CHANGELOG.md)

</div>

> Radar Locked alerts you and opens the declare page. **You declare by hand:** automating war
> declarations is against the [game rules](https://politicsandwar.com/rules).

## Features

| | |
|---|---|
| 📡 **Radar** | Open and beiged targets (up to 6 days ahead), richest first |
| 🎯 **My targets** | Add any nation by name, leader name or ID |
| ⚔️ **Attack plans** | Fewest-MAP plan for each war, with a reminder for every attack |
| 🔒 **Super Lock** | Full-screen lock, live rechecks every 30 s, floating countdown on Android |
| 🤖 **Warco** | AI assistant with your own key: chat, tips and one-tap app changes |
| 🛡️ **Defence** | Incoming wars, hostiles in range, under-attack alarm |
| 🧪 **Simulator** | Roll odds and the chance to beige with any force |
| 📊 **Profiles and stats** | Flags, alliances, treaties, war history, your earnings |
| 🔔 **Alerts** | Phone and desktop alarms, rich Discord cards |
| 🎨 **Customize** | Colours, AMOLED, motion, text size, layout, sounds |
| 🗂️ **Library** | Filter presets, target notes, backup and restore |
| ⬆️ **Auto-update** | Checksum-verified updates from GitHub releases |

## Install

From the [latest release](https://github.com/Sub-2-Sabz/radar-locked/releases/latest):

| Device | File | Then |
|---|---|---|
| Android (most phones) | `radar-locked-android-arm64-v8a.apk` | Allow notifications and alarms; set battery use to *Unrestricted* |
| Android (older, 32-bit) | `radar-locked-android-armeabi-v7a.apk` | Same |
| Windows | `radar-locked-windows-x64.zip` | Unzip to a folder you own, run `radar_locked.exe` |
| Linux | `radar-locked-linux-x64.tar.gz` | Extract, run `./radar_locked` (needs `libsecret` and a keyring) |

Paste your own P&W API key (bottom of your in-game Account page). Desktop alerts need the app open.

Updating from 1.x or 2.x on Android: uninstall the old app once, because 3.0.0 starts using a
permanent signing key. Updates after that install over the top.

## Warco

Open **Warco → Set up**, choose a service, paste your key and tap *Save and test*.

- **Google Gemini** (has a free tier), **OpenAI-compatible** (OpenAI, Groq, OpenRouter) or **Anthropic Claude**.
- It sees a summary of your nation, filters, targets and wars. It never gets API keys, webhooks or
  your do-not-raid list. Your chosen AI service receives that summary.
- It can propose alarms, filter and theme changes, notes and rescans. Nothing happens until you tap **Do it**.
- It cannot declare wars. It can be wrong: check numbers before acting.

## Do-not-raid list

One entry per line (`alliance:1234`, `alliance:Name`, `nation:5678`). Edit it in the app and,
optionally, point everyone at one shared raw text link. This repo is public, so keep the list
elsewhere (for example a secret gist).

## Discord alerts without a server

In **Settings → Secrets and variables → Actions** add:

| Secret | Value |
|---|---|
| `PNW_API_KEY` | an API key |
| `DISCORD_WEBHOOK` | channel webhook URL |
| `DNR_URL` | optional https link to your list |

Optional variables: `MIN_LOOT`, `MIN_SCORE`, `MAX_SCORE`, `INCLUDE_MEMBERS=true`, `DEFENCE=false`.
The job runs 30 minutes before each turn and also reports wars declared on the key's owner.
GitHub may start it late, and pauses schedules in repos with no activity for 60 days.

## Releasing a new version

1. Raise `version:` in `app/pubspec.yaml` and `appVersion` in `app/lib/version.dart`.
2. Add a `## x.y.z` section to `app/assets/CHANGELOG.md`.
3. Push to `main`. GitHub Actions tests, builds, signs and publishes the release.

One-time setup: add the `ANDROID_KEYSTORE_B64` and `ANDROID_KEYSTORE_PASSWORD` secrets
(key alias `radar`). Without them nothing is published. **Keep a copy of the key:** if it is
lost, users must uninstall to get new versions.

## Good to know

- **Timing:** turns change on even UTC hours and finish 30 s after the hour; the 00:00 UTC day
  change takes 10 minutes. Finish the CAPTCHA about 20 s before.
- **Loot** is estimated from the target's last two defeats. Nobody can see what they hold, so check the confidence level.
- **Attack plans** assume likely rolls and redo themselves from the real result after each refresh. Attacks made while
  the app is closed are picked up the next time it opens.
- **Odds** are for a single roll with the units last seen. The simulator ignores unit losses and control effects.
- **War range** defaults to 0.75x–2.5x your score and can be changed in Settings.
- **Defence alarms** need the app running. Use the Discord alerts for when it is closed.

## Project layout

| Folder | What |
|---|---|
| `core/` | Rust game math, shared by the app and Python |
| `app/` | Flutter interface (Material 3) |
| `python/` | Discord alerter |
| `tools/` | Asset and platform build helpers |

```sh
cd core && cargo test && cargo build --release
cd ../python && python3 -m unittest discover -s tests
cd ../app && flutter pub get && flutter analyze
```
