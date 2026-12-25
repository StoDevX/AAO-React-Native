# Reviewing a Pull Request

How to review a pull request here, for people and for agents. `AGENTS.md` has
the project's conventions and the reasons behind them; this says what to look
at, and in what order.

Read the description before the diff. If steps 1 or 2 turn up a gap, say so
first: there is little point polishing code whose effect nobody has seen.

## 1. Was it checked?

- **"How I checked" shows evidence.** What was run or done, where, and what was
  seen. "Tests pass" alone does not show that the change does what it says.
- **The evidence fits the change:**

| Change | What counts |
| --- | --- |
| Appearance or interaction | The app on a simulator or device, with screenshots. Jest has no layout pass, so it cannot show this |
| Logic: parsing, dates, reducers, hooks | A test that failed before the change |
| Native code, `plugins/`, `patches/`, dependencies | A build made after `mise run prebuild`, launched |
| `data/` | `mise run validate-data`, and the source of the facts |
| Workflows and scripts | The script or workflow run, with its output |

- **"Not checked" is honest.** A gap that is named is fine. One the description
  hides, and you find, is not.
- **It is current.** If commits landed after the check, ask what changed.

## 2. Can you see it?

Anything a user can see needs before and after screenshots: same device, same
screen, same state. Look at them yourself, and look for the states the change
touches: loading, empty, error, dark mode, large text, and each campus that has
the screen. A change to shared UI needs Android as well as iOS.

## 3. Does it do what it says, and only that?

Flag changes the description does not mention. Unrelated cleanup belongs in its
own pull request.

## 4. Risks particular to this app

- **Released apps read what we publish.** Merging to `data/` publishes it to
  phones with no release. An older version still reads the same file, so a
  removed or retyped field can break it. Add fields; do not repurpose them.
- **State saved on phones.** A change to the shape of a persisted store needs a
  new `version` and a `migrate` that copes with what older versions wrote. The
  Redux ones are in `source/redux/migrations.ts`. Query results are saved too.
- **Every campus.** A feature works for St. Olaf, Carleton and Wiki Monkeys, or
  is gated with `requiresSection`. A query for one campus's data has the campus
  in its key, or one campus shows another's.
- **Which app is being built.** `APP_VARIANT` picks the bundle identifier, icon
  and Sentry project. A release build of `carls` or `aao` replaces an app in
  the App Store.
- **Platform files in `app/`.** `.ios.tsx` and `.android.tsx` belong under
  `source/`. In `app/`, both ship to both platforms.
- **Times.** Campus data is in campus time, and the app prints it in the
  phone's zone. Check hours that cross midnight, and a phone outside Central.
- **Logins and privacy.** College logins stay in the keychain. Telemetry carries
  no names and nothing a person typed; only a problem report they choose to
  send does. A new telemetry event goes in
  `source/features/telemetry/catalog.ts`, whose types keep free text out.
- **Offline and failing servers.** Cached data stays on screen, an error can be
  retried, and an empty list does not look like an error.
- **Accessibility.** Controls have a label and a role, and a 44 pt target.
- **Patched dependencies.** Upgrading a package in `patches/` needs its patch
  checked: still needed, and still applied.
- **Scraped and generated files.** `AGENTS.md` names the data files a scrape
  owns. A hand edit there is undone by the next run.
- **CI.** macOS runners are few, so a new UI test has to name the defect it
  would catch (`uitests/AGENTS.md`). A change to a gate or check should be
  shown failing on a bad example as well as passing.

## 5. Tests and code

For each new test, ask **what defect would fail it?** If the answer is a mock, a
prop the test passed in, or how something looks, it should go. `AGENTS.md` lists
the kinds this project does not want. Then look for the opposite: logic with no
test at all.

Leave formatting, lint and types to CI.

## Writing the review

- Start with what blocks the merge. Label the rest as optional.
- For each point: the file and line, what goes wrong, and for whom. Suggest a
  fix if you have one.
- Say what you ran and what you only read. If you are unsure, say so.
- If you find nothing, say that. Do not invent points to fill a review.
