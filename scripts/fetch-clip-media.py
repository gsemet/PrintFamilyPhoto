#!/usr/bin/env python3
"""Search and download openly licensed SFX, music, and images for docs/clips/assets/.

Supports two zero-API-key backends:
  - Openverse API v1 (Freesound SFX, Jamendo music, Wikimedia Commons audio, CC images)
  - Wikimedia Commons Action API (direct free SFX / audio search & download)

Every downloaded file is logged with its title, creator, license, and source URL
in an ATTRIBUTION.md file alongside the downloaded asset.
"""

from __future__ import annotations

import argparse
import json
import mimetypes
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path

USER_AGENT = "PrintFamilyPhotoClipStudio/1.0 (+https://github.com/gsemet/PrintFamilyPhoto)"
REPO_ROOT = Path(__file__).resolve().parent.parent
ASSETS_ROOT = REPO_ROOT / "docs" / "clips" / "assets"

OPENVERSE_AUDIO_URL = "https://api.openverse.org/v1/audio/"
OPENVERSE_IMAGE_URL = "https://api.openverse.org/v1/images/"
WIKIMEDIA_API_URL = "https://commons.wikimedia.org/w/api.php"


@dataclass
class MediaItem:
    title: str
    creator: str
    license_name: str
    license_url: str
    source: str
    landing_url: str
    download_url: str
    duration_sec: float | None = None
    filetype: str | None = None
    attribution: str | None = None


def http_get_json(url: str, timeout: int = 20) -> dict:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def search_openverse(
    kind: str,
    query: str,
    limit: int = 5,
    commercial: bool = False,
    cc0_only: bool = False,
    source: str | None = None,
) -> list[MediaItem]:
    endpoint = OPENVERSE_IMAGE_URL if kind == "image" else OPENVERSE_AUDIO_URL
    params: dict[str, str | int] = {"q": query, "page_size": max(1, min(limit, 20))}

    if source:
        params["source"] = source
    elif kind == "sfx":
        # Freesound is the primary SFX provider indexed by Openverse; note that
        # Freesound items frequently leave `category` unset, so filtering by source
        # yields far better recall than `category=sound_effect`.
        params["source"] = "freesound"
    elif kind == "music":
        params["source"] = "jamendo"

    if cc0_only:
        params["license"] = "cc0,pdm"
    elif commercial:
        params["license_type"] = "commercial"

    url = f"{endpoint}?{urllib.parse.urlencode(params)}"
    data = http_get_json(url)
    items: list[MediaItem] = []
    for raw in data.get("results", []):
        dur_raw = raw.get("duration")
        dur_sec: float | None = None
        if isinstance(dur_raw, (int, float)) and dur_raw > 0:
            # Openverse API reports audio duration in milliseconds.
            dur_sec = dur_raw / 1000.0
        lic = (raw.get("license") or "unknown").upper()
        lic_ver = raw.get("license_version") or ""
        lic_label = f"CC-{lic} {lic_ver}".strip() if lic not in ("CC0", "PDM", "UNKNOWN") else lic
        items.append(
            MediaItem(
                title=str(raw.get("title") or "Untitled").strip(),
                creator=str(raw.get("creator") or "Unknown").strip(),
                license_name=lic_label,
                license_url=str(raw.get("license_url") or ""),
                source=str(raw.get("source") or raw.get("provider") or "openverse"),
                landing_url=str(raw.get("foreign_landing_url") or ""),
                download_url=str(raw.get("url") or ""),
                duration_sec=dur_sec,
                filetype=raw.get("filetype"),
                attribution=raw.get("attribution"),
            )
        )
    return items


