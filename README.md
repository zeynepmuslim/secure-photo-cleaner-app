# secure-photo-cleaner-app
<p align="center">
  <a href="https://apps.apple.com/tr/app/purgio/id6762494793">
    <img src="Docs/readme-resource/banner.jpg" alt="Purgio" width="900">
  </a>
</p>

# Purgio

**Free, safe and simple photo cleanup for iPhone.** Native iOS, fully offline, ML-powered.

<p align="left">
  <a href="https://apps.apple.com/tr/app/purgio/id6762494793">
    <img src="Docs/readme-resource/appstore.png" alt="Download Purgio on the App Store" width="240">
  </a>
</p>

## Highlights

- **Fully offline.** Zero networking layer, no third-party SDKs, no analytics, no telemetry. The app makes no outbound HTTP requests. Photos never leave the device.
- **Native on-device ML.** Apple Vision powers similar-photo grouping (`VNGenerateImageFeaturePrintRequest`), and Core Image's `CIDetector` (`CIDetectorEyeBlink`) handles closed-eye detection. Similarity runs in time-windowed clusters to keep complexity bounded on large libraries.
- **iCloud-aware.** iCloud Photo Library assets are handled gracefully through `PHImageManager` with low-quality previews and explicit offline fallbacks. Network access for iCloud downloads is opt-in via Settings.
- **Built for iPhone Duo.** Every screen has its own layout for each state of the foldable.
- **iOS 15+ support.** The audience that needs cleanup tools the most is on older devices where storage pressure is real. The app deliberately targets iOS 15.0 with availability guards around newer APIs, rather than dropping legacy users for the sake of newer SDK conveniences.
- **Tip Jar.** Three optional consumable in-app purchases as the only monetization. No paywalls, no subscriptions, no ads, no feature gates.

## What's in the app

- Month-by-month swipe review with auto-saved progress
- Filters: Screenshots, Large Files, Similar Photos, Eyes Closed, Slow Motion, Time Lapse, Screen Recordings
- "Will Be Stored" album for sentimental archival
- Storage analysis and impact stats

## iPhone Duo

Purgio isn't a phone layout stretched across a bigger display. Every screen was designed separately for every state of the Duo.

Layouts follow the real fold position and the vertical tab rail beside the camera, and they move smoothly as the device folds and unfolds. The Duo APIs are guarded behind availability checks, so the same app still runs on iOS 15.

## Localization

Ships in English, Turkish, Spanish, French, German, Japanese, Simplified Chinese and Korean. English and Turkish are reviewed; the other six are machine translated and still waiting for a native speaker's eye.

Spotted a wrong or awkward translation? [Open a translation issue](https://github.com/zeynepmuslim/secure-photo-cleaner-app/issues/new?template=translation.yml) or [send an email](mailto:zeynep.muslim@icloud.com).

For adding a new language or changing translations in the code, see the [Purgio Developer Localization Guide](Docs/Developer-Localization-Guide.md).

## Stack

Swift, UIKit, SwiftUI, PhotoKit, Vision, Core Image, StoreKit 2.

## Testing

Unit, snapshot and UI tests all run on the iOS Simulator, offline. For the commands and how to read the results, see [Running the Tests](Docs/Running-Tests.md).

## Feedback

Feedback genuinely shapes this app. Bug reports, feature ideas, edge cases on older devices, translation suggestions, and general thoughts are all welcome and read carefully. Reach out from [here](mailto:zeynep.muslim@icloud.com).

---

Built by [Zeynep Müslim](https://www.zeynepmuslim.com).
