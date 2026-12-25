# App Store images

Images for the App Store page of Print Family Photo, in English and in French. They are ready to
upload; nothing here is uploaded automatically.

| Folder | App Store Connect slot | Size |
| --- | --- | --- |
| [`screenshots/en/iphone-6.9/`](screenshots/en/iphone-6.9/) | English, iPhone 6.9" | 1320×2868 |
| [`screenshots/en/ipad-13/`](screenshots/en/ipad-13/) | English, iPad 13" | 2064×2752 |
| [`screenshots/fr/iphone-6.9/`](screenshots/fr/iphone-6.9/) | French, iPhone 6.9" | 1320×2868 |
| [`screenshots/fr/ipad-13/`](screenshots/fr/ipad-13/) | French, iPad 13" | 2064×2752 |

English is the main language of the listing, so the English images also appear in every country
whose language has no images of its own.

## The five images

Upload them in this order. The first three appear in the search results.

1. `1-print-preview.jpg`: a photo with its date, ready to print.
2. `2-selection.jpg`: picking photos in the grid.
3. `3-paper-and-style.jpg`: paper size and date style.
4. `4-share-from-photos.jpg`: starting from the Photos app.
5. `5-albums.jpg`: the albums.

## When to upload them

Apple does not let you change the screenshots of a version that is waiting for review. Use these
images with the next version, 1.0.3:

1. Create the version in App Store Connect, and add the French localization to the listing.
2. Replace the previous images of each language and device with the ones from this folder.
3. Check the page preview, then submit the version.

## Known limits

- French image 4 shows the print preview, not the share sheet: the simulator leaves two texts of
  that sheet in English.
- French iPad image 5 shows "Recents" and "Recently Added" in English, for the same reason.
- The images are high-quality JPEG copies of PNG originals, to keep the repository small.

The photos and the headline font are listed in [CREDITS.md](CREDITS.md).
