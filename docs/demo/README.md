# PrintFamilyPhoto — Demos & Storyboard

Short vertical demos (in English, with burned-in captions) of the two main flows, recorded on the iOS Simulator (iPhone 17) with the CC0 sample photos in `Tests/Fixtures/SamplePhotos/`.

## Videos

- [`use-case-1-print-from-app.mp4`](use-case-1-print-from-app.mp4) (19.5 s) — Open Print Family Photo, pick photos, adjust the date and paper size, and send to AirPrint.
- [`use-case-2-share-from-photos.mp4`](use-case-2-share-from-photos.mp4) (12.5 s) — Select photos in Apple Photos, share them to Print Family Photo, check the preview, and print.

---

## Use Case 1: Print from Print Family Photo

**File:** `use-case-1-print-from-app.mp4`

| Time | Caption | What happens |
| --- | --- | --- |
| 0:00 – 0:02 | *Browse photos and albums* | Opens on the Photos grid (newest at the bottom) and switches briefly to the Collections tab. |
| 0:02 – 0:04 | *Pick the photos you want to print* | Enters Select mode, picks a portrait photo and a landscape photo, and taps Print. |
| 0:04 – 0:06 | *Date added automatically — Long, Short, or ISO* | Print Preview opens with the photo's capture date; taps the date format pill (`Long` → `Short` → `ISO` → `Long`). |
| 0:06 – 0:10 | *Switch between 6 date styles* | Cycles `Aa 1` through `Aa 6` and back to `Aa 1` (shadow, thin outline, vintage amber, serif, pill, white strip). |
| 0:10 – 0:13 | *Swipe pages and pick 10×15, 13×18, or A4* | Swipes to page `2 / 2` (landscape photo shown upright) and toggles paper sizes (`13x18` → `A4` → `10x15`). |
| 0:13 – 0:15 | *Send straight to AirPrint (auto-rotated)* | Opens AirPrint Options on `4 × 6 inches` with both full-bleed pages, landscape rotated 90° to fill the sheet. |

### How to reproduce

1. Install and open **Print Family Photo** on an iPhone or Simulator with photo access granted.
2. Browse **Photos** or **Collections**, tap **Select**, pick one or more photos, and tap **Print**.
3. In **Print Preview**, pick your paper size (`10x15`, `13x18`, `A4`) and date options (top/bottom, left/center/right, style `Aa 1`–`6`, `Long`/`Short`/`ISO`, optional time). Every change becomes the new default.
4. Swipe between pages and tap **Print** to open AirPrint.

---

## Use Case 2: Share from Apple Photos

**File:** `use-case-2-share-from-photos.mp4`

| Time | Caption | What happens |
| --- | --- | --- |
| 0:00 – 0:03 | *Select photos in Apple Photos and tap Share* | Opens Apple Photos, taps Select, chooses two photos, and opens the Share sheet. |
| 0:03 – 0:05 | *Choose Print Family Photo* | Taps **Print Family Photo** in the app row of the Share sheet. |
| 0:05 – 0:06 | *Preview each page with its date* | The Share Extension opens Print Preview directly with both dated photos (`1 / 2`). |
| 0:06 – 0:08 | *Print straight from the share sheet* | Taps Print to open AirPrint Options on `4 × 6 inches` with both full-bleed pages ready to print. |

### How to reproduce

1. Open Apple **Photos** on an iPhone or Simulator where **Print Family Photo** is installed.
2. Tap **Select**, pick two or more photos, and tap **Share**.
3. Tap **Print Family Photo** in the Share sheet (under **More** if not pinned yet).
4. Review the preview, adjust options if needed, and tap **Print** to open AirPrint.
