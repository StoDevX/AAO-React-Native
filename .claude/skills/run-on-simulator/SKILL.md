---
name: run-on-simulator
description: Use when you need to look at the app itself on a simulator - checking a change by eye, screenshotting a screen, or reproducing something by hand, rather than running the XCUITests or building to a phone
---

# Run the App on a Simulator

For seeing a change with your own eyes. To *assert* something about a screen,
write an XCUITest instead — see `run-uitests`. For a physical iPhone, see
`build-to-device`.

## You can touch, with `axe`

`simctl` reads the framebuffer and launches apps. It has no tap, no swipe and
no typing. **`axe` has all three**, and it is already installed:

```bash
axe describe-ui --udid "$UDID"          # the accessibility tree, with frames
axe tap --label "Hours" --tap-style physical --udid "$UDID"
axe tap -x 201 -y 234 --tap-style physical --udid "$UDID"
axe type "shirt" --udid "$UDID"
axe swipe --start-x 200 --start-y 600 --end-x 200 --end-y 200 --udid "$UDID"
axe screenshot --udid "$UDID" --output /tmp/shot.png
```

It comes from `mise.toml` like every other tool here, so `mise run agent:setup`
installs it and `mise x -- axe …` finds it. It drives CoreSimulator's HID
interface directly, so no GUI is involved and nothing needs to be in the
foreground.

Coordinates from `describe-ui` are **points**, and so are `axe tap`'s. A
`simctl io screenshot` is in pixels — divide by the scale (3 on the Pro
phones) before you tap what you saw.

### Always pass `--tap-style physical`

The default is `automatic`, which uses `FBSimulator tapAt` for anything that
is not a switch. That **silently fails on SpringBoard's own alerts** — it
reports `✓ Tap … completed successfully` and the sheet stays exactly where it
was. `physical` posts a real touch down/up and works everywhere, so there is
no reason to use anything else.

### `--label` is an exact match, including invisible characters

iOS writes times with U+202F NARROW NO-BREAK SPACE, so the row that reads
`The Pause Kitchen, Open until 3 PM` on screen has the label
`The Pause Kitchen, Open until 3\u202fPM`. The two are indistinguishable in a
terminal, and a `--label` typed with an ordinary space matches nothing:

```
Warning: No accessibility element matched --label '...'. No tap performed.
```

Dump the tree through `repr`, which prints the escape rather than a space you
cannot see, then tap the frame's centre by coordinate:

```bash
axe describe-ui --udid "$UDID" | python3 -c '
import json, sys
def walk(n):
    lbl = n.get("AXLabel") or n.get("title")
    if lbl and lbl.strip(): print(repr(lbl), n.get("frame"))
    for c in n.get("children") or []: walk(c)
for n in json.load(sys.stdin): walk(n)
'
```

### What still belongs in an XCUITest

`axe` reaches any screen, so how deep a screen sits is no reason to reach for
`run-uitests`. Choose by what you are doing:

| | |
| --- | --- |
| Looking at a screen once, by eye | `axe` |
| Reproducing something by hand | `axe` |
| Asserting a screen is correct, repeatably, in CI | `run-uitests` |

## Whose Metro are you talking to?

Agents work in `.claude/worktrees/`, and every worktree is a whole checkout of
this repo. Several can be live at once, each with its own Metro. **The
simulator does not know or care which checkout served its bundle**, so a
screenshot of the wrong one looks exactly like a screenshot of yours.

Never assume port 8081. Take a free port, and prove the server on it is yours:

```bash
PORT=8097   # anything free; 8081 is just the default, not your reservation
APP_VARIANT=aao npx expo start --port "$PORT" > /tmp/metro-$PORT.log 2>&1 &

until curl -sf "http://localhost:$PORT/status" | grep -q running; do
  kill -0 $! 2>/dev/null || { cat /tmp/metro-$PORT.log; break; }   # Metro died: read why
  sleep 1
done

# Metro names the checkout it serves in a header. This must print YOUR worktree
# path, URL-encoded: a space reads %20.
curl -s -D - -o /dev/null "http://localhost:$PORT/status" |
  grep -i '^x-react-native-project-root:'
```

### Surveying what is already running

Before taking a port, see who holds what. Ask each node server for the same
header:

