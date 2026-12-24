# Performance report

The largest cost was photo decoding on the main thread: it froze the app when a photo was opened full
screen, and for seconds when a selection was printed. It is gone, and the print preview of 20 photos
now appears in 0.4 s instead of 3.5 s. Two smaller gains: the grid opens slightly faster, and so does
the Collections tab.

- Base: `62fb4da`. Last app commit: `a38d20d`.
- **Visible changes**: the month shown over the grid at launch, see [Grid](#grid-9a498e1), and what was added
  after the performance work, see [Later changes](#later-changes).
- **One cost**: drawing a page for the printer is slower, see [Print](#print-and-full-screen-529aacf).

## How it was measured

`scripts/bench.sh <simulator UDID> <name>` builds Release, fills the simulator's library once
(6,000 photos of 1024x768, 40 of 12 megapixels, 60 albums; 6,066 photos with the stock ones), then runs
the `PrintFamilyPhotoBenchmarks` scheme. That scheme is not part of `just longgate`.

The base and the new version ran the same benchmarks, one after the other, on the same iPhone 17
simulator (iOS 27.3, Xcode 27.3). The table gives the medians of the last pair, run on `a38d20d`.
Three earlier pairs, run before the later changes, gave the same picture, except where a range is given.

**Every figure comes from a simulator**, on a Mac that was also doing other things. The large photos are
all JPEG. Ratios and memory are more trustworthy than milliseconds. Nothing was measured on a device,
where decoding is slower or uses the hardware decoder.

## Before and after

| What | Before | After | Confidence |
|---|---:|---:|---|
| Tap Print to first page, 1 photo | 312 ms | 311 ms | stable, no gain |
| Tap Print to first page, 4 photos | 774 ms | 318 ms | stable |
| Tap Print to first page, 20 photos | 3,499 ms | 368 ms | stable |
| Loading 40 photos to print, main thread busy | 6,610 ms | 2.8 ms | stable |
| Full screen, longest main-thread block | 150 ms | 0.6 ms | stable |
| Full screen, time to load | 151 ms | 156 ms | noise, no gain |
| Memory held after swiping through 40 preview pages | 620 MB | 225 MB | one run per pair |
| Peak memory during that swipe | 634 MB | 301 MB | one run per pair |
| Grid, opening to thumbnails filled | 178 ms | 147 ms | noisy (147 to 161 after) |
| Grid, longest main-thread block | 85 ms | 76 ms | noisy |
| Collections list | 720 ms | 531 ms | noisy (646 to 720, then 418 to 544) |
| **Drawing for the printer, per page, 4 pages** | 57 ms | **110 ms** | one run per pair |
| **Drawing for the printer, per page, 20 pages** | 26 ms | **82 ms** | one run per pair |
| **Drawing for the printer, per page, 40 pages** | 24 ms | **67 ms** | one run per pair |

New in this version, so without a "before":

| What | Median | Range |
|---|---:|---:|
| Checking a batch for damaged photos, 4 photos | 0.37 s | 0.36 to 0.37 s |
| Checking a batch for damaged photos, 20 photos | 1.4 s | 1.4 to 1.5 s |
| Checking a batch for damaged photos, 40 photos | 2.7 s | 2.7 s |
| Swiping in full screen, longest main-thread block | 6 ms | 3 to 13 ms |
| Swiping in full screen through 30 photos, peak memory | 104 MB | one run |

The swipe is animated by the page controller, not by a finger. Selecting many photos was not measured here.

Unchanged: scrolling (about 2.5 ms of CPU per frame when fast, 0.75 ms when slow), memory growth over a
whole-library scroll (157 to 193 MB on both sides), fetching the library (8 ms), rendering a preview page
with its date (95 ms), and preparing 20 photos in the share extension (92 to 144 ms).

## Output check

The benchmark records a digest of the pixels of 180 rendered pages (every photo size of the library, 3 papers,
6 date styles, 2 scales) and of the 62 collections with their order, count and cover. All 242 are identical
before and after. At launch, the only pixels that differ on the Photos screen are those of the month label.

## Changes

### Print and full screen (529aacf)

PhotoKit delivers photo data on the main thread, and the app decoded it there. It now decodes in the background.

For printing, each photo was also decoded before the preview could open, and all of them stayed in memory (about
17 MB each). The app now keeps the compressed originals in temporary files and decodes a page when it is shown.
A cache of at most 256 MB keeps recent pages; the neighbours of the displayed page are decoded ahead. For HEIC
photos this brings little in the simulator: ImageIO decodes them again each time they are drawn (80 to 115 ms).

The price is that the printer's pages are decoded while they are drawn, instead of before the preview opened. Two
pages are decoded ahead to limit it. The total is still lower: 40 photos took 6.7 s of loading plus 0.9 s of
drawing, and now take 0.13 s plus 2.7 s. That drawing may still make the print sheet feel slower on large batches.

A unit test caught one mistake along the way: ImageIO can round a reduced size one pixel away from the predicted
one. Pages are now laid out from the decoded size, and almost square photos are decoded at once.

### Grid (9a498e1)

The grid created and loaded the first screen of the oldest photos, then jumped to the newest. It now starts there.

This also changes the month label at launch. Before, it showed the month of the **oldest** photo ("October 2009" over
photos of October 2025) until the first scroll. It now shows the month of the first visible photo, as it always did
while scrolling. This is an old bug fixed as a side effect; keeping it would have taken extra code.

### Collections (7eb1bad)

The count and cover of each album were read one album after the other. Three are now read at a time.

### Benchmarks (69b036f)

The scheme, the script and the photo generator above.

## Later changes

- **Preview memory (ad21158)**: closing a preview frees its photos.
- **Selection (a0ec0eb)**: selecting stays fast when many photos are already selected.
- **Leftover files (0fecd91)**: temporary print files left by an interrupted preview are deleted at the next launch.
  Checked in the simulator: two files after killing the app, none after relaunching it.
- **Damaged photos (d02743c)**: photos are checked in the background once the preview is open, and those with nothing
  to print are removed together, without moving the displayed page. Print stays disabled with a spinner if it is
  tapped before the check ends, then the sheet opens. An earlier version of this report called blank pages a
  regression of 529aacf. That was probably too broad: in the damage cases tried, ImageIO returned an empty image
  instead of failing, and the base used the same call. The base was not run on them.
- **Swipe in full screen (6200d17)**: only the shown photo and its neighbours are loaded. Photos are prepared for
  display in the background; without that, showing a HEIC photo blocked the main thread for about 110 ms.
- **Shared print settings (a38d20d)**: the app and the share extension use one store, through an App Group.

## Considered and rejected

- **Date overlay**: the label costs less than 0.005 ms, and its drawing is a small part of a page's 95 ms.
- **Sliding PhotoKit prefetch window**: memory stayed flat over a whole-library scroll.
- **Decoding a print batch in parallel**: more memory at once, and no longer needed before the preview.
- **Reading only the last photo of an album**: not faster, and the cover could change between photos of equal date.
- **Fetching the grid in the background**: 8 ms saved, but the empty state would flash.
- **32-bit rendering**: less memory, but it would change wide-gamut output.
- **Share extension**: it already decoded one page at a time from files; no worthwhile cost was found.

## Worth doing, but changes behaviour

Any change in the photo library, even an unrelated new album, refreshes the grid and sends the user back to the
bottom: 5 refreshes for 5 unrelated changes. Ignoring changes that do not affect the grid would fix it.

## Remaining risks

- A JPEG whose pixels were overwritten, rather than cut short, is not detected as damaged and still prints.
- On a large batch, an immediate tap on Print waits for the check (2.7 s for 40 photos), and longer for HEIC.
- The App Group must be registered before the next signed release (see the release guideline).
- Not tested: removing a damaged page during a finger drag, and swiping in full screen in a right-to-left language.
- Swiping back beyond the cache decodes the page again.
- iCloud originals, a real printer and a real device were not tested.
- Limited photo access uses another path (the system picker), which is unchanged and still loads photos at full size.
