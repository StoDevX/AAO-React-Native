# AAO React Native

## Project Overview

All About Olaf is a React Native mobile app for the St. Olaf College community. It provides students, faculty, and staff with access to campus info, dining menus, course catalogs, campus maps, and more.

- **React Native 0.88.2** with **TypeScript**
- **Expo Router 58** for navigation — file-based, with `experiments.typedRoutes` set in `app.config.ts`
- **Zustand 5** for feature state, **Redux Toolkit** for the older shared slices, **React Query 5** for server state
- **Jest** + **React Native Testing Library** for testing
- **Xcode Cloud** for builds and TestFlight submissions
- Monorepo with internal packages in `modules/`

## Commit Messages

No conventional-commit prefixes. Write `Drop the migration planning docs`, not
`chore: drop the migration planning docs`.

Use the imperative mood, capitalised, with no trailing full stop. Most commits
here are subject-only; when a body is warranted, use it to explain why the
change was needed rather than restating the diff.

## Pull Requests

Follow `.github/pull_request_template.md`. `gh pr create --body` skips it, so
write its sections yourself: why, what changes, how you checked, what you did
not check, and before and after screenshots of anything a user can see.

Never imply that something was checked when it was not. "Not checked: Android"
is useful to a reviewer. [`REVIEW.md`](REVIEW.md) says what reviewers look for.

## Code Conventions

- TypeScript for all new code — no `any`
- Functional components with hooks only
- `StyleSheet.create()` for all styles — no inline style objects
- **Naming:** PascalCase components, kebab-case files, camelCase variables/functions, UPPER_SNAKE_CASE constants
- **Imports:** React → React Native → third-party → local. Named imports preferred.
- **No Moment.js** — use `date-fns` or `Day.js` for date/time
- Colors from `@frogpond/colors` — follow existing color system
- oxfmt config in `.oxfmtrc.json` (tabs, single quotes, no semis)
- **Comments:** JSDoc (`/** … */` or `/// `) to annotate a declaration — a function, component, type, prop, or exported constant. Plain `//` for a step or a reason inside a function body.
- Comments say what the code does and why, never what it used to do or what changed

## Architecture & Patterns

