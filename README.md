# Radar Locked

Beige snipe tracker for Politics & War. Android, Windows, Linux. No server needed.

It alerts you and opens the declare page. **You declare by hand**: automating war
declarations is against the [game rules](https://politicsandwar.com/rules).

## Install
Get the files from **Releases** (or a **Build** run under Actions).

- **Android:** `app-arm64-v8a-release.apk`. For 32-bit phones use `armeabi-v7a`.
  Allow notifications and alarms, and set battery use to *Unrestricted*
  so the phone does not kill alarms.
- **Windows:** unzip, run `radar_locked.exe`. Keep the app open for alerts.
- **Linux:** extract, run `./radar_locked`. Needs `libsecret` and a keyring.
  Keep the app open for alerts.

Paste your own API key (bottom of your in-game Account page). Never share it.

## Version 2
- **Super Lock:** full-screen lock on one target, rechecked every 30 s (units, defence slots, beige exit).
  On Android, *Float over the game* shows a countdown above your browser (needs "Display over other apps").
  Tap it for the declare page, hold it to close. Android may drop it if it kills the app in the background.
- **Profiles:** flags, alliance, treaties, government and policies, and war history with a loot chart.
- **Battle simulator:** roll odds and the chance to beige for any force. It ignores unit losses and control effects.
- **Stats:** your last 60 wars, loot by day and biggest haul.
- **Looks and sounds:** five colour themes and four alarm sounds.

## Do-not-raid list
One entry per line (`alliance:1234`, `alliance:Name`, `nation:5678`). Edit it in the
app, and optionally point everyone at one shared raw text link. This repo is
public, so keep the list elsewhere (for example a secret gist).

## Discord alerts without a server
In **Settings → Secrets and variables → Actions** add:

| Secret | Value |
|---|---|
| `PNW_API_KEY` | an API key |
| `DISCORD_WEBHOOK` | channel webhook URL |
| `DNR_URL` | optional https link to your list |

Optional variables: `MIN_LOOT`, `MIN_SCORE`, `MAX_SCORE`, `INCLUDE_MEMBERS=true`.
The job runs 30 minutes before each turn. GitHub may start it late, and pauses
schedules in repos with no activity for 60 days.

## Snipe timing
Turns change on even UTC hours and finish 30 s after the hour. The 00:00 UTC day
change takes 10 minutes. Snipe mode counts down to that moment using network time.
Finish the CAPTCHA about 20 s before.

## What the numbers mean
- **Loot** is estimated from the target's last defeat, adjusted to your war policy
  and Advanced Pirate Economy. It is not what they hold now.
- **Odds** are the chance of winning a single roll with the units last seen.
- **War range** defaults to 0.75x–2.5x your score and can be changed in Settings.

## Updating the app on Android
Builds are signed with a temporary key unless you add `ANDROID_KEYSTORE_B64` and
`ANDROID_KEYSTORE_PASSWORD` secrets (key alias `radar`). Without them, uninstall
the old version before installing a new one.

## Layout
`core/` Rust math · `app/` Flutter UI · `python/` Discord alerter · `tools/` build helpers.
API queries in `app/assets/queries/` are shared by the app and Python.
