#!/usr/bin/env python3
"""Generates the static GitHub Pages showcase & live iOS Simulator test report."""

from __future__ import annotations

import argparse
import datetime as dt
import html
import json
import pathlib
import re
import shutil
import subprocess
import sys
from typing import Any


CURATED_SCREENSHOTS: list[tuple[str, str, str]] = [
    (
        "01-photos-grid.png",
        "Photos Grid",
        "Fast 3-column library grid with chronological scroll indicator, multi-select mode, "
        "and a discreet About & Privacy button.",
    ),
    (
        "02-collections.png",
        "Collections",
        "Smart Albums, Shared Albums, and your own albums browsable in a 2-column visual layout.",
    ),
    (
        "03-print-preview-portrait.png",
        "Print Preview (Portrait)",
        "Full-bleed portrait photo on 10x15 paper with customizable capture date placement, "
        "6 visual styles, date format, and optional time.",
    ),
    (
        "04-print-preview-landscape.png",
        "Print Preview (Landscape Auto-Rotation)",
        "Landscape photos rotate 90 degrees automatically (along with their date) to fill "
        "portrait photo paper edge-to-edge.",
    ),
    (
        "06-share-from-photos.png",
        "Share Extension from Apple Photos",
        "Select photos directly in Apple Photos, tap Share -> Print Family Photo, and land "
        "straight on the dated print preview.",
    ),
    (
        "05-airprint-options.png",
        "AirPrint Options Sheet",
        "Native iOS AirPrint dialog with matched photo paper size ready to print — your "
        "original photos in Apple Photos are never modified.",
    ),
]

SIMULATOR_SHOT_CATALOG: dict[str, tuple[str, str, str]] = {
    "1-grid": (
        "Photos Grid (EN Light)",
        "EN · Light",
        "Expected: 3-column Photos grid populated with sample photos, info button (top-left), "
        "Select button (top-right), and Photos / Collections tabs at the bottom.",
    ),
    "2-about": (
        "About & Privacy Sheet",
        "EN · Light",
        "Expected: Modal About sheet displaying app version, how Print Family Photo works, "
        "on-device privacy statement, and Privacy Policy / Support links.",
    ),
    "3-collections": (
        "Collections Tab",
        "EN · Light",
        "Expected: Collections view displaying Smart Albums and user albums with cover "
        "thumbnails and photo counts.",
    ),
    "4-full-screen": (
        "Full-Screen Photo",
        "EN · Light",
        "Expected: Single selected photo fitted cleanly to the screen with a top-right "
        "Print button.",
    ),
    "5-selection": (
        "Multi-Select Mode",
        "EN · Light",
        "Expected: Navigation title shows '3 Photos Selected', checkmarks appear on chosen "
        "thumbnails, Cancel button top-right, and enabled Print button in the bottom bar.",
    ),
    "6-print-preview": (
        "Print Preview (1 / 3)",
        "EN · Light",
        "Expected: Full-bleed dated preview on 10x15 paper, scrollable date options bar, "
        "'1 / 3' page counter, and prominent Print button.",
    ),
    "7-date-options": (
        "Customized Paper & Date Options",
        "EN · Light",
        "Expected: Paper switched to 13x18, date style incremented, format toggled, and "
        "time enabled — preview updates live with no clipping.",
    ),
    "8-airprint-sheet": (
        "AirPrint Options Sheet",
        "AirPrint",
        "Expected: Native iOS Print Options sheet presented cleanly over Print Preview with "
        "printer selection and print summary.",
    ),
    "9-german-dark-preview": (
        "German Locale + Dark Mode",
        "DE · Dark",
        "Expected: German UI ('Druckvorschau', 'Drucken') in Dark Mode with date format "
        "and time controls fitting cleanly inside the screen bounds.",
    ),
    "10-french-preview": (
        "French Locale Preview",
        "FR · Light",
        "Expected: French UI ('Aperçu d’impression', 'Imprimer') with localized French "
        "date stamp rendered on the photo.",
    ),
    "11-arabic-rtl-preview": (
        "Arabic RTL Layout",
        "AR · RTL",
        "Expected: Right-to-left Arabic interface with physical left/center/right alignment "
        "picker preserved and cleanly rendered preview.",
    ),
}


def run_xcresulttool(args: list[str]) -> dict[str, Any] | None:
    try:
        out = subprocess.check_output(["xcrun", "xcresulttool", *args], stderr=subprocess.DEVNULL)
        return json.loads(out)
    except Exception:
        return None


