# Storyboard: photos for Grandma

The film as made. It exists in two formats: wide, for YouTube, the website and the README, and square,
for X.

## Whole film

- **Length:** 39 s
- **Story:** writing dates by hand is a chore. The app prints them. The photo ends in Grandma's album.
- **Look:** stick figures on warm paper, one red-orange accent colour. The only real things in the
  picture are the app and the photos.
- **Language:** English voice, large English subtitles that can be followed without sound
- **Music:** light and playful, then warmer from shot 6
- **Season:** no mention of Christmas, so the film can be used all year

One frame every 1.5 s: [wide](contact-sheet-wide.jpg), [square](contact-sheet-square.jpg).

## Shots

### Shot 1: photos for Grandma (0:00 to 0:04)

![Shot 1](stills/shot-1.jpg)

- **Voice:** "Every year, I print family photos for my grandmother."
- **Action:** The stick figure stands next to the printer. Photos come out and pile up.

### Shot 2: dates by hand (0:04 to 0:10)

![Shot 2](stills/shot-2.jpg)

- **Voice:** "And I write the date on the back of each one, by hand."
- **On screen:** a counter, 1 / 36 to 36 / 36, and dates in a handwriting font
- **Action:** At the table, the figure flips the photos and writes on the back, faster and faster, then
  drops the pen.

### Shot 3: the idea (0:10 to 0:13)

![Shot 3](stills/shot-3.jpg)

- **Voice:** "So I built Print Family Photo."
- **Action:** The figure takes out a phone. The drawn phone grows, comes to the front and becomes a
  real iPhone. The drawing stays behind it, paler.

### Shot 4: the real app (0:13 to 0:22)

![Shot 4](stills/shot-4.jpg)

- **Voice:** "Pick your photos. The dates are already there. Print."
- **Action:** A real recording of the app plays over the drawing:
  1. the photo grid, a tap on **Select**
  2. a tap on a first photo, then on a second one
  3. a tap on **Print**: the preview opens, and the view moves closer to the date on the photo
  4. a swipe to the second photo, with its own date
  5. a tap on the large **Print** button: both photos fly out of the phone towards the drawn printer
- **Changes to the recording:** waiting time is cut and a touch dot is added. The app screens are not
  redrawn or retouched.

### Shot 5: the dated prints (0:22 to 0:26)

![Shot 5](stills/shot-5.jpg)

- **Voice:** "Each print comes out with its date."
- **Action:** The phone shrinks back into the figure's hand. The same two photos come out of the drawn
  printer, with their date. The figure picks one up.

### Shot 6: the gift (0:26 to 0:29)

![Shot 6](stills/shot-6.jpg)

- **Voice:** "I give it to my grandmother,"
- **Action:** The figure walks to Grandma and hands her the photo. She holds it up to look at it.
- **Look of Grandma:** a stick figure with a bun and glasses, so she is recognised at once

### Shot 7: the album (0:29 to 0:35)

![Shot 7](stills/shot-7.jpg)

- **Voice:** "and she adds it to her album, where every photo has its date."
- **Subtitles:** in two parts, "and she adds it to her album," then "where every photo has its date."
- **Action:** Grandma opens a thick paper album and places the photo in the last empty space. The view
  moves closer, then the pages turn back in time: 2026, first days of school (2023 to 2025), birthdays
  (2019 to 2021) and holidays (2014), each photo with its date.

### Shot 8: end card (0:35 to 0:39)

![Shot 8](stills/shot-8.jpg)

- **Voice:** none, the music ends
- **On screen:** the app icon / Print Family Photo / Every memory, with its date.
- **Action:** The closed album rests under the title.
- **Later:** add "On the App Store" once the app is available there.

## X (Twitter) version

- **Story:** the same film, with the same sound
- **Picture:** square, 1080×1080. The scenes are rearranged for this shape, not just cropped. The album
  mostly shows its right-hand page.
- **Subtitles:** larger, always in the picture, because many people watch without sound

**Text of the post (proposal):**

> Every year I print photos for my grandmother and write the date on the back of each one. So I built
> an app that prints the date on the photo. Your originals stay untouched.

## Files

| File | Use |
| --- | --- |
| [`photos-for-grandma.mp4`](photos-for-grandma.mp4) | 1920×1080, for YouTube and the website |
| [`photos-for-grandma.webm`](photos-for-grandma.webm) | 1920×1080, lighter, for web pages |
| [`photos-for-grandma.gif`](photos-for-grandma.gif) | 640×360, without sound, for the README |
| [`photos-for-grandma-x.mp4`](photos-for-grandma-x.mp4) | 1080×1080, for X |
| [`subtitles_en.srt`](subtitles_en.srt) | English subtitles |
| [`poster.jpg`](poster.jpg) | Still picture shown before the film plays |
| [`CREDITS`](CREDITS) | Photos, fonts, voice, instruments and code, with their licences |

## Build the film again

`build.sh` makes the four films, the subtitles and the poster. It needs `ffmpeg`, Node.js and a copy of
[Lemo-Opuscar](https://github.com/lemomo-ai/lemo-opuscar) with its Python environment. `LIB` gives the
folder of that copy:

```sh
LIB=~/lemo-opuscar ./build.sh
```

- `index.html` draws the film. Add `?fmt=square` for the square version.
- `mix.py` makes the music, the sound effects and the mix with the voice.
- `voice/` holds the synthetic voice lines, `assets/` the app recording, the prints and the photos.
- The stills and the contact sheets were extracted from the finished films by hand.