def search_wikimedia_sfx(query: str, limit: int = 5) -> list[MediaItem]:
    search_params = {
        "action": "query",
        "list": "search",
        "srnamespace": "6",
        "srsearch": f"{query} filetype:audio",
        "srlimit": str(max(1, min(limit, 20))),
        "format": "json",
    }
    search_data = http_get_json(f"{WIKIMEDIA_API_URL}?{urllib.parse.urlencode(search_params)}")
    titles = [hit["title"] for hit in search_data.get("query", {}).get("search", [])]
    if not titles:
        return []

    info_params = {
        "action": "query",
        "titles": "|".join(titles),
        "prop": "imageinfo",
        "iiprop": "url|mime|extmetadata|size",
        "format": "json",
    }
    info_data = http_get_json(f"{WIKIMEDIA_API_URL}?{urllib.parse.urlencode(info_params)}")
    pages = info_data.get("query", {}).get("pages", {})
    items: list[MediaItem] = []
    for page in pages.values():
        infos = page.get("imageinfo") or []
        if not infos:
            continue
        info = infos[0]
        meta = info.get("extmetadata") or {}
        artist_html = meta.get("Artist", {}).get("value") or "Wikimedia Commons contributor"
        creator = re.sub(r"<[^>]+>", "", artist_html).strip() or "Wikimedia Commons contributor"
        license_name = meta.get("LicenseShortName", {}).get("value") or "Free license"
        license_url = meta.get("LicenseUrl", {}).get("value") or ""
        title = str(page.get("title") or "Untitled").removeprefix("File:")
        mime = info.get("mime") or ""
        ext = (mimetypes.guess_extension(mime) or "").lstrip(".") or None
        items.append(
            MediaItem(
                title=title,
                creator=creator,
                license_name=license_name,
                license_url=license_url,
                source="wikimedia_commons",
                landing_url=str(info.get("descriptionurl") or ""),
                download_url=str(info.get("url") or ""),
                filetype=ext,
            )
        )
    return items


def slugify(text: str, max_len: int = 60) -> str:
    cleaned = re.sub(r"[^a-zA-Z0-9]+", "-", text.lower()).strip("-")
    return (cleaned[:max_len].strip("-")) or "media"


def guess_extension(item: MediaItem, content_type: str | None) -> str:
    path_ext = Path(urllib.parse.urlparse(item.download_url).path).suffix.lower()
    if path_ext in {".mp3", ".wav", ".ogg", ".oga", ".flac", ".m4a", ".jpg", ".jpeg", ".png", ".webp"}:
        return path_ext
    if item.filetype:
        ft = item.filetype.lower().lstrip(".")
        if ft == "mp32":
            return ".mp3"
        if ft in {"mp3", "wav", "ogg", "oga", "flac", "m4a", "jpg", "jpeg", "png", "webp"}:
            return f".{ft}"
    if content_type:
        ct = content_type.split(";")[0].strip().lower()
        mapping = {
            "audio/mpeg": ".mp3",
            "audio/ogg": ".ogg",
            "audio/wav": ".wav",
            "audio/x-wav": ".wav",
            "audio/flac": ".flac",
            "image/jpeg": ".jpg",
            "image/png": ".png",
            "image/webp": ".webp",
        }
        if ct in mapping:
            return mapping[ct]
    return ".mp3" if item.source != "flickr" else ".jpg"


def append_attribution(dest_dir: Path, filename: str, item: MediaItem) -> None:
    attr_path = dest_dir / "ATTRIBUTION.md"
    if not attr_path.exists():
        attr_path.write_text(
            "# Media Attribution\n\n"
            "| File | Title | Creator | License | Source |\n"
            "| --- | --- | --- | --- | --- |\n",
            encoding="utf-8",
        )
    lic = f"[{item.license_name}]({item.license_url})" if item.license_url else item.license_name
    src = f"[{item.source}]({item.landing_url})" if item.landing_url else item.source
    safe_title = item.title.replace("|", "\\|")
    safe_creator = item.creator.replace("|", "\\|")
    line = f"| `{filename}` | {safe_title} | {safe_creator} | {lic} | {src} |\n"
    with attr_path.open("a", encoding="utf-8") as fh:
        fh.write(line)