```bash
for port in $(lsof -nP -iTCP -sTCP:LISTEN 2>/dev/null |
              awk '$1 ~ /node/ {print $9}' | sed 's/.*://' | sort -un); do
  root=$(curl -s -D - -o /dev/null --max-time 5 "http://localhost:$port/status" |
         tr -d '\r' | grep -i '^x-react-native-project-root:' | cut -d' ' -f2-)
  [ -n "$root" ] && echo "$port  $root"
done
```

```
8081  .../worktrees/bridge-cse_01RdHW3MttwTt1zeg1qDuF7P
8090  .../worktrees/bridge-cse_01Dxj64qXvkXvaaF73QskPYZ
8097  .../worktrees/bridge-cse_017UtKLo1TKiCxZE5t8uWLL4
```

A line whose path is not your worktree is someone else's server. Leave it
alone.

**Ask the port, not the process.** `lsof -p <metro-pid>` gives a wrong answer
about which ports it holds: node inherits descriptors, so every Metro on the
machine reports every other Metro's port — and a pile of unrelated system
listeners besides.

### Picking a port that will not collide

Derive it from the worktree so two agents cannot land on the same number by
chance, and so the number is the same every time you come back to this branch:

```bash
PORT=$(( 8100 + $(basename "$(git rev-parse --show-toplevel)" | cksum |
                  cut -d' ' -f1) % 400 ))
until ! lsof -nP -iTCP:$PORT -sTCP:LISTEN >/dev/null 2>&1; do PORT=$((PORT+1)); done
```

Deliberately above 8081 and 8090, which are where the default and the
first-collision retry land.

### The build has to agree with the port

A Debug build resolves Metro at launch, so the port has to reach it — starting
a server is only half the job:

| How you launch | How the port gets in |
| --- | --- |
| `simctl launch <UDID> <bundle id> -RCT_jsLocation localhost:$PORT` | a launch argument React Native reads before it guesses 8081 — **the one to use** |
| `npx expo run:ios --port $PORT` | baked in at build time; the log then reads `Waiting on http://localhost:$PORT` |
| XCUITest | `TEST_RUNNER_AAO_JS_LOCATION=localhost:$PORT` on the `xcodebuild test` command; `UITestCase` turns it into `-RCT_jsLocation` |

`RCT_METRO_PORT` is only the compile-time default the guess falls back to; a
launch argument overrides it at run time, and `--reset-state` does not clear
it. `run-uitests` has the details and the embed-the-bundle alternative.

If the app comes up on a red `No script URL provided` screen, or shows a screen
that does not match your edits, suspect the port before you suspect your code.

### Shutting down without collateral damage

**Never `pkill -f "expo start"` or `killall node`.** That kills every agent's
server, including ones mid-build. Kill the one you own, by port:

```bash
kill "$(lsof -nP -iTCP:$PORT -sTCP:LISTEN -t)"
```

Same discipline for simulators: `xcrun simctl shutdown <your UDID>`, never
`shutdown all`.

Give the device the same treatment — `xcrun simctl list devices booted` may
show three, none of them yours. Make one named for the branch and pin every
command to its UDID:

```bash
UDID=$(xcrun simctl create "aao-<branch>" \
  com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro \
  com.apple.CoreSimulator.SimRuntime.iOS-26-5)
```

This is not hypothetical tidiness. A branch once spent an hour reading
screenshots of another worktree's build, concluded its own rewrite was working,
and reported a rendering verdict that was about someone else's code entirely.
The screenshots were real; the attribution was not.

## The whole thing, headless

```bash
# 1. Build and install. Slow the first time (30+ min), incremental after.
mise run ios          # expect it to fail at the last step; see below

# 2. Boot a simulator.
xcrun simctl list devices available | grep iPhone
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b

# 3. Serve the JavaScript, and wait until it answers. Check the port is yours
#    first — see "Whose Metro are you talking to?" above.
APP_VARIANT=aao npx expo start --port "$PORT" > /tmp/metro-$PORT.log 2>&1 &
until curl -sf http://localhost:$PORT/status | grep -q running; do
  kill -0 $! 2>/dev/null || { cat /tmp/metro-$PORT.log; exit 1; }
  sleep 1
done

# 4. Launch it pointed at Metro. No confirmation sheet, no deep link needed.
xcrun simctl launch "$UDID" NFMTHAZVS9.com.drewvolz.stolaf \
  -RCT_jsLocation "localhost:$PORT"

# 5. Drive it and look.
axe describe-ui --udid "$UDID"
axe tap --label "Hours" --tap-style physical --udid "$UDID"
xcrun simctl io "$UDID" screenshot /tmp/shot.png    # then Read the png
```