def collect_test_cases(nodes: list[dict[str, Any]], suite: str = "") -> list[dict[str, Any]]:
    cases: list[dict[str, Any]] = []
    for node in nodes:
        node_type = node.get("nodeType", "")
        name = node.get("name", "")
        current_suite = name if node_type == "Test Suite" else suite
        if node_type == "Test Case":
            cases.append(
                {
                    "suite": current_suite,
                    "name": name,
                    "result": node.get("result", "Unknown"),
                    "duration": node.get("duration", ""),
                    "seconds": float(node.get("durationInSeconds", 0.0) or 0.0),
                }
            )
        children = node.get("children") or []
        if children:
            cases.extend(collect_test_cases(children, current_suite))
    return cases


def parse_xcresult(path: pathlib.Path | None) -> dict[str, Any]:
    if not path or not path.exists():
        return {"available": False, "passed": 0, "failed": 0, "total": 0, "result": "Not Run", "cases": [], "device": {}}
    summary = run_xcresulttool(["get", "test-results", "summary", "--path", str(path)]) or {}
    tests = run_xcresulttool(["get", "test-results", "tests", "--path", str(path)]) or {}
    cases = collect_test_cases(tests.get("testNodes", []))
    devices = summary.get("devicesAndConfigurations") or []
    device = devices[0].get("device", {}) if devices else {}
    return {
        "available": True,
        "passed": int(summary.get("passedTests", 0)),
        "failed": int(summary.get("failedTests", 0)),
        "skipped": int(summary.get("skippedTests", 0)),
        "total": int(summary.get("totalTestCount", len(cases))),
        "result": summary.get("result", "Unknown"),
        "duration_s": max(0.0, float(summary.get("finishTime", 0)) - float(summary.get("startTime", 0))),
        "cases": cases,
        "device": device,
    }


