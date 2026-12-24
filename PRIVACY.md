# Privacy Policy — Print Family Photo

_Last updated: December 20, 2026_

**Print Family Photo** is designed to be completely private. Everything happens locally on your iPhone.

## Data Collection

**We do not collect, store, transmit, or share any personal data.**

- No user accounts or sign-in.
- No analytics, crash reporters, advertising SDKs, or third-party trackers.
- No network requests made by the app.

## Photo Library Access

When you grant access to your Photo Library (full or limited access) or select photos via the system Photos picker or Share Extension:

- Photos and their EXIF capture date (`DateTimeOriginal`) are read **solely on your device** to render the dated print preview and send the rendered pages to the AirPrint printer you choose.
- Your original photos and Photo Library are **never modified**, and no stamped copies are saved back to your library.
- While the app shows a print preview, it keeps the chosen photos in temporary files on your device and deletes them when the preview closes, or the next time it starts if it was interrupted.
- When you share photos through the Share Extension, temporary files used for rendering are deleted as soon as the extension closes.

## Local Preferences

Your printing preferences (paper size, date position, alignment, visual style, date format, and time toggle) are stored locally on your device in `UserDefaults` and never leave your device. The app and its Share Extension use the same preferences, through a storage area that only the two of them can access (an App Group).

## Support & Contact

If you have questions or need support, please open an issue on the project repository:
https://github.com/gsemet/PrintFamilyPhoto/issues