- `source/features/` holds each feature's non-route code (e.g., `dining/`, `directory/`, `calendar/`); `app/` route files are the screens themselves
- Barrel exports (`index.ts`) for clean imports
- State: React Query for server state; a Zustand store in the feature's own `store.ts` for state that feature owns, persisted to AsyncStorage through `persist` when it must survive a relaunch; `useState` for component-local. Redux Toolkit holds the older shared slices in `source/redux/parts/` — don't add new state there
- iOS and Android. Android follows Android's conventions (Material 3, system back, top app bars and tabs) over matching the iOS screens; on Android, Metro resolves `@expo/ui/swift-ui` to `source/android-ui/`, a Jetpack Compose version of it
- **Never put a platform file (`.android.tsx`, `.ios.tsx`) in `app/`.** Expo Router bundles every file in `app/` on every platform and chooses the platform file only at runtime, so an Android-only route ships to iOS with everything it imports (once, all of Jetpack Compose's components). Put the platform split under `source/` (`media-tabs.tsx` beside `media-tabs.android.tsx`), where Metro resolves it per platform, and have the route import it
- Email via `sendEmail`, phone via `callPhone` components
- Error logging via Sentry integration
- React Error Boundaries for component error handling

## Mobile Priorities

These patterns are especially important in this codebase:

- **Lists:** Always use `FlatList`, never `ScrollView` for dynamic data. Memoize list items with `React.memo`.
- **Safe areas:** Use `react-native-safe-area-context` — never hardcode status bar padding
- **Touch targets:** Minimum 44x44pt on all interactive elements
- **Accessibility:** Include `accessibilityLabel` and `accessibilityRole` on all interactive elements
- **Offline:** Handle network unavailability gracefully — use cached data as fallback
- **Performance:** Minimize bridge traffic; use `requestIdleCallback()` for heavy work
- **Memory:** Clean up subscriptions/listeners in `useEffect` cleanup functions
- **Platform testing:** Test on iOS — verify platform-specific UI patterns. Android has no emulator in cloud sessions; run the Android workflow from the Actions tab to screenshot every route on an emulator, uploaded as the `android-screenshots` artifact of the run

## Testing

- Jest + React Native Testing Library for component tests
- Build and CI tooling is plain Node, so its tests run on `node:test` and live
  beside their subject: `scripts/<name>.test.mjs` and `plugins/<name>.test.ts`.
  Jest's `testMatch` requires a `__tests__/` segment, so a test sitting beside
  its subject cannot end up under both runners.
- A `plugins/*.test.ts` imports its subject with the extension —
  `./with-alternate-icons.ts` — because Node strips the types and loads the
  result as ESM. For the same reason a plugin importing a type as a value
  breaks at runtime, so type imports there are `import type`.
- The radio transcriber's pytest tests (`scripts/radio/transcribe/`) need a Mac,
  for its `say` voices. Neither `mise run test` nor `agent:pre-commit` runs
  them; the Radio Transcriber workflow does, when that folder changes.
- The Mac radio's tests (`macos/Radio/`) need a Mac too. The Mac Radio
  workflow runs them, when that folder changes.
- Tests live adjacent to source files or in `__tests__/` directories
- Mock native modules and external APIs
- Descriptive test names; group with `describe` blocks
- `beforeEach`/`afterEach` for setup/cleanup
- **XCUITest debugging:** iOS UI tests live in `uitests/` and run as sharded CI jobs. When a test fails, two artifacts are uploaded per shard: `uitest-attachments-{shard}` (screenshots extracted via `xcrun xcresulttool export attachments`) and `uitest-results-{shard}.xcresult` (the full XCResult bundle). Start with the attachments for a quick look; open the `.xcresult` bundle in Xcode (or query via `xcrun xcresulttool get --format json --path uitest-results.xcresult`) for full logs, traces, and per-test activity. Every shard, passing or not, also uploads `uitest-evidence-{shard}`: the runner's busiest processes every five seconds (`runner-cpu.log`) and the simulator's log for the run (`simulator.log.gz`), for a test that ran far slower than usual without failing.
- **UI tests on Linux:** `mise run uitests:x86sim` builds the app with Nix and
  runs the UI tests on one of [x86sim](https://github.com/x86sim/x86sim)'s
  phones, which it starts and stops. Name suites or tests to run only those:
  `mise run uitests:x86sim ModuleMapTests CarletonSmokeTests/testMapOpensASearchedBuilding`.
  Results go to `logs/x86sim/`. It says how to make a phone if there is none,
  and `mise run x86sim <command>` runs any other x86sim command. It needs an
  Intel machine, a Mac by the terms of Apple's license, and several GB of
  free memory.
- **Test history:** CI uploads every Jest, node:test and UI-test run to
  [flakiness.io](https://flakiness.io/frogpond/all-about-olaf) through GitHub
  OIDC. Jest uses `@flakiness/jest`; node:test and the UI tests write their
  reports with `scripts/flakiness-node-test-reporter.mjs` and
  `scripts/write-uitest-flakiness-report.mjs`, and the mise tool
  `npm:flakiness` uploads them. Each UI-test retry is its own attempt, and the
  simulator wait before the tests is reported as `CI/waitForSimulator`. The
  UI tests on Linux report under an environment named `x86sim`, apart from the
  Macs' `iOS Simulator`, with `scripts/write-x86sim-flakiness-report.mjs`. Local
  runs upload nothing. Runtime warnings, `XCTSkip` and `XCTExpectFailure`
  reasons become annotations. XCTest has no tags, so a `/// Tags: live-data`
  comment above a UI-test class or `func test…` tags it; other comments and
  attributes may sit between, but any other line orphans the marker. The
  UI-test planner asks flakiness.io for each test's predicted duration
  (`scripts/fetch-uitest-durations.mjs`), drawn from master's history alone,
  and packs the shards with those, guessing the p90 for a test without one.
  For Linux it takes a test's history there, or else the Macs'.
  The planner's log lists each shard's estimate and each test's, and the PR's
  UI-test report sets each shard's estimate beside what it took and lists the
  tests furthest from theirs.

**Jest cannot see what a view looks like.** The test environment has no layout
pass, no compositor, and no hit testing. A rendered view there is a tree of the
props we passed — sometimes through stand-ins for components that cannot load at
all. So a test asserting a colour, a size, a spacing, a truncation, or a tap
target is asserting our own input, not the result a user gets, and it will keep
passing while the screen is broken on a device. A row once shipped untappable
because its button style hit-tested only drawn content; every test around it
passed.

In Jest, assert what is genuinely decided in JavaScript: pure functions,
reducers, parsers, data shaping, hooks, and **which branch a component chose** —
the empty state versus the error state versus the list. Those are real decisions
with real logic behind them.

Appearance and interaction — tint, spacing, alignment, truncation, hit targets,
menu and sheet presentation, safe-area behaviour — belong in an XCUITest under
`uitests/`, verified against a screenshot someone actually opens.

If something cannot be checked on the simulator, say so. The failure mode is not
a weak test; it is a weak test that makes a broken feature look covered.

Six more kinds of test cost upkeep and catch nothing:

- **A test of a mock.** Asserting that a stub returned what the test told it
  to return checks the test, not the app.
- **A test that needs heavy mocking to run.** When most of a test is stand-ins,
  it checks how the stand-ins fit together. Move the decision into a pure
  function and test that, or leave it to an XCUITest.
- **A test of platform behavior.** What iOS, React Native, Hermes or a library
  does is their concern. Test what this app decides with it.
- **A test that a metric or Sentry call is sent.** Stub `track` and Sentry so
  they stay quiet; never assert on them.
- **A test that restates config.** Checking `app.config.ts` or a plugin's
  settings for the values just written there catches nothing; prebuild and the
  UI tests check the result.
- **A data-flow UI test.** An XCUITest whose point is that feed data reaches
  the screen (a tile is offered, a card shows a field) breaks on data, not on
  the app. Test the decision in Jest and put simulator screenshots on the PR.

**Campus smoke tests are the exception.** `uitests/CampusSmokeTests.swift`
checks that each campus's data reaches its screens, which is a data-flow test,
but it reads committed recordings (`source/features/campus/__fixtures__/`),
never live data, so it breaks only when someone rerecords and the diff shows
what moved.

In Claude Code, the `test-writing-reminder` mod in
`.claude/skills/test-writing-reminder/` refuses each agent's first write to
each test file and lists these kinds; a subagent gets its own reminder, and so
does a path written once absolute and once relative. Send the write again once
the test is none of them.

## Development Commands

pnpm is the package manager. npm and yarn both choke on the `workspace:*`
protocol the modules use.

```bash
mise run lint         # all three below, in parallel
mise run lint:oxlint  # oxlint
mise run lint:shell   # shellcheck on every tracked .sh
mise run lint:actions # zizmor on .github/workflows
mise run format       # oxfmt; run `format:check` to validate instead
mise run test         # every test
mise run test:jest    # Jest: app, source, modules
mise run test:node    # node:test: scripts/, plugins/
mise run tsc          # Type check
APP_VARIANT=aao mise run prebuild   # Generate ios/ from app.config.ts, and install pods
mise run xcodegen     # Generate each Mac app's gitignored .xcodeproj from macos/*/project.yml
```

### App Variants

`APP_VARIANT` names the app a build is, and anything that reads the app's
config needs it: prebuild, Metro (`expo start`), `expo run:ios`,
`bundle:ios`, the size report. It has no default, so a forgotten variant fails
at once instead of building and launching the other app. The `-dev` builds sit
alongside the App Store's on one device. CI sets `aao`; each Xcode Cloud
workflow sets its own in its environment.

| `APP_VARIANT` | Bundle identifier | Home screen | Sentry project |
| --- | --- | --- | --- |
| `aao` | `NFMTHAZVS9.com.drewvolz.stolaf` | All About Olaf | `all-about-olaf` |
| `aao-dev` | `…stolaf.dev` | AAO Dev | `all-about-olaf` |
| `carls` | `com.rives.carls` | CARLS | `carls` |
| `carls-dev` | `com.rives.carls.dev` | CARLS Dev | `carls` |
| `aaa` | `tech.frogpond.allaboutanything` | All About Anything | `all-about-anything` |
| `aaa-dev` | `…allaboutanything.dev` | AAA Dev | `all-about-anything` |

The two All About Olaf variants share the windmill icon, so tell them apart by
name. The CARLS variants build the same code as Carleton's app: `extra.defaultCampus`
opens them on Carleton (`source/lib/app-identity.ts`), the penguin is the
primary icon, and the windmills are its alternates. `com.rives.carls` is the CARLS
app's own identifier, so a release build updates CARLS on the App Store.
All About Anything opens on the campus picker, wears Windmill (Sky), and alone
answers `allaboutanything://`.

```bash
mise run aao:ios [device]     # AAO Dev, prebuilt and run
mise run carls:ios [device]   # CARLS Dev, prebuilt and run
mise run aaa:ios [device]     # AAA Dev, prebuilt and run
```

`ios/` holds one variant at a time; `mise run prebuild` starts it afresh when
`APP_VARIANT` changes. The app's config reaches the JavaScript through Metro,
so a Metro started on its own needs the variant too:
`APP_VARIANT=carls-dev mise run start`.

The URL scheme varies too — two apps claiming one scheme is undefined behaviour.

TestFlight and App Store builds ship `aao` or `carls`, so a TestFlight build
replaces the App Store app as it always has.

**A build to a local device needs nothing beyond `mise run device "<DEVICE
NAME>"`.** It signs as the release team; someone who cannot sets
`APPLE_TEAM_ID` in `mise.local.toml` (see CONTRIBUTING.md). Sending the dev
variant through TestFlight or the App Store is a different matter: that bundle
identifier would need its own App Store Connect record, which this config does
not create.

### Mac Apps

The Mac radio's Xcode project is not committed. `mise run xcodegen` writes
`macos/Radio/Radio.xcodeproj` from `macos/Radio/project.yml`; change targets,
files and build settings there, then run the task again. Xcode Cloud runs the
same task from `macos/Radio/ci_scripts/ci_post_clone.sh`.

### App Icons

The app icons are Icon Composer documents in `assets/*.icon`. `ios.icon` in
`app.config.ts` names the variant's primary (`windmill.icon`, or CARLS' penguin),
and `plugins/with-alternate-icons.ts` bundles every other icon as an alternate;
the campus's `appIcons` decides which Customize offers. Each
alternate's file name is the name `react-native-change-icon` switches to.

Old Main (Retro) is the exception: a static app icon set,
`assets/old-main-retro.xcassets/old-main-retro.appiconset`, with a light and a
dark image and no tinted one, since iOS tints it on its own and a rendered
tinted look would cost another 1024px render. `STATIC_ICON_SETS` in the
plugin lists such sets, which it copies into the app's `Images.xcassets`.

Customize's App Icon gallery and the About screen show PNG previews of each icon,
kept in `images/icons/`. Regenerate them after editing an `.icon`:

```bash
mise run icons
```

Each icon gets a light and a dark preview, and the screens follow the app's
appearance. `mise run icons -- --all` also renders the tinted look, to review
a change by eye; the app cannot tell when the home screen is tinted, so those
files are gitignored. Add `--table` to write `images/icons/logos.html`, a
gitignored gallery of every logo, to compare them side by side.

The task needs Xcode, whose Icon Composer renders the previews, and runs them
through oxipng; the Retro set also needs ImageMagick (`brew install imagemagick`). A new `.icon` also needs an entry in `ICON_DOCUMENTS` in
the plugin, in `appIcons` in `images/icons/index.ts`, and in the gallery's
`ICONS` in `source/features/customize/icons.ts`.

The Old Main (Retro) icon's source is an Icon Composer document in
`assets/0-source-icons/old-main-retro.icon`, kept out of the bundle. Its pixel
layers are drawn by `scripts/make-crt-pixels.mjs` from the screen grid in that
file: the cells as `pixels.svg` and `pixels-amber.svg`, and their glow as
quarter-size PNGs rendered from the SVGs in the document's `source/`. Edit the
grid, run `mise run crt-pixels`, then `mise run icons`.

`mise run icons` makes the previews with ictool but the app icon set with
ImageMagick, stacking the document's layers itself. ictool bakes a rounded mask
and a lit rim into its render, iOS draws its own over any app icon, and the dark
one's rim then glows, so the set is a plain full-bleed square. It is converted
to sRGB, 8 bits and no alpha: actool stores a second, 16-bit copy beside every
Display P3 image, and the app icon sets want no alpha. The drawing is Display P3
throughout (the palette holds P3 components, icon.json reads untagged SVG colors
as P3, and the glow PNGs are tagged with the profile, not converted to it), so
only the set's images lose the wider gamut. The stack ignores the document's
translucency and glass, which it matches to within a few percent. A change to
the document's layer order or fill needs the same change in `retroSetImages`.

Every `.icon` costs about 2.3 MiB of each iPhone's download, as actool stores a
flat 1024px render per appearance without loss, and a layer's own images come
on top. A static app icon set costs one render per image it lists. Keep both
down:

- Grain and noise make every render bigger; the Retro icon's backgrounds were
  1.8 MB each until a blur took the grain out.
- A soft layer can be a quarter-size PNG scaled up 4x in icon.json's
  `position`, at no visible cost.
- Icon Composer ignores SVG filters without a word, so a blur or glow stays a
  raster layer.

### Images the app fetches

Contact, building, webcam, news-source and radio-station pictures are not in
the app bundle. The app asks ccc-server for `/v1/images/<group>/<name>.webp`,
which proxies GitHub Pages; `bundle-data` publishes `images/<group>/*.webp` to
`docs/img/<group>/`. The map pin and the radio's record (`images/streaming/vinyl.png`)
stay bundled: both are always drawn, so neither gets a failure state. The
groups are listed in `images/groups.json`.

Keep an original in `images/<group>/source/`, run `mise run images` to write
its WebP beside it, and commit both; the run also removes a WebP whose
original is gone, and a test fails on one that is left. The data names an image by its file name
without the extension (`image: cage`), and `scripts/bundle-images.test.mjs`
fails when a name has no WebP; `source/lib/__tests__/published-images.test.ts`
does the same for the names written in code (radio logos, news sources).

Address images through `remoteImage` in `source/lib/remote-images.ts`, at
render time, since the server is a setting that loads after launch: keep a
name in the data, never a URL in a module-level constant. A device keeps a
fetched image and shows it offline without asking again, so publish a changed
picture under a new name and point the data at it. Draw a fetched picture with
`useImageFailure`, so one that cannot load leaves its row out instead of an
empty frame.

### Nix Builds

`nix build .#ios.simulator-app` builds the simulator app on x86_64 Linux. The
Nix workflow (`.github/workflows/nix.yml`) runs it on GitHub's runners, pulling
finished parts from a private cache:

| Run | Pulls | Pushes |
| --- | --- | --- |
| Push to `master`, or started by hand there | yes | yes |
| Pull request from a branch here, or started by hand on one | yes | no |
| Pull request from a fork | skipped | |

When a change can reach the UI tests, the workflow also runs them on that app
with x86sim, on four of GitHub's Linux runners, and runs a failed test again. On
a pull request their verdict decides the `UITest Conclusion` check. When there is
none, because something other than a test went wrong, the Macs build the app and
run the tests instead, as they always do on `master`. So a fault that only a Mac
finds, such as a build that fails in Xcode, shows after the merge.

A shard that fails uploads its logs and screenshots as
`linux-uitest-results-{shard}`. Each runner mounts iOS from a private package
that `IOS` in the workflow names, and a phone that has already started once. A
daily job in `hawkrives/nix-config` publishes both for the iOS and x86sim that
`master` names, so to move to another of either, change it here and merge. Until
that job has run, each runner makes its own phone for a new x86sim, which takes
two minutes more. A new iOS has no package until then, so the Linux UI tests
cannot start. The Macs do not step in for a change to `nix.yml` alone, so
`UITest Conclusion` passes with nothing tested: once the job has run, start the
Nix workflow by hand on `master` to test the new iOS.

Its push step says how much the run built; `Built 0 paths` means everything
came from the cache. It also copies into the bucket whatever the run fetched
from the cache machine's own store, which is slower to download from. Refilling
the cache by hand is for whoever runs it.

It is not a required check, because the cache can be offline; the job then fails
before the build, when it joins the private network or checks the caches.

**The toolchain holds Apple's SDK, so never put it, a Nix store path that
contains it, or the simulator's iOS in an artifact or in GitHub's cache.** The
app and its tests may go in one, without their debug symbols, which hold a file
of the SDK. Logs are public too: keep
the cache's names and addresses in secrets, which GitHub masks.

### DebugSwift

A Debug build carries [DebugSwift](https://github.com/DebugSwift/DebugSwift)'s
network log, view inspector and the rest, switched off: Developer → Enable
DebugSwift sets it up, and every launch after until it is switched off again.
Off means its `setup()` never runs, so nothing is swizzled or captured. Its
instrumentation cannot be undone, so switching it off takes effect at the next
launch. Its floating button has a switch of its own. It stays away under
`--uitesting` and `--chaos`, whose runs are Debug builds too.

JavaScript reaches it through `modules/debug-tools`. That module is a pod, and
a pod cannot import a Swift package linked into the app target alone, so it
holds hooks that AppDelegate fills in under `#if DEBUG`, and keeps the switch
in `UserDefaults`, where launch can read it before JavaScript loads. It also draws the
floating button as the Old Main Retro icon, without the request count:
DebugSwift has no API for either, so it finds the button by its class name,
`FloatBallView`. A DebugSwift update that renames it brings back the stock
button, and nothing worse.

It is a Swift package, added by `plugins/with-debug-swift.ts`. Xcode links a
package product into every configuration, so outside Debug the plugin drops
`DebugSwift.o` from the link with `EXCLUDED_SOURCE_FILE_NAMES` and a script
phase deletes the resource bundle Xcode copies into the app. A Release build
still compiles the package, and contains none of it.

### Custom Symbols

A glyph iOS does not ship, like the Olaf Messenger's castle, is a custom SF
Symbol: a `.symbolset` in `assets/symbols/`, which
`plugins/with-custom-symbols.ts` copies into the asset catalog at prebuild.
Name it in `CUSTOM_SYMBOLS` in `source/features/views.ts`, and `iconImage`
draws it by `assetName` rather than `systemName`.

`mise run trace-symbol -- <image> <name>` traces a logo into one, with
ImageMagick and potrace (`brew install imagemagick potrace`). The image's dark
pixels become the symbol, so a white mark on a dark disc comes out as a disc
with the mark cut out. The Messenger's came from
`https://olafmessenger.com/wp-content/uploads/2021/02/Logo_white-e1713492149523.png`.
The Carletonian's C came from the gray C in
`https://thecarletonian.com/wp-content/uploads/2019/04/carletonianlogo-1.jpg`,
with the wordmark that crosses it painted out and the stroke redrawn there
before tracing.

The template holds `Regular-S`, `Regular-M` and `Regular-L`. Other weights
fall back to Regular, but a missing scale does not: without `Regular-L`, the
home screen's `imageScale('large')` finds no image and draws nothing, with only
a SwiftUI fault in the log to say so. Xcode's asset compiler also accepts a
malformed template without a word, so check a new or edited symbol on the
simulator, or validate it in the SF Symbols app.

### Local Server Discovery

In dev mode (turned on from the long-press menu on Home's notice; it starts off in every build), the Developer → Server URL screen will automatically discover a `ccc-server` Worker running on the same network via mDNS, one server per campus. Discovered servers appear as tappable cells; tapping one fills the URL field.

To use this:
1. Start `ccc-server`'s Worker: `mise run start:with-server` runs it with `wrangler dev` beside Metro, from a `ccc-server` checkout next to this one (set `CCC_SERVER_DIR` for one elsewhere), and advertises one server per campus. Metro keeps the terminal, and Ctrl-C stops both. To run the Worker alone, `mise run dev` in the `ccc-server` repo
2. Run a debug build of the app on a device on the same network
3. Turn dev mode on: long-press the notice at the bottom of Home and choose "Enable dev mode"
4. Open Developer → Server URL — each campus's server appears under Local Servers

The feature uses `react-native-zeroconf` (native pod). If the pod hasn't been linked yet (`mise run prebuild`), discovery is silently skipped — the screen won't crash.

### Data Editor

The Mac data editor (`macos/DataEditor/`) edits `data/` without showing any
YAML: a data set, then its records, then a form. Its submissions are pull
requests from the contributor's GitHub account, through their fork when they
cannot push here.

`data/_datasets.yaml` lists the sets it offers and how each is shown; its
header says what each field means. A set's form is drawn from its schema in
`data/_schemas/`, so every field a form shows needs a `title`, and may take an
`editor` hint for its control (`markdown`, `phone`, `symbol` and so on;
`scripts/data-editor-datasets.test.mjs` lists them). To offer a new set, add an
entry to the catalog and a schema; the editor needs no change unless the set
wants a form of its own, as hours and breaks have.

What a scrape or generator writes is shown but not edited: `readOnly`,
`generated` and `scraped` in the catalog say which. The files that steer a
scrape (`data/_scrapes/bonapp-overrides.yaml`, the bus curation and repairs)
are edited instead, and take effect at the scrape's next run, not in the
editor's preview.

Its UI tests wait with `waitUntilExists`, not `waitForExistence`, which checks
only once a second. Before clicking anything a long form may have scrolled
away, call `reveal`: XCUITest's `isHittable`, and its own scroll to an element
out of sight, each spend 35 to 65 seconds in this app before answering.

### Dining Hours

For campus break schedules, use the [break-hours skill](.agents/skills/validate-break-hours/SKILL.md).

`data/building-hours/1-3-stav.yaml` and `1-1-cage.yaml` are maintained by a
weekly scrape of Bon Appétit's café pages, which opens a pull request when they
fall behind. Edit `data/_scrapes/bonapp-overrides.yaml` rather than those two files —
a hand edit to a `schedule:` block in them is reverted by the next run.

```bash
mise run scrape-dining                   # update the owned files now
node scripts/scrape-bonapp.mjs --check   # report without writing; exits 1 on drift
```

The Lion's Pause, its pizza delivery, the C-Store and every `breakSchedule` are
hand-maintained. Bon Appétit publishes no page for the Pause, and its hours for
The Cave disagree with the college's own — each run reports that disagreement
rather than resolving it.

Bon Appétit's café pages are the better source generally: the Weekly Schedule
table is in the server HTML, and `wp.stolaf.edu/buntrock/eat/` has been wrong
about Stav twice.

### Lion's Pantry Hours

`data/building-hours/7-5-lions-pantry.yaml` is edited by hand from one line on
the Taylor Center's pantry page, under its "Pantry PROCESS" heading. A daily
workflow reads that line with `htmlq` and compares it with the copy in
`scripts/lions-pantry-hours.txt`, opening an issue when it changes or goes
missing.

```bash
mise run watch-lions-pantry               # exits 1 on a change or a missing line
scripts/watch-lions-pantry.sh --update    # accept the page's current line
```

After editing the YAML to match a change, run `--update` and commit the
snapshot with it. A failed fetch exits 2 and does not open an issue.

### Student Wages

`data/student-wages.yaml` holds the hourly rate for each pay code (ST1–3,
NST1–3, OSA1–3). A monthly scrape of St. Olaf's compensation page, through the
WordPress REST API, opens a pull request when it falls behind; merging
publishes the new rates to the app with no release.

```bash
mise run scrape-student-wages                    # update the file now
node scripts/scrape-student-wages.mjs --check    # report without writing; exits 1 on drift
```

A page that drops, repeats or adds a pay code fails the run and writes
nothing. A new code needs a change to `JobCode` in
`source/features/sis/student-work/posting.ts` first. Jest and the UI tests
read `FIXED_WAGES`, not the data file, so a rate change never breaks them.

### KSTO Schedule

`data/ksto-schedule.yaml` holds KSTO's weekly shows, scraped from the station's
Now Playing post (`https://www.kstoradio.org/2023/03/17/4243/`). That post is
the only schedule KSTO publishes as data: its schedule page is an image, and
the Google Calendar ccc-server used to read stopped at spring 2019. A weekly
scrape opens a pull request when the file falls behind; merging publishes
`ksto-schedule.json`, which ccc-server serves as the `ksto-schedule` calendar.

```bash
mise run scrape-ksto-schedule                   # update the file now
node scripts/scrape-ksto-schedule.mjs --check   # report without writing; exits 1 on drift
```

The post keeps its schedule in a script, which the scrape parses but never
runs. A post the parser does not recognise fails the run and writes nothing.
Times are Central: the post's own script reads the visitor's clock, so it
shows the wrong hour outside Minnesota. `updated` is when KSTO last edited the
post, which tells a schedule left over from an earlier term apart.

When KSTO publishes a term's schedule somewhere else first (fall 2026's was an
image on Instagram), write it into the file by hand, with `updated` the day it
came out. The scrape leaves a file dated after the post alone, listing how the
two differ, and takes over again once KSTO edits the post.

### Feature Switches

`data/features.yaml` turns a feature on or off in App Store builds without a
release. Today it holds one switch per radio station, which follows each
station's agreement to be played in the app, and one for the radio's live
captions. Every app reads the same file, from St. Olaf's server
(`/v1/features`, a redirect to Pages).

A station is on only when the file says `enabled: true`. Until a fetch
succeeds, or for a station the file leaves out, it is off; a failed fetch keeps
the last answer. Debug builds and prerelease versions (`-alpha`, `-beta`,
`-rc`, `-pre`) ignore the file and show every station, so a switch can only be
seen working in a build that follows it. Dev mode does not override a switch,
though it does show the Now Playing bar.

Play and resume fetch the file afresh; otherwise it is fetched when the app
comes back after an hour. Pages caches it for ten minutes, so a merged change
takes that long to reach phones. `source/lib/feature-switches.ts` fetches it,
and a feature reads its own key (the radio's is `station-flags.ts`, its
captions' `captions/captions-switch.ts`).

To see a switch work on a simulator, without a Release build:

1. `mise run bundle-data`, then serve `docs/` with caching off:
   `npx --yes http-server@14.1.1 docs -p 8611 -c-1`. Without `-c-1` iOS
   caches the file and a change never arrives.
2. In ccc-server: `PAGES_ORIGIN_OVERRIDE=http://127.0.0.1:8611/ mise run dev`.
3. `APP_VARIANT=aao-dev mise run start -- --port 8121`.
4. Launch the Debug app on a production bundle, which follows the switches:
   `xcrun simctl launch <udid> NFMTHAZVS9.com.drewvolz.stolaf.dev -RCT_jsLocation localhost:8121 -RCT_enableDev NO`.
   The Debug app asks Metro for a dev bundle itself; `-RCT_enableDev NO` is
   what stops it. LogBox's "Open debugger" toast means it did not work.
5. Turn dev mode on, pick the local server under Developer → Server URL, save,
   and turn dev mode off again.
6. Edit `data/features.yaml`, run `mise run bundle-data`, and press Play in
   the player to fetch it. A relaunch keeps the last answer for an hour, and
   with every station off there is no Play to press until dev mode brings the
   bar back.

A commit runs `bundle-data` against the committed files, so an uncommitted
switch has to be bundled again afterwards.

### Siri and Spotlight

`modules/campus-answers` answers "Is Stav open?", "What's SGA?" and "When's the
next bus to Target?" with the app closed. iOS starts the process in the
background for an App Intent and no JavaScript runs, so everything an answer
needs is Swift:

- `ios/Engine` fetches the hours, dictionary and bus feeds, keeps the last copy
  of each, and writes the answers. It builds without React Native; test it with
  `mise run test:swift`. It is plain Foundation, so the Check workflow's Swift
  job runs the same tests on Linux.
- `ios/AppTarget` holds the App Intents, their entities and the Spotlight
  index. `plugins/with-app-intents.ts` compiles it into the app target, since
  the app's intent metadata leaves out a CocoaPods static library's.
- `source/features/campus-answers/sync.ts` tells Swift which campus the app is
  for and where its feeds are.

`uitests/CampusAnswersIntentTests.swift` asks through iOS, of a closed app:
it defines a word, opens a place, and finds a place in Spotlight.
`uitests/AGENTS.md` says what that needs.

The rules for whether a place is open are therefore written twice.
`__fixtures__/hours-parity.json` holds answers both must give, and Jest and the
Swift tests each check it. When you change
`source/features/building-hours/lib`, change `ios/Engine/PlaceHours.swift` too.

**Never index what goes out of date.** Siri AI can answer straight from the
Spotlight index, so an entity holds only what stays true of it. Hours and bus
times come from the intents, which look them up when asked.

Conforming to `ToolIntent` offers an intent to Siri AI. It needs Xcode 27.3 or
later, though the app still runs on iOS 27.0: `@AppIntent(.tool)` would require
27.3 of the app, so `CampusIntents.swift` conforms in an extension instead.
While Apple's Siri AI Developer Preview lasts, tools work only in a development
build on a device or an internal TestFlight build, on iOS 27.3 with Apple
Intelligence; everyone else gets the App Shortcuts. Siri needs the app's name in
the question unless the app is in front, so `spokenNames` in `app.config.ts`
lets the campus stand in for it: "Is Stav open at St. Olaf?". A `-dev` build
answers only to its own name.

### UI Test Fixtures

A UI test class can name a campus: `override class var campus: Campus? { .carleton }`,
with a `/// Tags: campus:edu.carleton` marker. The app then answers every
request made through `apiFetch` (both campus servers, the papers' own sites
and the calendars) from `source/features/campus/__fixtures__/<campus id>/`, one
file per request, and a request with no recording fails naming the fix. A few
features fetch around `apiFetch` (the directory search, login, balances,
StoPrint, the course catalog), so a smoke test on one of them reads live data
until it moves onto `apiFetch`. Rerecord a campus with a
simulator booted and Metro running:

```bash
mise run update-campus-fixtures edu.carleton
```

It writes nothing if a test fails, and refuses a response over 200 KB unless
run with `--allow-large`. What it writes differs from what the servers sent in
four ways, all in `scripts/campus-fixtures.mjs`:

- **Calendar dates move back.** The feeds answer from the day they are asked,
  so the recorder moves a campus's events back by whole weeks until the first
  day from the recording on with events, on the frozen day's weekday, is the
  UI tests' frozen day (`UITEST_FROZEN_DATE`). Whole weeks keep each event on
  its own weekday.
- **The St. Olaf calendar's dates are `{date}` in its keys**, since its window
  comes from the day's date, and the recorder fetches any page of it the run
  ended before asking for.
- **The St. Olaf calendar and Presence keep only the fields their parsers
  read** (`TRIMS`). A parser that starts reading a field adds it there.
  ccc-server's calendars come already shaped by the server and are kept whole.
- **Every email address is `person@example.com`.** The feeds name people in
  their event text.

A recording run checks each screen against live data, where a value a test
expects may have moved on: that check skips, naming the value, and the recorder
still writes. Take each skipped value from the new files into the subclass's
`expected`, then run the campus's tests once more without recording.

The deep UI tests run on Wiki Monkeys, whose fixtures are hand-written YAML;
`uitests/AGENTS.md` says how to add one. A few are worth knowing about.

The map's UI tests run on Wiki Monkeys, whose map is a fixture
(`source/features/campus/__fixtures__/example.college/GET-map-geojson.yaml`):
St. Olaf's layout, moved to the valley and renamed, so a data publish cannot
move what they measure. A moved footprint or label point can change what a
tap hits, so rerun the map UI tests after editing it.

The News UI tests read The Valley Echo, Wiki Monkeys' paper, a small
WordPress site written as fixtures (`GET-echo.college.example-*.yaml` beside
the map). It holds what the tests open: two pages of issues (2026 on the
first, 2025 on the second), the newest issue and the special edition before
it, Variety and its Comic, Horoscopes and Photo columns, and each Variety
story on its own. `source/features/newspaper/__tests__/valley-echo-fixture.test.ts`
says what has to stay true of it for those tests to mean anything.

### Chaos Runs

`mise run chaos` drives the app at random on a booted simulator while it breaks
network requests, and stops at the first crash, fatal error, unhandled
rejection, error screen or hang. [`uitests/Chaos/README.md`](uitests/Chaos/README.md)
covers reading a finding, replaying a run, what the engine can't do, how it
works, and how to extend it.

```bash
mise run chaos:8081 --seed 1234 --duration 10m
mise run chaos:8081 --replay logs/chaos/1234
mise run chaos:bundled --seed 1234
```

`chaos:8081` runs against the Metro on port 8081; `chaos:bundled` embeds the
JavaScript in the build instead, so it needs no Metro. For another port, run
`chaos` with `TEST_RUNNER_AAO_JS_LOCATION=localhost:8091` in the environment --
`xcodebuild` passes the test only `TEST_RUNNER_`-prefixed variables, so a bare
`AAO_JS_LOCATION` never arrives. Every task hands its arguments to
`scripts/chaos.mjs`: `--simulator <name>` or `--udid <udid>` picks one of
several booted simulators. Whichever Metro, the run refuses one serving another
checkout. The run exits 0 when it found nothing, 1 when
it found something, and 2 when it never started. Its evidence lands in
`logs/chaos/<seed>/`, which a second run of the same seed won't replace
without `--overwrite`.

A chaos launch passes `--chaos`, not `--uitesting`. Under it the app never
leaves itself, never signs in, and sends nothing to Sentry. Its modules are
imported first in `app/_layout.tsx`, so `fetch` is wrapped before anything
fetches, and they do nothing without the flag. Run `mise run chaos-routes`
after adding a route.

### Releases

Versions come from Changesets. A change that belongs in the release notes adds
a file with `mise run changeset` (a plain markdown file in `.changeset/`:
`"all-about-anything": patch|minor|major` in the frontmatter, the note below it).
The Release workflow turns those into a "Version Packages" pull request, and a
`prerelease:alpha|beta|rc|none` label on it picks the channel. Do not edit
`version` in `package.json` or add to `CHANGELOG.md` by hand. The logic is in
`scripts/release.mjs`; see CONTRIBUTING.md for the full flow.

## Agent Workflow

**Session startup:** Always run `mise run agent:setup` at the start of every session. This installs dependencies and bundles data files.

**Before committing:** Always run `mise run agent:pre-commit` before committing any changes. This formats code with oxfmt, runs oxlint, shellcheck and zizmor, checks TypeScript types, runs every test (the Claude Code mod's too, where hooks are allowed), and checks that every module's `@frogpond` dependencies and the lockfile match its package.json. Do not commit if any step fails.

**Dependency upgrades:** Whenever you upgrade a dependency whose version is mentioned in this file (e.g., React Native, Expo Router, Zustand, React Query), update the version reference here as part of the same change. Stale version references in this file mislead future sessions about the project's current state. After any change to `pnpm-lock.yaml`, `mise.lock` or `ios_scripts/Package.resolved`, also run `mise run update-nix` and commit what it changes. It needs Nix; without it, say in the pull request that it still has to be run. The Nix workflow's build fails if one of the app's own hashes is out of date, but it does not notice those of the developer tools, and is not a required check. On Renovate's branches the Renovate Nix workflow (`.github/workflows/renovate-nix.yml`) does this by itself.

**Xcode upgrades:** `mise run add-xcode <version>` adds an Xcode for the Nix build to `nix/xcode.json`. Try it with `nix build '.#ios-with-xcode."<version>".simulator-app'`, then make it the `default` there. CI names its own Xcode, as `xcode_version` in `.github/workflows/`, so move the two together.

## Superpowers Skills Framework

This project relies on the [Superpowers](https://github.com/obra/superpowers)
skills framework, provided by the `superpowers` agent plugin.

**If the skill listing at session start does not include `using-superpowers`,
`brainstorming`, `test-driven-development`, and the rest of the Superpowers
skills below, the plugin is not installed or not enabled on this machine. Warn
the user before proceeding.**

Brainstorming's visual companion runs its server with `node` from the skill's
own folder, where mise sets no version, so it dies within five seconds ("No
version is set for shim: node"). Start it under this repo's Node instead:

```bash
mise exec -- bash <skill-dir>/scripts/start-server.sh --project-dir "$PWD" --open
```
