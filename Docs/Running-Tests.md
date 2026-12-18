# Running the Tests

Purgio has three kinds of tests. All of them run on the iOS Simulator, offline, with no accounts or keys.

| Kind | Target | What it checks | Run it |
|---|---|---|---|
| Unit | `PurgioTests` | Stores, review logic, layout math, translations, preview catalog | Before every pull request |
| Snapshot | `PurgioTests/SnapshotTests` | Every preview state, pixel by pixel, in light and dark | After a UI change |
| UI | `PurgioUITests` | Real flows: onboarding, swiping, undo, the bin, settings, Turkish | After a change to a flow |

---

## Quick reference

Run every command from the repo root.

```sh
Scripts/test.sh                                      # unit tests
Scripts/snapshots.sh record                          # record snapshot references (do this first, once)
Scripts/snapshots.sh verify                          # compare against them
Scripts/snapshots.sh diff                            # open failing snapshots side by side
Scripts/seed-simulator-photos.sh <udid>              # load test photos into a simulator (before UI tests)
Scripts/forbidden-api-check.sh                       # the build's forbidden-API check
Scripts/localization-check.sh                        # the build's localization check
```

Find a simulator's `<udid>` with:

```sh
xcrun simctl list devices available
```

---

## Requirements

- **Xcode with the iOS 27.1 SDK or newer.** The iPhone Duo APIs need it. The scripts use `$DEVELOPER_DIR` if you set it, otherwise `/Applications/Xcode.app`, otherwise `/Applications/Xcode-beta.app`.
- **Simulators.** Install them in Xcode (Settings → Components). The scripts never create one.
  - Unit tests: any iPhone simulator.
  - Snapshot tests: an **iPhone 18 Pro Max**, and optionally an **iPhone Duo** (any simulator whose name starts with "iPhone Duo").
  - UI tests: any iPhone simulator, seeded with the test photos.
- **Python 3**, which macOS already has. The build's localization check uses it to read `Localizable.xcstrings`.

