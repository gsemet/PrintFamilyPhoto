<p align="center">
  <img src="Sources/Shared/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="Print Family Photo app icon" width="112" height="112" style="border-radius: 24px;" />
</p>

<h1 align="center">PrintFamilyPhoto</h1>

<p align="center">
  A simple native iOS &amp; iPadOS app (SwiftUI, iPhone, iPhone Duo, and iPad, iOS 17+) to print family photos with their capture date — straight to AirPrint, without touching your library.
</p>

<p align="center">
  <a href="https://gsemet.github.io/PrintFamilyPhoto/"><strong>Live Demo, Screenshots &amp; Automated iOS Simulator Test Report</strong></a>
  &nbsp;·&nbsp;
  <a href="https://gsemet.github.io/PrintFamilyPhoto/privacy.html">Privacy Policy</a>
</p>

---

## Why this app exists

Every time I print family photos to keep in an album or hand to my parents, I end up flipping each print over and writing the date on the back with a pen so we can sort them and remember when they were taken. My parents love seeing the date right on a photo.

There is also a practical reason: home-printed photos on a fridge or in a frame fade after 3 or 4 years. When the capture date is printed cleanly in the corner, finding the original in Apple Photos takes a couple of seconds — you just print a fresh copy and swap it in.

### Why I built it instead of using an App Store app

Before building this, I looked for an iPhone app that would just let me pick a few photos, add a discreet date only when printing, and send them to my AirPrint printer. Nothing on the App Store does that in one step:

- **Date-stamping apps** (*DateStamper*, *Date Stamp Photos*, etc.) burn the date onto a saved copy in your library, then leave you to print through iOS Photos without proper `10×15`, `13×18`, or `A4` layout control.
- **AirPrint layout apps** (*Print to Size*, manufacturer apps from Canon/Epson/HP) handle paper sizes well, but don't read EXIF capture dates to print a date on the photo.
- **Online print apps** (*FreePrints*, *Lalalab*, *Printic*) require an account and ship prints by mail rather than printing at home.

**PrintFamilyPhoto** fills that gap: pick photos in the app or straight from Apple Photos' Share sheet, preview them full-bleed with their EXIF capture date, and print directly over AirPrint. Your originals in Apple Photos are never modified.

---

## Screenshots

| Photos Grid | Collections | Print Preview (Portrait) |
| :---: | :---: | :---: |
| <img src="docs/demo/screenshots/01-photos-grid.png" alt="Photos grid" width="220" /> | <img src="docs/demo/screenshots/02-collections.png" alt="Collections" width="220" /> | <img src="docs/demo/screenshots/03-print-preview-portrait.png" alt="Print preview portrait" width="220" /> |

| Print Preview (Landscape) | Share from Apple Photos | AirPrint Options |
| :---: | :---: | :---: |
| <img src="docs/demo/screenshots/04-print-preview-landscape.png" alt="Print preview landscape" width="220" /> | <img src="docs/demo/screenshots/06-share-from-photos.png" alt="Share from Apple Photos" width="220" /> | <img src="docs/demo/screenshots/05-airprint-options.png" alt="AirPrint options" width="220" /> |

---

## Demos & Live Simulator Report

Watch the recorded demos, browse screenshots, and inspect the latest automated iOS Simulator test report live on **[GitHub Pages](https://gsemet.github.io/PrintFamilyPhoto/)**.

Short vertical recordings (with captions and a step-by-step storyboard) also live in [`docs/demo/`](docs/demo/README.md):

- **Use Case 1 — From the app:** [`docs/demo/use-case-1-print-from-app.mp4`](docs/demo/use-case-1-print-from-app.mp4)
- **Use Case 2 — Share from Apple Photos:** [`docs/demo/use-case-2-share-from-photos.mp4`](docs/demo/use-case-2-share-from-photos.mp4)

---

## What it does

- **Fast Photos & Collections browser:** 3-column grid backed by `UICollectionView` and `PHCachingImageManager` prefetching, plus Smart Albums, Shared Albums, and your own albums.
- **Share Extension from Apple Photos:** select multiple photos in Apple Photos, tap **Share → Print Family Photo**, and land directly on the dated print preview.
- **Date added only at print time:** reads each photo's EXIF `DateTimeOriginal` (falling back to creation date) and formats it in your system language — without modifying the photo in your library.
- **Customizable date stamp (saved automatically):**
  - Position: **Top** or **Bottom**; **Left**, **Center**, or **Right**
  - Format: **Long** (localized, e.g. `20 décembre 2026` / `December 20, 2026`), **Short** (localized numeric, e.g. `20/12/2026`), or **ISO** (`2026/12/20`), with optional **time**
  - **6 visual styles** (`Aa 1`–`6`): clean white with soft shadow, white with thin dark outline, vintage amber, editorial italic serif, frosted pill, or minimal white strip
- **Full-bleed printing with auto-rotation:** supports `10×15 cm` (4×6 in), `13×18 cm`, and `A4`. Landscape photos rotate 90° automatically (along with their date) to fill portrait paper sheets in AirPrint.
- **Localized in 10 languages:** English, French, Spanish, German, Italian, Portuguese, Japanese, Korean, Simplified Chinese, and Arabic.
- **Private and local:** runs 100% on-device. No account, no cloud upload, no ads, no subscription.

---

## Getting started (macOS)

```sh
brew install xcodegen swiftlint just
just generate   # creates PrintFamilyPhoto.xcodeproj from project.yml
open PrintFamilyPhoto.xcodeproj
just longgate   # lint, build and test
```

Rules for changes: [AGENTS.md](AGENTS.md) and [constitution.md](constitution.md).

## License

See [LICENSE](LICENSE).
