# Performance report

The largest cost was photo decoding on the main thread: it froze the app when a photo was opened full
screen, and for seconds when a selection was printed. It is gone, and the print preview of 20 photos
now appears in 0.4 s instead of 3.5 s. Two smaller gains: the grid opens slightly faster, and so does
the Collections tab.

- Base: `62fb4da`. Last code commit: `7eb1bad` (this report is the commit after it).
- **One visible change**: the month shown over the grid at launch, see [Grid](#grid-9a498e1).
- **One cost**: drawing a page for the printer is slower, see [Print](#print-and-full-screen-529aacf).

## How it was measured

`scripts/bench.sh <simulator UDID> <name>` builds Release, fills the simulator's library once
(6,000 photos of 1024x768, 40 of 12 megapixels, 60 albums; 6,066 photos with the stock ones), then runs
the `PrintFamilyPhotoBenchmarks` scheme. That scheme is not part of `just longgate`.

The base and the new version ran the same benchmarks, one after the other, on the same iPhone 17
simulator (iOS 27.3, Xcode 27.3). The table gives the medians of the last pair, run on the final code.
Two earlier pairs gave the same picture, except where a range is given.

**Every figure comes from a simulator**, on a Mac that was also building other things (load average
about 4.5). Ratios and memory are more trustworthy than milliseconds. Nothing was measured on a device,
where decoding is slower or uses the hardware decoder.

## Before and after

| What | Before | After | Confidence |
|---|---:|---:|---|
| Tap Print to first page, 1 photo | 309 ms | 310 ms | stable, no gain |
| Tap Print to first page, 4 photos | 772 ms | 316 ms | stable |
| Tap Print to first page, 20 photos | 3,508 ms | 378 ms | stable |
| Loading 40 photos to print, main thread busy | 6,608 ms | 2.6 ms | stable |
| Full screen, longest main-thread block | 153 ms | 0.6 ms | stable |
| Full screen, time to load | 155 ms | 148 ms | noise, no gain |
| Memory held after swiping through 40 preview pages | 585 MB | 213 MB | stable |
| Peak memory during that swipe | 598 MB | 288 MB | stable |
| Grid, opening to thumbnails filled | 181 ms | 161 ms | noisy (153 to 161 after) |
| Grid, longest main-thread block | 93 ms | 79 ms | noisy |
| Collections list | 673 ms | 544 ms | noisy (646 to 715, then 418 to 544) |
| **Drawing for the printer, per page, 4 pages** | 53 ms | **109 ms** | one run per pair |
| **Drawing for the printer, per page, 20 pages** | 26 ms | **81 ms** | one run per pair |
| **Drawing for the printer, per page, 40 pages** | 23 ms | **66 ms** | one run per pair |

Unchanged: scrolling (about 2.5 ms of CPU per frame when fast, 0.75 ms when slow), memory growth over a
whole-library scroll (157 to 193 MB on both sides), fetching the library (8 ms), rendering a preview page
with its date (95 ms), and preparing 20 photos in the share extension (130 to 144 ms).

## Output check

The benchmark records a digest of the pixels of 180 rendered pages (every photo size of the library, 3 papers,
6 date styles, 2 scales) and of the 62 collections with their order, count and cover. All 242 are identical
before and after. At launch, the only pixels that differ on the Photos screen are those of the month label.

## Changes

### Print and full screen (529aacf)

PhotoKit delivers photo data on the main thread, and the app decoded it there. It now decodes in the background.

For printing, each photo was also decoded before the preview could open, and all of them stayed in memory (about
17 MB each). The app now keeps the compressed originals in temporary files and decodes a page when it is shown.
A cache of at most 256 MB keeps recent pages; the neighbours of the displayed page are decoded ahead.

The price is that the printer's pages are decoded while they are drawn, instead of before the preview opened. Two
pages are decoded ahead to limit it. The total is still lower: 40 photos took 6.7 s of loading plus 0.9 s of
drawing, and now take 0.15 s plus 2.7 s. That drawing may still make the print sheet feel slower on large batches.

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

- A JPEG, HEIC or PNG with a valid header but damaged pixels now prints as a page without its photo; it used to
  be left out of the batch. Other formats, such as RAW, are still checked first.
- If the app is killed during a preview, its temporary files stay until the next preview. `PRIVACY.md` mentions
  these files.
- Swiping back beyond the cache decodes the page again.
- iCloud originals, a real printer and a real device were not tested.
- Limited photo access uses another path (the system picker), which is unchanged and still loads photos at full size.