The only package is [swift-snapshot-testing](https://github.com/pointfreeco/swift-snapshot-testing), linked to the test target only. Xcode fetches it the first time you build the tests.

---

## 1. Unit tests

### From the terminal

```sh
Scripts/test.sh
```

It runs `PurgioTests` and skips the snapshot and UI tests. It picks the first installed of the iPhone 17 and the iPhone Duo. To use another simulator, pass an `xcodebuild` destination:

```sh
PURGIO_TEST_DESTINATION='platform=iOS Simulator,name=iPhone 16' Scripts/test.sh
```

Any extra arguments go straight to `xcodebuild`, for example `-only-testing:PurgioTests/StatsStoreTests`.

### From Xcode

1. Select the **Purgio** scheme and a simulator.
2. Open the Test navigator (⌘6).
3. Click ▶︎ next to a folder of **PurgioTests** (Stores, Review, Layout, Localization…), a suite or a single test.

⌘U runs every test in the scheme, snapshots and UI tests included (about 5 minutes), so it's usually quicker to run the folders you need.

**Results:** a green ✓ means passed. Click a red ✗ to see the failed `#expect` at its line. The Report navigator (⌘9) keeps every run, with its log and code coverage.

---

## 2. Snapshot tests

Snapshot tests render every state of the preview catalog (`Purgio/PreviewSupport/`) and compare it with a reference image.

**The references aren't in the repo.** A render depends on the simulator, the iOS version and the machine, so each contributor keeps their own in `TestSnapshots/` (git-ignored). Record them once on a clean checkout, before you change anything.

### The workflow

1. **Before your change**, on a clean checkout of `main`:
   ```sh
   Scripts/snapshots.sh record
   ```
   This records every reference, then checks them once. The recording step always reports failures; that's how the library works. Only the check that follows it counts.
2. **Make your change.**
3. **Compare:**
   ```sh
   Scripts/snapshots.sh verify
   ```
4. **If it fails, look at what changed:**
   ```sh
   Scripts/snapshots.sh diff
   ```
   This opens a page in your browser with one row per failing snapshot: the reference, the new render, and their difference. In the difference, black means unchanged and anything bright changed. Hover over it to flip to the new render. Set `SNAPSHOTS_NO_OPEN=1` to build the page without opening it.
5. **Decide.** A failure is either a bug or the change you meant. Fix the bug, or keep the change by running `Scripts/snapshots.sh record` again.

### Devices

- **iPhone 18 Pro Max** (the default): every screen and every view.
- **iPhone Duo:** screens only, once per display. Nothing can fold the simulator from the command line, so do it by hand in the Simulator app:
  ```sh
  PURGIO_SNAPSHOT_DESTINATION='id=<udid>' Scripts/snapshots.sh verify
  ```
  Run it once folded (the cover display) and once unfolded **upright** (the inner display). Held sideways, every screen fails because no reference matches that size.

### From Xcode

1. **The references are English.** Under Product → Scheme → Edit Scheme… → Test → Options, set **App Language** to English and **App Region** to United States. Otherwise every test fails at its first check.
2. **To record**, add `SNAPSHOT_TESTING_RECORD` = `all` under Test → Arguments → Environment Variables, run `SnapshotTests`, then untick it.
3. Run `PurgioTests/Snapshots` from the Test navigator.
4. Failing renders go to `TestSnapshots/Failures/` from Xcode too, so `Scripts/snapshots.sh diff` works the same afterwards.
5. **Put the scheme back** when you're done: these settings are saved in the shared scheme, and they shouldn't go into your pull request.

### Good to know

- A passing test writes nothing. A small change can still pass inside the tolerance, so after a UI change, also open the references of the screens you touched (`TestSnapshots/SnapshotTests/`).
- New preview states are picked up automatically. The first run records their reference and fails; run `verify` again.
- The screens read only the preview catalog's sample data, never the simulator's real photos or the app's saved data.

---

## 3. UI tests

UI tests drive the real app on a simulator, so the simulator needs photos first.

### Seed the simulator (once per simulator)

```sh
Scripts/seed-simulator-photos.sh <udid>
```

This adds 67 small test photos and videos (in `PurgioUITests/Fixtures/Media/`) to the simulator's library and grants Purgio photo access. Running it twice adds nothing.

The Delete All test sends one photo to Recently Deleted every run. After many runs, top the library up:

```sh
Scripts/seed-simulator-photos.sh <udid> --fodder
```

To start over, `xcrun simctl erase <udid>` wipes the whole simulator. The script never does this itself.

### Run

From the terminal (about 4.5 minutes):

```sh
xcodebuild test -project Purgio.xcodeproj -scheme Purgio -destination 'id=<udid>' -only-testing:PurgioUITests
```

From Xcode: Test navigator → ▶︎ next to **PurgioUITests**, or a single flow under `Flows/`. No language setting is needed: each test launches the app in the language it checks.

On the iPhone Duo, run it once folded and once unfolded.

### Good to know

- **Each test resets the app's data** on that simulator: progress, the bin, settings. Your photo library isn't touched, but stored photos are added to a real "Will Be Stored" album.
- A **skipped** test means the test photos are missing. Its message says how to seed them.
- When a test fails, the Report navigator (⌘9) shows a screenshot of every step.

---

## Before opening a pull request

- [ ] `Scripts/test.sh` passes.
- [ ] The build passes. Its first phases are the forbidden-API and localization checks.
- [ ] For a UI change: `Scripts/snapshots.sh verify` on the iPhone 18 Pro Max, and on both iPhone Duo displays if you have the simulator. Mention any snapshot changes you meant in the pull request.
- [ ] For a change to a flow: the UI tests on a seeded simulator.
- [ ] Your scheme has no leftover test settings (language, environment variables).

Tests don't replace trying the change yourself in the simulator, in light and dark.

---

## Troubleshooting

| Message | Fix |
|---|---|
| `no Xcode found in /Applications` | Set `DEVELOPER_DIR`, e.g. `DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer`. |
| `no iPhone 18 Pro Max simulator installed` | Install it in Xcode, or point `PURGIO_SNAPSHOT_DESTINATION` at another simulator. Screen snapshots only run on the iPhone 18 Pro Max and the iPhone Duo. |
| A snapshot test fails at `preferredLocalizations` | The app ran in another language. Use the scripts, or set App Language to English in the scheme. |
| `database is locked` | Another build is using DerivedData. Wait for it, or add `-derivedDataPath <folder>`. |
| `Failed to prepare device … Invalid connectionUUID` | Boot the simulator first: `xcrun simctl bootstatus <udid> -b`, then run again. |
| Every Duo snapshot fails | The inner display is sideways. Rotate the simulator upright. |
| UI tests are skipped | Seed the simulator: `Scripts/seed-simulator-photos.sh <udid>`. |
