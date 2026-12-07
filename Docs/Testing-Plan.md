# Purgio testing plan

Owner of this document: the manager session. Each scope below is done in **its own session**, started with the scope's
prompt. A scope session reads this file and `CLAUDE.md` first, works only inside its scope, updates its row in
**Status**, and ends with a suggested commit title + description (it never commits).

## Why
The redesign phase is done and Purgio has **no test target**: changes are verified only by building and running in the
simulator. This plan adds a full test setup, modeled on Photolift (`/Users/zeynepmuslim/Desktop/photolift-ios`, see its
`PhotoliftTests/`, `Photolift/PreviewSupport/` and `.claude/rules/testing.md` / `snapshot-tests.md`).

## Decisions (fixed, don't re-open in a scope)
- **Frameworks:** Swift Testing (`import Testing`, `@Suite`, `@Test`, `#expect`, `@Test(arguments:)`) for unit, layout
  and snapshot tests; XCTest only for XCUITest.
- **Snapshot library:** Point-Free swift-snapshot-testing `from: 1.19.0`, linked to `PurgioTests` **only**. The app still
  links no package; CLAUDE.md gets an explicit test-target exception.
- **PreviewCatalog:** one catalog (`Purgio/PreviewSupport/`, Debug only) feeds both `#Preview`s and snapshot tests.
- **Seams allowed, minimal:** `static let shared` stays the only production path; tests use internal inits / parameters
  with production defaults. No protocols-for-everything, no view models (UIKit MVC rule stands).
- **Simulators:** only the existing ones — `iPhone 17` and `iPhone Duo` (since Dec 2026 only the iPhone Duo, iOS 27.3, is installed). Never `simctl create`.
  Duo inner display = unfold in the Simulator app by hand.
- **Build:** `DEVELOPER_DIR` set to the installed Xcode: `/Applications/Xcode.app/Contents/Developer`, or `/Applications/Xcode-beta.app/Contents/Developer` where that's the one installed.
- **No commits by Claude.** End each scope with a commit title (lowercase `feat:`/`test:`/`refactor:`) + body.

## Photolift → Purgio mapping
| Photolift | Purgio |
|---|---|
| `project.yml` (XcodeGen) | Hand-edited `Purgio.xcodeproj` (objectVersion 77): one `PBXFileSystemSynchronizedRootGroup` per test folder |
| `PhotoliftDataTests` (no host) | None: Purgio is one module; pure logic lives in the hosted target |
| `PhotoliftTests` (hosted, Swift 6, MainActor default) | `PurgioTests` (hosted, **Swift 5** like the app; `@MainActor` on suites touching main-only stores) |
| — | `PurgioUITests` (XCUITest) |
| `AppDelegate.isRunningUnitTests` | Same name, same check (`XCTestConfigurationFilePath`) |
| `Support/WaitUntil`, `TestClock`, `ObservationRecorder` | `WaitUntil` copied; plus `SeededGenerator`, `TemporaryDirectory`, `TestDefaults`. No Observation here |
| `Snapshots/SnapshotRenderer`, `CompactImageSnapshotting`, `SnapshotTests`, `__Snapshots__/` | Copied, UIKit only (drop SpriteKit/RealityKit/bubbles) |
| `PreviewSupport/PreviewCatalog.swift`, Release-excluded | `Purgio/PreviewSupport/`, `#if DEBUG` + `EXCLUDED_SOURCE_FILE_NAMES[config=Release] = */PreviewSupport/*` |
| `DisplayPostureTests` (pure `resolve`) | `DuoLayoutTests`, `FoldRegionTests` on pure overloads |
| `.claude/rules/testing.md`, `snapshot-tests.md` | Same files in Purgio's `.claude/rules/` |