No GUI is needed at any point.

## Skip the deep link, and its confirmation sheet

`simctl openurl` with the app's own scheme raises an **"Open in 'All About
Olaf'?"** sheet from SpringBoard on iOS 26 and later. `simctl launch` with
`-RCT_jsLocation` does the same job — points a Debug build at your Metro —
**and raises no sheet at all**, so prefer it and the problem never arises.

When you genuinely need the deep link (testing routing, say), `axe` clears the
sheet in one command:

```bash
axe tap --label "Open" --element-type Button --tap-style physical --udid "$UDID"
```

`--tap-style physical` is not optional here. The sheet belongs to SpringBoard,
and the default tap style does nothing to it while reporting success.

## The steps that mislead

**`mise run ios` fails at the end, after doing the useful work.** It builds,
signs and installs, then tries to raise a simulator GUI and reports:

```
CommandError: Simulator app did not open fast enough.
Try opening Simulator first, then running your app.
```

Ignore it — **the app is installed**. The failure is in raising a window, and
on Xcode 27 no window can be raised the way the tool expects: Apple deleted
`Xcode.app/Contents/Developer/Applications/Simulator.app` and replaced it with
`Xcode.app/Contents/Applications/DeviceHub.app` (bundle id
`com.apple.dt.Devices`). `open -a Simulator` answers `Unable to find
application named 'Simulator'` and always will. Every tool that hardcodes the
old path — Expo, Flutter, Maestro — hits this. You do not need the GUI anyway.

**`simctl launch` without `-RCT_jsLocation` gets you a red screen.** Launching
by bundle id alone starts the app with no idea where Metro is, and it renders
`No script URL provided. Make sure the packager is running…`, which reads like
a broken Metro rather than a missing argument.

**Every time on screen can be an hour off the data.** Building hours are
stored in Chicago time and printed in the device's zone, so a simulator on an
Eastern Mac shows them an hour later. That is intended; see `format-times.ts`.

**LogBox will not show you a warning.** Since React Native 0.80 the toast reads
`Open debugger to view warnings.` and tapping it does nothing — there is no
inspector to open. Warnings, including `Require cycle:`, print in the Metro
log, so `grep` `/tmp/metro-$PORT.log`.

## Bundle identifiers

Every command here that reads the app's config — `expo start`, `expo run:ios`,
prebuild — needs `APP_VARIANT`; app.config.ts has no default.

| `APP_VARIANT` | Bundle id |
| --- | --- |
| `aao` | `NFMTHAZVS9.com.drewvolz.stolaf` |
| `aao-dev` | `NFMTHAZVS9.com.drewvolz.stolaf.dev` |
| `carls` | `com.rives.carls` |
| `carls-dev` | `com.rives.carls.dev` |
| `aaa` | `tech.frogpond.allaboutanything` |
| `aaa-dev` | `tech.frogpond.allaboutanything.dev` |

The URL scheme matches the bundle id, so a dev-variant build wants
`…stolaf.dev://…`. Two builds claiming one scheme is undefined behaviour,
which is why they differ.

## Notes

- **`expo run:ios` does not use `ios/build`.** It writes to
  `~/Library/Developer/Xcode/DerivedData/AllAboutAnything-<hash>/`, so it neither
  reuses nor contends with a UITest build — it pays its own full build the
  first time. Deleting `ios/build` will not reclaim it.
- Metro serves whatever is on disk on the next launch, so **JavaScript changes
  need no rebuild**: edit, then re-run step 4. Only native changes need
  `mise run ios` again.
- Reset to a first-launch state with
  `xcrun simctl uninstall <UDID> <BUNDLE ID>`, or wipe everything with
  `xcrun simctl erase <UDID>` on a shut-down device.
- A screenshot of a booted-but-idle simulator is a real screenshot; unlike a
  sleeping phone, there is no black-screen trap here.