def export_ui_screenshots(ui_xcresult: pathlib.Path | None, dest_dir: pathlib.Path) -> list[str]:
    if not ui_xcresult or not ui_xcresult.exists():
        return []
    tmp_export = dest_dir / "_raw_export"
    if tmp_export.exists():
        shutil.rmtree(tmp_export)
    tmp_export.mkdir(parents=True, exist_ok=True)
    try:
        subprocess.run(
            ["xcrun", "xcresulttool", "export", "attachments", "--path", str(ui_xcresult), "--output-path", str(tmp_export)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except Exception:
        shutil.rmtree(tmp_export, ignore_errors=True)
        return []

    manifest = tmp_export / "manifest.json"
    exported: list[str] = []
    if manifest.exists():
        for test in json.loads(manifest.read_text(encoding="utf-8")):
            for att in test.get("attachments", []):
                name = att.get("suggestedHumanReadableName", "")
                stem = name.split("_")[0]
                src = tmp_export / att["exportedFileName"]
                if not re.fullmatch(r"[A-Za-z0-9.-]+", stem) or src.suffix.lower() != ".png":
                    continue
                target = dest_dir / f"{stem}.png"
                shutil.copy2(src, target)
                subprocess.run(["sips", "--resampleWidth", "640", str(target)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                if stem not in exported:
                    exported.append(stem)
    shutil.rmtree(tmp_export, ignore_errors=True)

    def sort_key(stem: str) -> tuple[int, str]:
        m = re.match(r"^(\d+)-", stem)
        return (int(m.group(1)) if m else 999, stem)

    return sorted(exported, key=sort_key)


def render_markdown_to_html(md_text: str) -> str:
    """Minimal safe Markdown renderer for PRIVACY.md (headings, bullets, bold, inline code, links)."""
    lines = md_text.splitlines()
    out: list[str] = []
    in_list = False

    def inline(text: str) -> str:
        escaped = html.escape(text)
        escaped = re.sub(r"`([^`]+)`", r"<code>\1</code>", escaped)
        escaped = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", escaped)
        escaped = re.sub(r"_([^_]+)_", r"<em>\1</em>", escaped)
        escaped = re.sub(
            r"(https://[^\s<]+)",
            r'<a href="\1" target="_blank" rel="noopener">\1</a>',
            escaped,
        )
        return escaped

    for raw in lines:
        line = raw.strip()
        if not line:
            if in_list:
                out.append("</ul>")
                in_list = False
            continue
        if line.startswith("## "):
            if in_list:
                out.append("</ul>")
                in_list = False
            out.append(f"<h2>{inline(line[3:])}</h2>")
        elif line.startswith("# "):
            if in_list:
                out.append("</ul>")
                in_list = False
            out.append(f"<h1>{inline(line[2:])}</h1>")
        elif line.startswith("- "):
            if not in_list:
                out.append("<ul>")
                in_list = True
            out.append(f"<li>{inline(line[2:])}</li>")
        else:
            if in_list:
                out.append("</ul>")
                in_list = False
            out.append(f"<p>{inline(line)}</p>")
    if in_list:
        out.append("</ul>")
    return "\n".join(out)


CSS = """
:root {
  --bg: #f6f7f9;
  --surface: #ffffff;
  --surface-alt: #eef1f5;
  --text: #111827;
  --muted: #4b5563;
  --border: #e5e7eb;
  --accent: #007aff;
  --pass-bg: #dcfce7;
  --pass-fg: #166534;
  --fail-bg: #fee2e2;
  --fail-fg: #991b1b;
  --shadow: 0 8px 24px rgba(15, 23, 42, 0.08);
}
@media (prefers-color-scheme: dark) {
  :root {
    --bg: #0b0e14;
    --surface: #141923;
    --surface-alt: #1d2432;
    --text: #f3f4f6;
    --muted: #9ca3af;
    --border: #262f40;
    --accent: #0a84ff;
    --pass-bg: #14532d;
    --pass-fg: #86efac;
    --fail-bg: #7f1d1d;
    --fail-fg: #fca5a5;
    --shadow: 0 10px 28px rgba(0, 0, 0, 0.45);
  }
}
* { box-sizing: border-box; }
body {
  margin: 0;
  font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Segoe UI", Roboto, sans-serif;
  background: var(--bg);
  color: var(--text);
  line-height: 1.55;
}
a { color: var(--accent); text-decoration: none; }
a:hover { text-decoration: underline; }
.wrap { max-width: 1120px; margin: 0 auto; padding: 32px 20px 64px; }
.hero {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 24px;
  padding: 28px;
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: 24px;
  box-shadow: var(--shadow);
}
.hero img.icon {
  width: 96px;
  height: 96px;
  border-radius: 22px;
  box-shadow: 0 6px 18px rgba(0, 0, 0, 0.18);
}
.hero h1 { margin: 0 0 6px; font-size: 2rem; letter-spacing: -0.02em; }
.hero p { margin: 0; color: var(--muted); max-width: 680px; }
.nav-pills { display: flex; flex-wrap: wrap; gap: 10px; margin-top: 14px; }
.pill {
  display: inline-block;
  padding: 7px 14px;
  border-radius: 999px;
  background: var(--surface-alt);
  color: var(--text);
  font-size: 0.9rem;
  font-weight: 500;
}
.pill.primary { background: var(--accent); color: #fff; }
section { margin-top: 42px; }
h2 { font-size: 1.45rem; letter-spacing: -0.015em; margin: 0 0 8px; }
.section-sub { margin: 0 0 18px; color: var(--muted); }
.kpi-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(210px, 1fr));
  gap: 14px;
  margin-bottom: 20px;
}
.kpi {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: 16px;
  padding: 16px 18px;
}
.kpi-label { font-size: 0.8rem; color: var(--muted); text-transform: uppercase; letter-spacing: 0.04em; }
.kpi-value { font-size: 1.45rem; font-weight: 700; margin-top: 4px; }
.kpi-meta { font-size: 0.85rem; color: var(--muted); margin-top: 2px; }
.badge {
  display: inline-block;
  padding: 2px 10px;
  border-radius: 999px;
  font-size: 0.78rem;
  font-weight: 600;
}
.badge.pass { background: var(--pass-bg); color: var(--pass-fg); }
.badge.fail { background: var(--fail-bg); color: var(--fail-fg); }
.badge.tag { background: var(--surface-alt); color: var(--muted); }
.video-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));
  gap: 20px;
}
.card {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: 20px;
  padding: 18px;
  box-shadow: var(--shadow);
  display: flex;
  flex-direction: column;
  gap: 12px;
}
.card h3 { margin: 0; font-size: 1.08rem; }
.card p, .card ol { margin: 0; color: var(--muted); font-size: 0.92rem; }
.card ol { padding-left: 18px; }
.card video {
  width: 100%;
  max-height: 540px;
  border-radius: 14px;
  background: #000;
}
.shot-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(260px, 1fr));
  gap: 18px;
}
.shot-card {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: 18px;
  padding: 14px;
  box-shadow: var(--shadow);
  display: flex;
  flex-direction: column;
  gap: 10px;
}
.shot-card img {
  width: 100%;
  height: auto;
  border-radius: 12px;
  border: 1px solid var(--border);
}
.shot-head { display: flex; justify-content: space-between; align-items: center; gap: 8px; }
.shot-head strong { font-size: 0.96rem; }
.shot-card p { margin: 0; font-size: 0.87rem; color: var(--muted); }
details {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: 16px;
  padding: 14px 18px;
  margin-top: 14px;
}
summary { cursor: pointer; font-weight: 600; }
table { width: 100%; border-collapse: collapse; margin-top: 12px; font-size: 0.88rem; }
th, td { text-align: left; padding: 8px 10px; border-bottom: 1px solid var(--border); }
th { color: var(--muted); font-weight: 600; }
code {
  background: var(--surface-alt);
  padding: 2px 6px;
  border-radius: 6px;
  font-size: 0.86em;
}
footer { margin-top: 48px; padding-top: 18px; border-top: 1px solid var(--border); color: var(--muted); font-size: 0.88rem; }
"""


def render_test_table(title: str, cases: list[dict[str, Any]], open_by_default: bool) -> str:
    if not cases:
        return ""
    rows = []
    for c in cases:
        ok = c["result"].lower() == "passed"
        badge_cls = "pass" if ok else "fail"
        dur_text = c["duration"] or f"{c['seconds']:.2f}s"
        rows.append(
            f"<tr><td>{html.escape(c['suite'])}</td>"
            f"<td><code>{html.escape(c['name'])}</code></td>"
            f"<td><span class='badge {badge_cls}'>{html.escape(c['result'])}</span></td>"
            f"<td>{html.escape(dur_text)}</td></tr>"
        )
    open_attr = " open" if open_by_default else ""
    return (
        f"<details{open_attr}><summary>{html.escape(title)} ({len(cases)} tests)</summary>"
        "<table><thead><tr><th>Suite</th><th>Test Case</th><th>Status</th><th>Duration</th></tr></thead>"
        f"<tbody>{''.join(rows)}</tbody></table></details>"
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Build GitHub Pages site for PrintFamilyPhoto.")
    parser.add_argument("--out", default="build/pages", help="Output directory")
    parser.add_argument("--unit-xcresult", default="", help="Path to unit test .xcresult bundle")
    parser.add_argument("--ui-xcresult", default="", help="Path to UI test .xcresult bundle")
    parser.add_argument("--sha", default="", help="Commit SHA")
    parser.add_argument("--repo", default="gsemet/PrintFamilyPhoto", help="GitHub owner/repo")
    args = parser.parse_args()

    out = pathlib.Path(args.out)
    if out.exists():
        shutil.rmtree(out)
    (out / "assets").mkdir(parents=True)
    (out / "demo").mkdir(parents=True)
    (out / "curated").mkdir(parents=True)
    (out / "simulator").mkdir(parents=True)

    # Copy app icon
    icon_src = pathlib.Path("Sources/Shared/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
    if icon_src.exists():
        shutil.copy2(icon_src, out / "assets/AppIcon.png")

    # Copy recorded demo videos
    for mp4 in ("use-case-1-print-from-app.mp4", "use-case-2-share-from-photos.mp4"):
        src = pathlib.Path("docs/demo") / mp4
        if src.exists():
            shutil.copy2(src, out / "demo" / mp4)

    # Copy curated screenshots
    for filename, _, _ in CURATED_SCREENSHOTS:
        src = pathlib.Path("docs/demo/screenshots") / filename
        if src.exists():
            shutil.copy2(src, out / "curated" / filename)

    unit_report = parse_xcresult(pathlib.Path(args.unit_xcresult) if args.unit_xcresult else None)
    ui_report = parse_xcresult(pathlib.Path(args.ui_xcresult) if args.ui_xcresult else None)
    sim_shots = export_ui_screenshots(
        pathlib.Path(args.ui_xcresult) if args.ui_xcresult else None,
        out / "simulator",
    )

    device = ui_report.get("device") or unit_report.get("device") or {}
    device_label = (
        f"{device.get('modelName', 'iPhone Simulator')} · iOS {device.get('osVersion', '?')}"
        if device
        else "iOS Simulator"
    )
    sha = args.sha
    if not sha:
        try:
            sha = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
        except Exception:
            sha = "local"
    short_sha = sha[:7]
    timestamp = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")

    all_passed = (
        (not unit_report["available"] or unit_report["failed"] == 0)
        and (not ui_report["available"] or ui_report["failed"] == 0)
        and (unit_report["available"] or ui_report["available"])
    )
    status_badge = (
        "<span class='badge pass'>ALL PASSED</span>"
        if all_passed
        else "<span class='badge fail'>ATTENTION NEEDED</span>"
    )

    # Simulator screenshot cards
    sim_cards = []
    for stem in sim_shots:
        title, tag, desc = SIMULATOR_SHOT_CATALOG.get(
            stem,
            (stem.replace("-", " ").title(), "Simulator", "Automatically captured during iOS Simulator UI verification."),
        )
        sim_cards.append(
            f"<article class='shot-card'>"
            f"<div class='shot-head'><strong>{html.escape(title)}</strong>"
            f"<span class='badge tag'>{html.escape(tag)}</span></div>"
            f"<a href='simulator/{html.escape(stem)}.png' target='_blank' rel='noopener'>"
            f"<img src='simulator/{html.escape(stem)}.png' alt='{html.escape(title)}' loading='lazy'></a>"
            f"<p>{html.escape(desc)}</p>"
            f"</article>"
        )

    sim_gallery_html = (
        f"<div class='shot-grid'>{''.join(sim_cards)}</div>"
        if sim_cards
        else "<p class='section-sub'>Run the GitHub Actions Pages workflow (or pass <code>--ui-xcresult</code>) to populate live simulator captures.</p>"
    )

    # Curated screenshot cards
    curated_cards = []
    for filename, title, desc in CURATED_SCREENSHOTS:
        if not (out / "curated" / filename).exists():
            continue
        curated_cards.append(
            f"<article class='shot-card'>"
            f"<div class='shot-head'><strong>{html.escape(title)}</strong></div>"
            f"<a href='curated/{html.escape(filename)}' target='_blank' rel='noopener'>"
            f"<img src='curated/{html.escape(filename)}' alt='{html.escape(title)}' loading='lazy'></a>"
            f"<p>{html.escape(desc)}</p>"
            f"</article>"
        )

    repo_url = f"https://github.com/{args.repo}"
    commit_url = f"{repo_url}/commit/{sha}"

    index_html = f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>PrintFamilyPhoto — Demos, Screenshots &amp; Live iOS Simulator Report</title>
  <style>{CSS}</style>
</head>
<body>
  <div class="wrap">
    <header class="hero">
      <img class="icon" src="assets/AppIcon.png" alt="PrintFamilyPhoto icon">
      <div>
        <h1>PrintFamilyPhoto</h1>
        <p>A native iPhone app (SwiftUI, iOS 17+) that adds a discreet, customizable EXIF capture date only when printing via AirPrint — without modifying your Apple Photos library.</p>
        <nav class="nav-pills">
          <a class="pill primary" href="#demos">Demo Videos</a>
          <a class="pill" href="#simulator-report">Live iOS Simulator Tests</a>
          <a class="pill" href="#curated">Feature Screenshots</a>
          <a class="pill" href="privacy.html">Privacy Policy</a>
          <a class="pill" href="{html.escape(repo_url)}" target="_blank" rel="noopener">GitHub Repo</a>
        </nav>
      </div>
    </header>

    <section id="demos">
      <h2>Recorded Demo Videos</h2>
      <p class="section-sub">Vertical captioned walkthroughs of the two core printing flows.</p>
      <div class="video-grid">
        <article class="card">
          <h3>Use Case 1 — Print directly from PrintFamilyPhoto</h3>
          <video controls playsinline preload="metadata">
            <source src="demo/use-case-1-print-from-app.mp4" type="video/mp4">
          </video>
          <ol>
            <li>Open the app on your Photos grid and tap <strong>Select</strong>.</li>
            <li>Pick one or more family photos (or browse <strong>Collections</strong>).</li>
            <li>Review full-bleed pages, customize date position, style (1–6), format and paper size (<code>10x15</code>, <code>13x18</code>, <code>A4</code>).</li>
            <li>Tap <strong>Print</strong> to send straight to AirPrint.</li>
          </ol>
        </article>
        <article class="card">
          <h3>Use Case 2 — Share straight from Apple Photos</h3>
          <video controls playsinline preload="metadata">
            <source src="demo/use-case-2-share-from-photos.mp4" type="video/mp4">
          </video>
          <ol>
            <li>Select family photos inside Apple Photos and tap <strong>Share</strong>.</li>
            <li>Choose <strong>Print Family Photo</strong> in the iOS Share sheet.</li>
            <li>Land directly on the dated full-bleed Print Preview.</li>
            <li>Tap <strong>Print</strong> to open AirPrint without leaving Photos.</li>
          </ol>
        </article>
      </div>
    </section>

    <section id="simulator-report">
      <h2>Automated iOS Simulator Test Report</h2>
      <p class="section-sub">
        Automatically executed in an iOS Simulator on GitHub Actions at commit
        <a href="{html.escape(commit_url)}" target="_blank" rel="noopener"><code>{html.escape(short_sha)}</code></a>
        ({html.escape(timestamp)}).
      </p>
      <div class="kpi-grid">
        <div class="kpi">
          <div class="kpi-label">Overall Status</div>
          <div class="kpi-value">{status_badge}</div>
          <div class="kpi-meta">{html.escape(device_label)}</div>
        </div>
        <div class="kpi">
          <div class="kpi-label">Unit Tests</div>
          <div class="kpi-value">{unit_report['passed']} / {unit_report['total']}</div>
          <div class="kpi-meta">{html.escape(unit_report['result'])} ({unit_report.get('duration_s', 0.0):.1f}s)</div>
        </div>
        <div class="kpi">
          <div class="kpi-label">Simulator UI Tests</div>
          <div class="kpi-value">{ui_report['passed']} / {ui_report['total']}</div>
          <div class="kpi-meta">{html.escape(ui_report['result'])} ({ui_report.get('duration_s', 0.0):.1f}s)</div>
        </div>
        <div class="kpi">
          <div class="kpi-label">Captured Screens</div>
          <div class="kpi-value">{len(sim_shots)}</div>
          <div class="kpi-meta">EN, FR, DE (Dark), AR (RTL) &amp; AirPrint</div>
        </div>
      </div>

      <h3>Automated Simulator Captures &amp; Expected Behavior</h3>
      <p class="section-sub">Each screenshot below was captured live by XCUITest during the automated run, with a description of what the test verifies.</p>
      {sim_gallery_html}

      {render_test_table("Simulator UI Test Results", ui_report["cases"], open_by_default=True)}
      {render_test_table("Unit Test Results", unit_report["cases"], open_by_default=False)}
    </section>

    <section id="curated">
      <h2>Curated Feature Screenshots</h2>
      <p class="section-sub">Key screens of the app across portrait, landscape auto-rotation, Collections, and Share Extension.</p>
      <div class="shot-grid">
        {''.join(curated_cards)}
      </div>
    </section>

    <footer>
      Published automatically by GitHub Actions ·
      <a href="{html.escape(repo_url)}" target="_blank" rel="noopener">{html.escape(args.repo)}</a> ·
      <a href="privacy.html">Privacy Policy</a>
    </footer>
  </div>
</body>
</html>
"""
    (out / "index.html").write_text(index_html, encoding="utf-8")

    # Build privacy.html from PRIVACY.md (ready to use as App Store Connect Privacy Policy URL!)
    privacy_md = pathlib.Path("PRIVACY.md").read_text(encoding="utf-8") if pathlib.Path("PRIVACY.md").exists() else "# Privacy Policy\n\nNo data collected."
    privacy_html = f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Privacy Policy — PrintFamilyPhoto</title>
  <style>{CSS}</style>
</head>
<body>
  <div class="wrap">
    <p><a href="index.html">&larr; Back to PrintFamilyPhoto</a></p>
    <article class="card" style="padding: 28px;">
      {render_markdown_to_html(privacy_md)}
    </article>
  </div>
</body>
</html>
"""
    (out / "privacy.html").write_text(privacy_html, encoding="utf-8")
    print(f"Built GitHub Pages site in {out} ({len(sim_shots)} simulator screenshots, {unit_report['total']} unit tests, {ui_report['total']} UI tests).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