## Folder layout (target)
```
PurgioTests/
  AppTestHostTests.swift
  Support/       WaitUntil, SeededGenerator, TemporaryDirectory, TestDefaults
  Stores/  Managers/  Models/  Review/  Layout/  Localization/
  Snapshots/     SnapshotRenderer, CompactImageSnapshotting, SnapshotTests, __Snapshots__/
PurgioUITests/
  Support/       PurgioApp launch helper, screen objects
  Flows/         Onboarding, Swipe, Undo, DeleteBin, MonthHub, Settings, EmptyStates
  Fixtures/Media/
Purgio/PreviewSupport/   PreviewCatalog, UIViewController+Preview, sample data
```

## Status
| ID | Scope | Depends on | Status | Session / notes |
|---|---|---|---|---|
| S0 | Project setup + launch guard | — | Done | 5 unit + 1 UI test green on iPhone 17 (27.0); Release build OK; normal launch OK. snapshot-testing resolved to 1.19.7 |
| S1 | Store seams + store tests | S0 | Done | 77 tests / 12 suites green twice on iPhone 17 (27.0); normal launch reads existing `Documents/Purgio/` data. Fixed a `StatsStore` data race the concurrent test needs. Findings: eye-blink eviction order lost on reload and the undo 50-session cap skipping empty sessions were fixed afterwards (with tests; 165 tests green twice on iPhone Duo 27.3) |
| S2 | Logic seams + logic tests | S0 (S1 for store-backed logic) | Done | 159 tests / 22 suites green twice on iPhone 17 (27.0); a keep swipe + undo checked in the app. Findings: MonthsList's resync now clamps a shrunk month through `ReviewProgressMath.resyncKnownTotal` (fixed afterwards, with tests). Left alone: reminders pick a new random minute and weekday on every reschedule (needs a product decision) |
| S3 | Localization tests | S0 | Done | `TranslationsCSVTests`: 12 tests green on iPhone Duo (27.3); full run 177 tests / 23 suites green. The current CSV passes every rule; no app or CSV changes |
| S4 | Layout tests (Duo geometry) | S0 | Done | 45 tests / 9 suites in `PurgioTests/Layout`; full run 222 tests / 32 suites green twice on iPhone Duo (27.3); app builds and launches normally. Found: CLAUDE.md says `FilterCard .link` follows `halfWidthCard` (167), but the code switches on height (110pt with `allowsTallVariant`); the tests cover the code (doc fix for S8) |
| S5 | PreviewCatalog | S1 | Not started | |
| S6 | Snapshot tests | S5 | Not started | |
| S7 | UI tests + photo seeding | S0 | Not started | |
| S8 | Docs (rules + CLAUDE.md) | each scope adds its part; S8 finishes | Not started | |

S1, S3, S4 and S7 can run in parallel once S0 is done (they touch different files). S2 shares store files with S1:
run it after S1.

---

## S0 — Project setup + launch guard
**Done when:** `xcodebuild test` runs an empty-but-green `PurgioTests` and `PurgioUITests` on the iPhone 17, and the app
launches normally outside tests.
- Targets in `project.pbxproj`: `PurgioTests` (`bundle.unit-test`, `TEST_HOST`/`BUNDLE_LOADER` = Purgio, iOS 18.0,
  `GENERATE_INFOPLIST_FILE = YES`, `com.zeynepmuslim.purgio.tests`, Swift 5, team `9N5WN36F7P`, `__Snapshots__` excluded)
  and `PurgioUITests` (`bundle.ui-testing`, `com.zeynepmuslim.purgio.uitests`). Synced root groups for both folders.
- `XCRemoteSwiftPackageReference` swift-snapshot-testing `from: 1.19.0`, product `SnapshotTesting` → `PurgioTests` only.
- `Purgio.xcscheme`: both testables, coverage on, gathered for the app target.
- `AppDelegate.isRunningUnitTests`; under it skip BG task registration, bucket preload, notification delegate/categories,
  `TipJarManager.shared`; `SceneDelegate` makes no window or splash.
