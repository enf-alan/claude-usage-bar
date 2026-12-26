# EvenUsage

A small macOS menu bar app that shows how much of your Claude 7-day quota you
have used, how much is left for today if you spread the quota evenly over the days
you work, how much you have used today, and how much of the whole quota is left.

EvenUsage is an independent project, not affiliated with or endorsed by Anthropic.
It was called Alan's Claude Bar before version 0.6.0
([what changes for you](#coming-from-alans-claude-bar)).

```
20% • 13% • 8% • 80%
```

- **First number** (orange): 7-day quota used so far.
- **Second number** (green): left for today, that is, allowed by today minus
  used. It turns red with a minus (`−3%`) when you are over today's allowance.
- **Third number** (light blue): part of the 7-day quota used today, since midnight.
- **Fourth number** (purple): total left, that is, 100% minus the 7-day quota used.
  It is off at first.

To show or hide a number, open the menu and click it under **Show in menu bar**.
With all of them off, the menu bar shows a small equals sign instead.

How much is allowed by today: with the default use days (Monday to Saturday)
each use day adds 100 / 6 ≈ 16.7%. Unused budget carries over: if you use
nothing on Monday, you may use 33% by the end of Tuesday. A rest day may already
use the next use day's share, so Sunday allows Monday's 16.7%. Pick Monday to
Friday instead and each day adds 20%.

Click the numbers to see a usage bar for each limit:

- **Current session**: the 5-hour window.
- **Current week (all models)**: the 7-day window, "7-day used" in the menu bar.
- **Current week (Fable)**: a model with its own weekly limit gets its own bar.
  The bar is there only while your plan has such a limit.

The thin tick on a bar marks how much of the window's time has passed: orange
beyond the tick means you are using it faster than the time goes by. Under the
bar is the time to the reset; hover over it for the exact time.

Below the bars are today's allowance, what is left of it, what you used today and
the total left, a **Use days** picker, **Show in menu bar**, Refresh, and Launch at
login. The menu stays open while you change settings.

## Install

You need macOS 13 or later and [Claude Code](https://claude.com/claude-code),
signed in with a Claude subscription. The app reads your usage with Claude
Code's login.

Paste this in Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/enf-alan/even-usage/main/install.sh | bash
```

It downloads the latest release, puts **EvenUsage.app** in
`/Applications` and starts it. Then open its menu and turn on
**Launch at login**. Run the same line again to update.

### Or: download the DMG

1. Download **EvenUsage.dmg** from the
   [latest release](https://github.com/enf-alan/even-usage/releases/latest).
2. Open it and drag **EvenUsage** to **Applications**.
3. Open it from Applications. The first time, macOS says it can't verify the
   developer, because the app isn't notarized by Apple. Click **Done**, then go to
   **System Settings › Privacy & Security**, scroll down to the message about
   EvenUsage and click **Open Anyway**. You only do this once.

The Terminal installer skips that step because files downloaded with `curl`
aren't flagged by Gatekeeper.

### Coming from Alan's Claude Bar

Run the install line above. It removes the old app and keeps your use days and
your **Show in menu bar** choices. To macOS this is a new app, so:

- Sign in to Claude.ai again, from the menu. Until you do, the app uses your
  Claude Code login.
- Turn on **Launch at login** again.
- **Used today** starts at the first reading, and is right again after midnight.

If you use the DMG, also quit the old app and drag **AlanClaudeBar** from
Applications to the Bin.

### Uninstall

```sh
curl -fsSL https://raw.githubusercontent.com/enf-alan/even-usage/main/install.sh | bash -s -- --uninstall
```

Or quit it from its menu and drag it from Applications to the Bin.

## Sign in to Claude.ai (recommended)

Open the menu and choose **Sign in to Claude.ai…**. A small window shows the
real claude.ai sign-in page; sign in as you do in a browser ("Continue with
email" with the code sent to you always works; Google works too). The window
closes by itself once you are in, and the menu shows
**Account: Claude.ai — your organization**.

Why: without it the app reads usage with Claude Code's login, and Anthropic
rate-limits that per login, shared with Claude Code and the Claude desktop app.
If you use those a lot, the app gets "Rate-limited" and waits (10, 20, 40, up
to 60 minutes). claude.ai's usage page has its own limit.

What is kept: the claude.ai session cookies, only in the app's own WebKit
storage (not Safari's), sent only to claude.ai. **Sign out of Claude.ai**
deletes them. If you have several organizations, pick one under
**Organization**.

Without signing in, the app uses your Claude Code login, with no setup.

## How the allowance is counted

```
window start = 7-day reset time − 7 days
N            = number of use days picked
started      = calendar days from the window start's day through today
               that are use days (today counts as soon as it begins)
               + 1 if today is a rest day (it may use the next use day's share)
allowance    = min(100%, started × 100% / N)
```

## How "used today" is counted

Anthropic only gives the running 7-day total, so the app subtracts the last
reading before midnight from the current one. Hover over **Used today** in the
menu to see which reading that is.

- If the Mac was asleep or the app was closed over midnight, the last reading
  before that is used, so usage from elsewhere in between counts as today's.
- When the 7-day quota resets during the day, what you used before the reset
  still counts.
- On the first day, and after switching account or organization, it counts from
  the first reading instead of midnight.

## How it gets the data

Every 5 minutes (and on wake from sleep, if a check is due) the app reads the
7-day and 5-hour usage, and the weekly limits of single models, from:

- **claude.ai**, when signed in: `GET https://claude.ai/api/organizations/{org}/usage`
  with the session from the sign-in window; or else
- **Claude Code's login**: it reads the OAuth token from the macOS Keychain with
  `/usr/bin/security find-generic-password -s "Claude Code-credentials" -w` and
  calls `GET https://api.anthropic.com/api/oauth/usage`. The token is read fresh
  each time, kept only in memory, and never refreshed by this app (a refresh would
  rotate Claude Code's refresh token and sign it out).

On HTTP 429 the app backs off (10, 20, 40, then 60 minutes) and keeps showing
the last numbers. The last good answer is saved, so the numbers show at once
after a restart.

**Note:** neither endpoint is a documented Anthropic API. They may change or
stop working at any time.

## Build from source

Needs Swift 6 (Xcode, or just the Command Line Tools).

```sh
swift test                              # run the tests
swift run EvenUsage --print             # print the numbers once, in Terminal
scripts/package.sh 0.6.0 --install      # universal app, zip and DMG; install to /Applications
```

To see the menu with other numbers, start the app's binary with
`EVENUSAGE_FAKE_USAGE=/path/to/usage.json`, a file in the shape of the
usage endpoint's answer. `EVENUSAGE_FAKE_429=1` acts as if rate-limited.

Releases are built by GitHub Actions when a `v*` tag is pushed
(`.github/workflows/release.yml`).

The icon is drawn by `scripts/make-icon.swift`:

```sh
swift scripts/make-icon.swift /tmp/AppIcon.iconset && iconutil -c icns /tmp/AppIcon.iconset -o Resources/AppIcon.icns
```

## License

MIT