def download_item(item: MediaItem, dest_dir: Path, log_attribution: bool = True) -> Path:
    dest_dir.mkdir(parents=True, exist_ok=True)
    req = urllib.request.Request(item.download_url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=30) as resp:
        content_type = resp.headers.get("Content-Type")
        payload = resp.read()
    ext = guess_extension(item, content_type)
    stem = slugify(Path(item.title).stem if "." in item.title else item.title)
    filename = f"{stem}{ext}"
    out_path = dest_dir / filename
    out_path.write_bytes(payload)
    if log_attribution:
        append_attribution(dest_dir, filename, item)
    return out_path


def default_dest_dir(kind: str) -> Path:
    return {
        "sfx": ASSETS_ROOT / "sfx",
        "music": ASSETS_ROOT / "music",
        "image": ASSETS_ROOT / "images",
    }[kind]


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Search and download free SFX, music, and images from Openverse and Wikimedia Commons."
    )
    parser.add_argument("kind", choices=["sfx", "music", "image"], help="Type of asset to search")
    parser.add_argument("query", help="Search keywords (e.g. 'camera shutter', 'warm acoustic')")
    parser.add_argument(
        "--provider",
        choices=["openverse", "wikimedia"],
        default="openverse",
        help="Search backend (default: openverse; 'wikimedia' searches Wikimedia Commons audio directly)",
    )
    parser.add_argument("--source", help="Override Openverse source (e.g. freesound, jamendo, wikimedia_audio)")
    parser.add_argument("--limit", type=int, default=5, help="Max results to display (1-20, default: 5)")
    parser.add_argument("--commercial", action="store_true", help="Filter Openverse results for commercial use")
    parser.add_argument("--cc0", action="store_true", help="Filter Openverse results to CC0 / Public Domain only")
    parser.add_argument(
        "--download",
        type=int,
        metavar="INDEX",
        help="Download the 1-based result INDEX into docs/clips/assets/<kind>/ (or --out-dir)",
    )
    parser.add_argument("--out-dir", type=Path, help="Override download directory")
    parser.add_argument("--no-attribution", action="store_true", help="Skip appending to ATTRIBUTION.md")
    args = parser.parse_args()

    try:
        if args.provider == "wikimedia":
            if args.kind == "image":
                print("Error: --provider wikimedia is for audio/SFX; use --provider openverse for images.", file=sys.stderr)
                return 2
            items = search_wikimedia_sfx(args.query, limit=args.limit)
        else:
            items = search_openverse(
                args.kind,
                args.query,
                limit=args.limit,
                commercial=args.commercial,
                cc0_only=args.cc0,
                source=args.source,
            )
    except urllib.error.HTTPError as exc:
        print(f"HTTP error {exc.code}: {exc.reason}", file=sys.stderr)
        return 1
    except urllib.error.URLError as exc:
        print(f"Network error: {exc.reason}", file=sys.stderr)
        return 1

    if not items:
        print("No results found.")
        return 0

    for idx, item in enumerate(items, 1):
        dur = f" ({item.duration_sec:.1f}s)" if item.duration_sec else ""
        print(f"[{idx}] {item.title}{dur}")
        print(f"    Creator : {item.creator}")
        print(f"    License : {item.license_name} ({item.source})")
        print(f"    URL     : {item.download_url}")

    if args.download is not None:
        if args.download < 1 or args.download > len(items):
            print(f"Error: --download index {args.download} out of range (1..{len(items)})", file=sys.stderr)
            return 2
        chosen = items[args.download - 1]
        dest_dir = args.out_dir or default_dest_dir(args.kind)
        out_path = download_item(chosen, dest_dir, log_attribution=not args.no_attribution)
        stamp = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        print(f"\nDownloaded ({stamp}): {out_path} ({out_path.stat().st_size:,} bytes)")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