- `#if DEBUG` launch argument `-uiTesting`: wipe `Documents/Purgio/` + `Documents/undoHistory.json`, reset the defaults
  domain, mark onboarding done (unless `-uiTestingOnboarding`), skip the splash.
- `Support/` helpers and `AppTestHostTests` (guard is on; `@testable import Purgio` works).
- `Scripts/test.sh` (unit tests on iPhone 17, snapshots and UI tests skipped).
- Confirm `forbidden-api-check.sh` / `localization-check.sh` scan `Purgio/` only.

**Notes for S8:**
- Targets: `PurgioTests` (unit-test bundle hosted by Purgio, iOS 18.0, Swift 5, links `SnapshotTesting`) and
  `PurgioUITests` (`TEST_TARGET_NAME = Purgio`, no package). Both are synced root groups. The
  `Snapshots/__Snapshots__` exception set was added but Xcode (open on the project) removed it twice, even with the
  folder present (it only holds `.gitkeep`). **S6 must add it again** once real reference images exist, with Xcode
  closed, and confirm it survives reopening. `Package.resolved` lives in `Purgio.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/`.
- Scheme `Purgio`: both testables (not parallelized), coverage on, gathered for the app target only.
- `AppDelegate.isRunningUnitTests` (`XCTestConfigurationFilePath`): `didFinishLaunching` only runs the `-uiTesting` prep
  and `ThemeManager.configureNavigationBarAppearance()`; `SceneDelegate` makes no window, splash, reminder sync or
  deep-link observer. The XCUITest-launched app isn't affected.
- `UITestingLaunchMode` (`Purgio/Application/UITestingLaunchMode.swift`, works in Debug only): `-uiTesting` wipes
  `Documents/Purgio/` + `Documents/undoHistory.json`, resets the defaults domain, marks onboarding done and skips the
  splash; add `-uiTestingOnboarding` to show onboarding. It runs before any store loads.
- Helpers in `PurgioTests/Support/`: `waitUntil`, `SeededGenerator` (SplitMix64), `TemporaryDirectory` (removed on
  release, `file(_:)`), `TestDefaults` (UUID suite, removed on release).
- `Scripts/test.sh [xcodebuild args]`: unit tests on the first installed of iPhone 17 and iPhone Duo (or `PURGIO_TEST_DESTINATION`), with the Xcode from `DEVELOPER_DIR`, else Xcode.app, else Xcode-beta.app; snapshots and UI tests skipped.
- Both check scripts scan only `Purgio/` and `StorageAnalysisWidget/`; test code isn't checked.
- If `xcodebuild test` fails with "Failed to prepare device … Invalid connectionUUID", boot the simulator first
  (`xcrun simctl bootstatus <udid> -b`) and run again.

## S1 — Store seams + store tests
**Done when:** every JSON/UserDefaults store has an isolated test suite and production paths are unchanged.
- Seam: internal `init(directory: URL)` for `DeleteBinStore`, `KeptAssetsStore`, `WillBeStoredStore`,
  `MonthFilterStatusStore`, `ReviewProgressStore`, `StatsStore`, `SimilarUndoStore`, `ReminderDataCenter`,
  `UndoHistoryManager`, `EyeBlinkDetector` cache; `StoragePaths` (`Purgio/Others/StoragePaths.swift`) holds the
  Documents/Purgio path once; debounced stores get an internal `flush()` for tests.
- Seam: `init(defaults: UserDefaults = .standard)` for `SettingsStore`, `OnboardingStore`, the dashboard flag.
- Tests (temp dir per test, round-trip through a fresh instance): add/remove/contains/count; persistence after debounce;
  corrupt JSON → empty; `.deleteBinCountDidChange` posted synchronously on main; `SimilarUndoStore` 30-day prune;
  eye-blink cache 5000 cap, oldest evicted; `UndoHistoryManager` 50-session cap, change type, undo; `ReviewProgressStore`
  `batchSave` and the complete test; `MonthFilterStatusStore` set/clear and `filters(for:)` per media type;
  `StatsStore` concurrent record/undo; `SettingsStore` defaults (hour 20, weekday `[6]`, month day clamp 1…28,
  `.trackpad`), temporary internet override.

