# TimeLock

**English** · [Français](README.fr.md)

Parental screen-time control for a child's Mac: a **daily quota** plus a **curfew**,
enforced by a full-screen lock that only the **parent code** can lift. Built because
Apple's Screen Time did not lock reliably (see `docs/adr/0001`). Project vocabulary:
`GLOSSARY.md` (the glossary and the ADRs are written in French).

## Architecture

- **Guardian** (`timelockd`) — a **root** LaunchDaemon that a standard account cannot
  kill. It counts active time (the child's session in the foreground + keyboard/mouse
  activity within the last 4 min, via IOKit), enforces the quota and the curfew, checks
  the parent code (salted SHA-256, 5 attempts then a 5-minute lockout), and detects
  restarts it did not see (safe mode).
- **Shield** (`timelock-agent`) — a LaunchAgent in the child's session. Pure interface:
  warnings (10/5 min left) and the full-screen shield screen (shielding window level,
  kiosk mode) where the parent code is entered. **Fail-closed**: if the child kills it,
  the Guardian force-closes their session after ~75 s.
- **Dashboard** (`timelock-menu`) — a LaunchAgent in every graphical session on the Mac:
  a menu bar icon (hourglass + time left) and a settings window. Pure interface too;
  kept separate from the Shield so that the Shield stays minimal.
- **Setup assistant** (`timelock-setup`) — the window the package opens on first
  installation: a drop-down list of the Mac's accounts to choose the supervised child,
  and the parent code. Unprivileged: `timelockctl`, running as root, writes the
  configuration.
- **timelockctl** — the parent's command-line tool.

## Requirements (non-negotiable)

1. The child has their **own standard macOS account** (non-administrator).
2. The parent is the **only administrator** of the Mac, with a strong password.

Optional: turning on FileVault hardens Recovery mode further, but Recovery already
requires an administrator account's password — for a child, that is enough without it.

## Installation

```bash
sudo scripts/install.sh
sudo timelockctl init --weekdays 2h --weekend 3h
```

`init` shows a menu of the Mac's accounts (tagged admin/you) to choose the supervised
child; `--child <account>` passes it directly, and `--assistant` opens the Setup
assistant window instead.

The Shield starts the next time the child logs in; the Dashboard appears in the menu bar
the next time a session is opened (yours as well as theirs).

### On another Mac

```bash
scripts/package.sh            # → dist/TimeLock-<version>.pkg
```

The package is self-contained: universal binaries (Apple Silicon + Intel, macOS 13
minimum), nothing to compile on the target Mac. Copy it there and then, from the
parent's administrator account, **double-click it**. At the end of the installation,
the Setup assistant opens on top of the installer:

- a **drop-down list** of the Mac's accounts (tagged admin/you) to choose the
  supervised child — the first standard account other than yours is preselected, and an
  administrator account triggers a warning;
- the **parent code**, entered twice.

Quotas start at 2:00 on weekdays and 3:00 on weekends, to be adjusted afterwards from
the Dashboard. "Later" finishes the installation without setting anything up: the
assistant reopens with `sudo timelockctl init --assistant`.

Everything from Terminal, with no window:

```bash
sudo installer -pkg TimeLock-<version>.pkg -target /
sudo timelockctl init --weekdays 2h --weekend 3h
```

The package is not signed with a Developer ID certificate: on double-click, Gatekeeper
blocks it if it arrived by AirDrop, email or download (you then have to go through
System Settings → Privacy & Security → "Open Anyway"). The `installer` command above
has no such constraint. Reinstalling a newer package updates TimeLock without touching
the settings or the parent code — and without reopening the assistant.

## Dashboard (menu bar)

<img src="docs/images/dashboard.png" width="405" alt="The Dashboard, shown in French: the menu bar icon with the time left, and the window with today's state, extra time and the daily quotas">

The icon shows the time left today (`∞` while unlocked for the day, ⚠ if the Guardian
is not responding). A click opens the window, readable by everyone — the child included:

- **today's state**: the time left in large type, the state (free, locked and why,
  unlocked) and a gauge of active time — solid for what has been used, hatched for
  extra time;
- **extra time** for the current day: `+ 0:15`, `+ 0:30`, `+ 1:00` in one click or
  another duration in `h:mm`, and cancelling the day's extra time;
- **daily quotas** for the 7 days of the week, in `h:mm` (from `0:00` to `24:00`),
  typed in or in 15-minute steps with the arrows.

Every change asks for the **parent code**, each time it is confirmed; it is never
remembered. A changed quota applies immediately, including for the current day (see
`docs/adr/0002`). Adjusting the quotas or cancelling extra time does not lift a lock
that is in effect.

## Languages

The Shield, the Dashboard and the Setup assistant speak **French, English and
Spanish**. Each one follows the language of the session displaying it (System Settings >
General > Language & Region): the supervised child and the parent may therefore not read
TimeLock in the same language. A session set to another language falls back to the next
one in its list that TimeLock knows, otherwise to English.

So does `timelockctl`: its help, its prompts and its messages follow the language of the
account typing the command — including under `sudo`, where it is that account's language
that counts, not root's. What you type, however, is not translated: commands, options
and keywords (`set-quota`, `--weekdays`, `all`…) are in English in all three languages.

So does the installation package: its welcome and conclusion screens exist in all three
languages (`scripts/pkg/resources/<language>.lproj`), and the macOS installer picks one
according to the language of the parent's session, falling back to English.

To try a language without touching the settings:

```bash
swift run timelock-menu -AppleLanguages '(es)'
swift run timelockctl -AppleLanguages '(es)' help
```

The strings live in `Sources/TimeLockCore/Localization/`: for each language, one file
for the graphical interfaces (`TLStrings` protocol) and one for the command line
(`TLCommandLineStrings` protocol) — a missing string does not compile. Adding a language
means those two files, a case in `TLLanguage` and an `.lproj` folder for the package.
The translated vocabulary is fixed in `GLOSSARY.md`.

## Command line (from your session)

```bash
timelockctl status                       # where things stand today
sudo timelockctl set-quota weekdays 1h30 # quotas: mon…sun | weekdays | weekend | all
sudo timelockctl set-curfew 07:30 20:30  # allowed between these hours, locked otherwise
timelockctl extend 30                    # extra time (asks for the parent code)
timelockctl cancel-extend                # cancel the day's extra time (parent code)
timelockctl unlock-today                 # unlock everything until midnight (parent code)
timelockctl lock-now                     # lock immediately
sudo timelockctl set-code                # change the parent code
```

On the shield screen (in the child's session), you can also type the parent code
directly: 15/30/60 min of extra time or another duration (`h:mm`), unlock for the day,
or a plain unlock.

## Tests

```bash
swift test
```

## Known and accepted limitations

- **Safe mode**: macOS does not load third-party daemons there (a limitation shared by
  the whole market, Qustodio included). Countermeasure: on the next restart, the
  Guardian counts boots via `last reboot`; if it missed one → "suspected bypass", and
  the session stays locked until the parent code is entered.
- Time spent at the login window or asleep does not count; neither does inactivity of
  more than 4 minutes.
- If the child becomes an administrator (or knows your password), everything can be
  bypassed — that is true of any solution.

## Uninstallation

```bash
sudo scripts/uninstall.sh
```

On a Mac installed from the package: `sudo /usr/local/libexec/timelock/uninstall.sh`.