**Notes for S8:**
- `StoragePaths` (`Purgio/Others/StoragePaths.swift`): `documents` (temp fallback) and `purgio` (`Documents/Purgio/`).
  Every store, `StorageAnalysisManager` and `UITestingLaunchMode` read paths from it; nothing else calls
  `.documentDirectory`.
- Seam pattern: `static let shared = X()` + `private convenience init()` delegating to an internal
  `init(directory: URL)` (file stores) or `init(defaults: UserDefaults)` (`SettingsStore`, `OnboardingStore`,
  `DashboardCardManager`'s card flag). `UndoHistoryManager`'s production directory is `StoragePaths.documents` (its file
  stays at the Documents root). `EyeBlinkDetector` takes `init(cacheDirectory: URL = StoragePaths.purgio)`, and its
  `cacheResult(for:isClosed:)` / `getCachedResult(for:)` are internal so the cache is testable without Vision.
- Every file store has an internal `flush()`, **tests only**: debounced stores cancel the pending write and write
  synchronously; immediate-async stores drain their queue. Main-only stores' `flush()` is main-only too.
- Test pattern (`PurgioTests/Stores/`): one `TemporaryDirectory` / `TestDefaults` per test → act → `flush()` → a fresh
  instance on the same directory. `@MainActor` on suites for main-only stores; `.serialized` on a suite that observes a
  global notification (`DeleteBinStoreTests`). `IdSetStoreTests` runs every case against DeleteBin / Kept / WillBeStored
  through a test-only `IdSetStore` protocol.
- `StatsStore.persistToDisk` now swaps `persistWorkItem` under its lock (it was a data race across threads).

## S2 — Logic seams + logic tests
**Done when:** review-model math, swipe decisions and the random/time-based managers are covered deterministically.
- Seams: `using generator: inout some RandomNumberGenerator` on the Lucky `roll`, the dashboard pick and the reminder
  minute; `now: Date = Date()` on reminder signals, storage freshness, progress expiry, Similar prune; extract
  `ReviewProgressMath` (filter → main delta-sync, clamps, total resync) and `SwipeDecision.resolve(translation:velocity:)`
  from MonthReview; make `BinDecision.moveProgress` internal and id-based; store dependencies as parameters with
  `.shared` defaults.
- Tests: month/year keys and ranges (POSIX, time zones, year edges, `monthName` nil for year keys); progress keys and
  filter sub-keys; complete test incl. total 0; delta-sync clamps and skip-on-changed-total; resync grow (clears finished
  flags) / shrink (clamps all counters + index); `firstUnprocessedIndex`; sparse-year threshold 50; BinDecision (month
  record, year fallback, no record); Lucky weights (√left, subtype ×1.5, Largest ×0.5, Eyes Closed ×0.35, finished never
  picked, none → disabled); dashboard (analytics only at ≥20 deletions or ≥50 MB, resume only in-progress months, seeded
  60/25/25); reminder signals and fallbacks, request ids per frequency; storage `usedBytes`/`otherBytes`, freshness
  1/7 days, progress 1-hour expiry, `refreshIfNeeded` order (as a pure `nextAction`); `compactFormatted` en/tr,
  `roundedPercent` 1…99, `formattedBytes`, `FloatingBinButton.slotWidth` ≥96 and "99+"; swipe thresholds (100pt,
  800pt/s, 60°, rightward arc is not up).

**Notes for S8:**
- Pure helpers (no stores, no PhotoKit), each called by the code it came from:
  - `ReviewProgressMath` + `ReviewCounts` (`Purgio/Models/ReviewProgressMath.swift`):
    `mainRecordAfterFilterSave` (MonthReview's filter → main delta sync), `resync` / `clamped` (MonthFilterCards'
    total resync), `firstUnprocessedIndex`. `ReviewProgressStore.counts(forMonthKey:)` / `save(_:forMonthKey:)` read and
    write a record as `ReviewCounts`.
  - `SwipeDecision.resolve(translation:velocity:)` (`Screens/MonthReview/SwipeDecision.swift`) holds the swipe
    thresholds; `handlePan` maps it to `completeSwipe` / `springBackTopCard`.
  - `LuckyPickerWeights` (`Screens/Home/LuckyPickerWeights.swift`): remaining, √ weights, filter shares,
    `weightedRandom(_:using:)`.
  - `DashboardCardManager.pickCardKind(hasResume:hasActivity:using:)`, `qualifiesForAnalytics(_:)`.
  - `ReminderNotificationService.trigger(for:using:)` → `ReminderTrigger` (request id + date components).
  - `StorageAnalysisManager.nextAction(authorization:hasResumableProgress:cachedData:now:)`,
    `StorageAnalysisData.freshness(at:)` / `isStale(at:)`, `StorageAnalysisProgress.isFresh(at:)` /
    `isResumable(at:)` / `maximumAge`.
  - `BinDecision.moveProgress(monthKey:yearKey:mediaType:to:in:)` (internal; month record, else the year's).
  - `Int.compactFormatted(localization:suffix:)` for a fixed language.
- Seam rules: randomness takes `using generator: inout G` (production passes `SystemRandomNumberGenerator`, tests
  `SeededGenerator`); time takes `now: Date = Date()` (`ReminderDataCenter.notificationMessages` / `mark…`,
  `SimilarUndoStore.init(directory:now:)`); store dependencies are parameters with `.shared` defaults
  (`DashboardCardManager.init(defaults:statsStore:progressStore:)`, `notificationMessages(binCount:stats:)`,
  `BinDecision.moveProgress(in:)`). The Lucky VC's `roll` stays private; its picks go through `weightedRandom`.
- Tests in `PurgioTests/Review`, `Managers`, `Models`. Reminder titles are compared through `NSLocalizedString`, so
  the suites pass in either simulator language.

## S3 — Localization tests
**Done when:** `TranslationsCSVTests` fails on any incomplete or mismatched translation.
- Read `Localization/translations.csv` (Photolift's doc-reading pattern, path from `#filePath`).
- Every row has `en` + `tr`, or all four plural columns; no duplicate `DEV_KEY`; format specifiers match between en and
  tr (count and types, positional allowed); every literal `NSLocalizedString` key in `Purgio/` exists; keys are dotted
  routes. Report every failing key in one message.

**Notes for S8:**
- `PurgioTests/Localization/TranslationsCSVTests.swift` reads `Localization/translations.csv`, `Scripts/localization-check.sh`
  and the `.swift` files under `Purgio/` and `StorageAnalysisWidget/` from the repo (root found from `#filePath`), so it
  only runs from a checkout.
- Checks: the 7-column header and row shape; no duplicate `DEV_KEY`; keys are dotted routes; a row is either plain
  (`en` + `tr`, no plural columns) or plural (all four plural columns, no `en` / `tr`); format specifiers match
  (plain: `tr` vs `en`; plural: `en_one`, `tr_one`, `tr_other` vs `en_other`), by position and type including the length
  modifier, positional `%1$@` allowed, `%%` ignored; every literal `NSLocalizedString` key exists in the CSV or the
  script's `ALLOWLIST` (parsed from the script, so there's one list). Each test lists every failing key in one message.
- The CSV is parsed like Python's `csv` module (`;`, double-quoted fields may hold `;`, `""` escapes a quote).
- Adding a language means adding its columns to `CSVRow.expectedHeader` and to `TranslationRow`'s checks.

## S4 — Layout tests (Duo geometry)
**Done when:** Duo rules that are pure math are tested without a Duo, and component compact variants are asserted by
frames.
- Seams: pure overloads in `DuoLayout` (`isVerticalRail(tabBarSize:)`, `railSide`, `railEdge` with layout direction,
  `isDuoDisplay(horizontalSizeClass:safeAreaInsets:)`) and `FoldRegion` (`activeFold` / `splittingFold` / `pose` over
  `[CGRect]`).
- Tests: fold bands vertical/horizontal, the one-third rule, Split View no split, pose mapping; rail side/edge in full
  and Split View; component frames in an offscreen window: `FilterCard` `.link` ≤167, `DashboardCard` /
  `StorageAnalysisLiteView` ≤350, `ProgressOverviewContentView` names hide when narrow, `EmptyStateView` short column
  (<280pt) and `currentMode()`, `SegmentedBarView` min 4pt, `ReviewCapsuleView` min 3pt, `ScanMeterView` compact,
  DeleteBin `FoldSplitFlowLayout` gap centered on the fold.

**Notes for S8:**
- Pure overloads, each called by the view-reading original (no behavior change):
  - `DuoLayout.isVerticalRail(tabBarSize:)`, `railSide(railFrame:in:)`, `railEdge(side:layoutDirection:)`,
    `isDuoDisplay(horizontalSizeClass:safeAreaInsets:)`.
  - `FoldRegion.Candidate` (`frame`, `isActive`): `fold(in:includeInactive:)` maps `reservedRegions` to candidates and
    calls `fold(from:bounds:includeInactive:)`; also `activeFold(from:bounds:)`, `splittingFold(from:bounds:)` and the
    one-third rule alone, `splittingFold(fold:bounds:)`.
  - `EmptyStateView.mode(splittingFold:isFolded:horizontalSizeClass:)`; `EmptyStateView.LayoutMode` is internal.
  - `DeleteBinGridGeometry.make(columns:width:insets:verticalFoldMidX:activeFoldWidth:safeLeft:isRegularWidth:)`
    (`Screens/DeleteBin/DeleteBinGridGeometry.swift`), moved out of `DeleteBinViewController`.
  - `SegmentedBarView.segmentWidths(_:barWidth:)` / `minimumSegmentWidth` and
    `ReviewCapsuleView.segmentHeights(values:barHeight:gap:minimumHeight:)` (static).
- Rule: new Duo geometry gets a pure overload over rects / size classes / insets, and the UIView-reading function
  delegates to it; tests never need a Duo, a fold or a window.
- Test pattern (`PurgioTests/Layout/`): pure math in plain suites; anything that makes a `UIView` is `@MainActor` (a
  non-main suite that touches UIKit throws the "background thread" layout exception). Components are checked by frames
  and fonts after `layOut(at:)` (`ViewTree.swift`): it pins the view into a plain host of that size and runs two
  layout passes, because a top-level view without autoresizing shrinks to its fitting size. Private subviews are found
  with `descendants(of:)` / `label(withText:)`, never by making them internal.
- `DuoEdgeConstraints` is tested in a plain container: call `setNeedsLayout()` before `layoutIfNeeded()` after
  `update(railEdge:)`, or the frames can lag.
- CLAUDE.md fix: `FilterCard`'s `.link` variant follows its own height (tall from 110pt with `allowsTallVariant`), not
  `CompactContentWidth.halfWidthCard`; that token is used by no component today.

## S5 — PreviewCatalog
**Done when:** `PreviewCatalog` exists, is Release-excluded, and the first wave of previews builds from it.
- Copy Photolift's shapes (`ScreenPreview`, `ViewPreview`, groups, `make(_:)`), `UIViewController+Preview`.
- Sample data: seed stores into a temp directory via S1 inits; images from `photo1_large…photo7_large`.
- First wave (no PhotoKit fetches): Home cards, `FilterCard`, `MonthProgressRowView`, `ProgressOverviewView`,
  `ProgressSummaryCardView`, `ReviewSplitCardView`, `EmptyStateView` states, `ScanMeterView`, `ImpactTilesView`,
  storage views, `SimilarSetCardView`, Lucky picker, Tip jar (`init(previewState:)`), photo access sheet, onboarding,
  Settings. Migrate their inline `#Preview`s to `PreviewCatalog.<group>.make("<state>")`.
- PhotoKit-bound screens (deck, DeleteBin grid, MonthsList) listed as a follow-up, needing an image-provider closure.

## S6 — Snapshot tests
**Done when:** references are recorded and verified on the iPhone 17 and both Duo displays, light and dark.
- Copy and adapt `SnapshotRenderer` (real window on the test scene, `settle()`, `drawHierarchy` 1x, Duo 0.4 s wait +
  bar relayout), `SnapshotDevice` (iPhone 17 PNG; Duo inner 669×951 and cover 466×678 as compact JPEG 0.7),
  `CompactImageSnapshotting`, `SnapshotTests` parameterized over the catalog. Precision 0.995 / perceptual 0.95.
- `screensDisablingAnimations`: splash, shimmer skeletons, scan meter, Similar help loop.
- Run only when asked; CI skips with `-skip-testing:PurgioTests/SnapshotTests`. Record (fails on purpose) then verify.

## S7 — UI tests + photo seeding
**Done when:** the core flows pass on the iPhone 17 with seeded photos.
- `Scripts/seed-simulator-photos.sh <udid>`: `xcrun simctl addmedia` with fixtures over 3 months (incl. 2 screenshots,
  1 video), then `xcrun simctl privacy <udid> grant photos com.zeynepmuslim.purgio`.
- `PurgioApp` helper (`-uiTesting`, `-AppleLanguages (en)`), screen objects; add `accessibilityIdentifier`s where
  missing (swipe card, undo/history, filter cards, Continue pill, Delete All, empty-state primary).
- Flows: onboarding → Home; Photos → month → hub → All Photos; swipe left/right/up (bin count, store tutorial once);
  undo + history change type; Delete Bin remove + Delete All (system alert via interruption monitor); month complete →
  next month; Settings internet ↔ skip-iCloud visibility; Turkish smoke run.
- Duo: same suite on the existing Duo sim; assert bin-in-slot by frames, not pixels.

## S8 — Docs
**Done when:** a new session learns the whole setup from the rules files.
- `.claude/rules/testing.md` (`paths: PurgioTests/**, PurgioUITests/**, Purgio/PreviewSupport/**`): targets, run
  commands, launch guard, seam pattern, helpers, seeding, what not to test.
- `.claude/rules/snapshot-tests.md` (`paths: PurgioTests/Snapshots/**, Purgio/PreviewSupport/PreviewCatalog.swift`).
- CLAUDE.md: replace "There is no test target and no linter" with a short **Testing** section pointing to the rules;
  singleton rule gains the internal test inits; package rule gains the snapshot exception; `PreviewSupport` under
  DEBUG-only code.

## Verification (every scope)
```sh
Scripts/test.sh    # picks the Xcode and the simulator; see the script's header
```
Plus `Scripts/forbidden-api-check.sh`, `Scripts/localization-check.sh`, and a normal launch on the iPhone 17 sim.
Scopes that touch Release config: `-configuration Release build` and confirm no `PreviewCatalog` symbol.

---

## Prompts for scope sessions
Copy the block for the scope you pick into a new session as is. The `[Template steps 1–7 …]` line tells that session
to apply the Template below from this file, which it reads in step 1, so the short block is enough.

### Template (all prompts follow it)
```
You own scope <ID> — <name> of Purgio's testing plan.
1. Read Docs/Testing-Plan.md (Decisions, Mapping, Folder layout, and section <ID>) and CLAUDE.md before anything else.
   For Photolift patterns, read the files the plan names under /Users/zeynepmuslim/Desktop/photolift-ios.
2. Work only inside scope <ID>. If you need something from another scope, stop and note it in the Status row instead
   of doing it.
3. Follow CLAUDE.md's rules (UIKit MVC, .shared singletons with the plan's test inits, no packages in the app,
   localization via translations.csv, build with DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer).
4. Use only the existing simulators (iPhone 17 iOS 27.0, iPhone Duo iOS 27.1); never create one.
5. Verify with the plan's Verification commands; report real output, including failures.
6. Update your row in Docs/Testing-Plan.md → Status (Done / Blocked + one-line notes) and add any rule-file notes S8
   will need under a "Notes for S8" line in your section.
7. Don't commit. End with a suggested commit title (lowercase conventional prefix) and description.
Done criteria: the "Done when" line of section <ID>.
```

### S0
```
You own scope S0 — Project setup + launch guard of Purgio's testing plan.
[Template steps 1–7 with <ID> = S0]
Focus: add PurgioTests and PurgioUITests targets to Purgio.xcodeproj by hand (synced root groups), the
swift-snapshot-testing package for PurgioTests only, scheme testables with coverage, AppDelegate.isRunningUnitTests and
its skips, SceneDelegate's no-window path, the DEBUG -uiTesting launch mode, Support/ helpers, AppTestHostTests, and
Scripts/test.sh. Show the pbxproj diff summary before building.
```

### S1
```
You own scope S1 — Store seams + store tests of Purgio's testing plan.
[Template steps 1–7 with <ID> = S1]
Focus: add internal init(directory:) / init(defaults:) seams and StoragePaths without changing any production path,
then one suite per store under PurgioTests/Stores using a temporary directory per test.
```

### S2
```
You own scope S2 — Logic seams + logic tests of Purgio's testing plan.
[Template steps 1–7 with <ID> = S2]
Focus: RNG and Date injection, extract ReviewProgressMath and SwipeDecision from MonthReview without behavior change,
internal id-based BinDecision.moveProgress, then the Review/, Managers/ and Models/ suites listed in S2.
```

### S3
```
You own scope S3 — Localization tests of Purgio's testing plan.
[Template steps 1–7 with <ID> = S3]
Focus: PurgioTests/Localization/TranslationsCSVTests reading Localization/translations.csv; no app code changes.
```

### S4
```
You own scope S4 — Layout tests (Duo geometry) of Purgio's testing plan.
[Template steps 1–7 with <ID> = S4]
Focus: pure overloads in DuoLayout and FoldRegion (existing call sites delegate to them), then PurgioTests/Layout
suites asserting fold math and component compact variants by frames.
```

### S5
```
You own scope S5 — PreviewCatalog of Purgio's testing plan.
[Template steps 1–7 with <ID> = S5]
Focus: Purgio/PreviewSupport (Debug only, Release-excluded), Photolift's catalog shapes, sample data seeded through the
S1 store inits, and migrating the first-wave #Previews to the catalog.
```

### S6
```
You own scope S6 — Snapshot tests of Purgio's testing plan.
[Template steps 1–7 with <ID> = S6]
Focus: SnapshotRenderer, SnapshotDevice, CompactImageSnapshotting and SnapshotTests adapted from Photolift; record and
verify on the iPhone 17, then ask me to fold/unfold the Duo simulator for the cover and inner runs.
```

### S7
```
You own scope S7 — UI tests + photo seeding of Purgio's testing plan.
[Template steps 1–7 with <ID> = S7]
Focus: Scripts/seed-simulator-photos.sh, PurgioUITests support and flows, and the accessibilityIdentifiers they need.
```

### S8
```
You own scope S8 — Docs of Purgio's testing plan.
[Template steps 1–7 with <ID> = S8]
Focus: .claude/rules/testing.md and snapshot-tests.md from what the finished scopes built (read their "Notes for S8"),
and the CLAUDE.md updates. Describe only what exists in the code.
```
