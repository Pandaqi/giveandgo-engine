#!/usr/bin/env python3
"""Marketing pipeline: record a ready-to-post media kit for the current game.

Reads tools/dev/marketing-plan.json (stills + clips with captions, the Steam
store copy and the asset rules), drives tools/dev/capture.sh for every shot,
renders the Steam key art, capsules, client icon and community icon with
tools/dev/steam-art.gd, builds a showcase montage (16:9 plus vertical and
square crops on a blurred background for social media) and writes README.md,
capsules/, store/ and a copy-paste Steam store page. The run exits non-zero
when a shot fails or when the store checklist is incomplete.

    python tools/dev/marketing.py                  # full kit
    python tools/dev/marketing.py --only ui        # only the "ui" stills (no montage)
    python tools/dev/marketing.py --only capsules  # key art, capsules, icon + store text
    python tools/dev/marketing.py --only store     # store text and asset checklist
    python tools/dev/marketing.py --list           # show the plan
    python tools/dev/marketing.py --no-clips       # stills + capsules + store, no montage

The showcase montage is rebuilt when the selection includes at least one clip
(or when no --only filter is given), using every clip file that exists.

Plan entries: id (file name), kind ("still" PNG or "clip" MP4), group ("ui" or
"arenas"), args (key=value for capture.gd) and caption. The "store" block holds
the Steam page copy (short/long description, features, tags, requirements) and
the manual publish notes.

Folder layout (max 10 entries per folder):
  <out>/stills/<group>/<id>.png, <out>/clips/<id>.mp4
  <out>/capsules/<key art, Steam capsules, icon>
  <out>/store/steam-page.md, steam-page.json, community-icon-184x184.png
  <out>/showcase*.mp4, README.md
"""
from __future__ import annotations

import argparse
import json
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_PLAN = ROOT / "tools" / "dev" / "marketing-plan.json"
CAPTURE = "tools/dev/capture.sh"
GODOT = ROOT / "engines" / "godot-v4.8.exe"
STEAM_ART_SCRIPT = "res://tools/dev/steam-art.gd"
CAPSULES_DIR = "capsules"
STORE_DIR = "store"
ICON_FILE = "client-icon.ico"
ICON_SIZES = [16, 32, 48, 64, 256]

# Raw file written by steam-art.gd, final file, label, use, required size.
CAPSULE_ART = [
    ("keyart-1920x1080.png", "keyart-1920x1080.png", "Hero key art", "Press kit, store header, social banner", (1920, 1080)),
    ("main-capsule-1232x706.png", "main-capsule-1232x706.png", "Main capsule", "Steam main capsule (min 616 x 353)", (1232, 706)),
    ("small-capsule-462x174.png", "small-capsule-462x174.png", "Small capsule", "Steam small capsule (min 231 x 87)", (462, 174)),
    ("header-capsule-460x215.png", "header-capsule-460x215.png", "Header capsule", "Steam header capsule (min 230 x 108)", (460, 215)),
    ("vertical-capsule-374x448.png", "vertical-capsule-374x448.png", "Vertical capsule", "Steam vertical capsule (min 187 x 224)", (374, 448)),
    ("library-capsule-600x900.png", "library-capsule-600x900.png", "Library capsule", "Steam library capsule (min 300 x 450)", (600, 900)),
    ("library-hero-3840x1240.png", "library-hero-3840x1240.png", "Library hero", "Steam library hero (min 1920 x 620); no text, the library logo overlays the centre", (3840, 1240)),
    ("library-logo-1280x720.png", "library-logo-1280x720.png", "Library logo", "Steam library logo, transparent PNG (min 640 x 360)", (1280, 720)),
    ("page-background-1438x810.png", "page-background-1438x810.png", "Page background", "Steam store page background (min 719 x 405)", (1438, 810)),
]
# Rendered with the same art but stored in store/ (capsules/ stays at 10 entries).
COMMUNITY_ART = ("community-icon-184x184.png", "Community icon", "Steam Community icon (184 x 184 PNG)", (184, 184))


def load_plan(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def output_dir(plan: dict) -> Path:
    return ROOT / plan.get("output", "docs/media/marketing").strip("/")


def shot_out_dir(plan: dict, shot: dict) -> str:
    """Output folder of a shot, relative to the project root (POSIX slashes)."""
    base = plan.get("output", "docs/media/marketing").strip("/")
    if shot["kind"] == "clip":
        return f"{base}/clips"
    return f"{base}/stills/{shot.get('group', 'arenas')}"


def shot_file(plan: dict, shot: dict) -> Path:
    ext = "mp4" if shot["kind"] == "clip" else "png"
    return ROOT / shot_out_dir(plan, shot) / f"{shot['id']}.{ext}"


def shot_files(plan: dict, shot: dict) -> list[Path]:
    """Every file a shot writes: `<id>.png` or `<id>-1.png, ...` for multi-still
    shots, or `<id>.mp4` for a clip. Empty when nothing exists yet."""
    folder = ROOT / shot_out_dir(plan, shot)
    if shot["kind"] == "clip":
        path = folder / f"{shot['id']}.mp4"
        return [path] if path.exists() else []
    return sorted(folder.glob(f"{shot['id']}*.png"))


def capture_command(plan: dict, shot: dict) -> list[str]:
    cmd = ["bash", CAPTURE, shot["kind"], shot["id"]]
    for key, value in shot.get("args", {}).items():
        cmd.append(f"{key}={value}")
    cmd.append(f"out={shot_out_dir(plan, shot)}")
    return cmd


def run_shot(plan: dict, shot: dict, index: int, total: int) -> bool:
    label = f"[{index}/{total}] {shot['kind']} {shot['id']}"
    print(label, flush=True)
    result = subprocess.run(capture_command(plan, shot), cwd=str(ROOT), text=True, capture_output=True)
    if result.returncode != 0:
        print(f"  FAILED ({result.returncode})")
        output = (result.stdout + "\n" + result.stderr).strip()
        for line in output.splitlines()[-12:]:
            print("  " + line)
        return False
    written = shot_files(plan, shot)
    if not written:
        print(f"  FAILED: no output file was written for {shot['id']}")
        return False
    for target in written:
        print(f"  ok -> {target.relative_to(ROOT).as_posix()} ({target.stat().st_size // 1024} KB)", flush=True)
    return True


def ffmpeg_bin() -> str | None:
    return shutil.which("ffmpeg")


def build_showcase(plan: dict, clips: list[tuple[str, Path]]) -> list[Path]:
    """Concatenate clips into showcase.mp4 + vertical and square versions."""
    ffmpeg = ffmpeg_bin()
    if ffmpeg is None:
        print("montage: ffmpeg not found on PATH, skipped")
        return []
    if not clips:
        print("montage: no clips available, skipped")
        return []
    base = output_dir(plan)
    base.mkdir(parents=True, exist_ok=True)
    showcase = base / "showcase.mp4"
    inputs: list[str] = []
    for _, path in clips:
        inputs += ["-i", str(path)]
    streams = "".join(f"[{i}:v:0]" for i in range(len(clips)))
    concat = f"{streams}concat=n={len(clips)}:v=1:a=0,setsar=1,format=yuv420p[v]"
    cmd = [ffmpeg, "-y", "-loglevel", "error", *inputs, "-filter_complex", concat, "-map", "[v]",
           "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p",
           "-movflags", "+faststart", "-an", str(showcase)]
    if not run_ffmpeg(cmd, "showcase.mp4"):
        return []
    outputs = [showcase]
    sizes = {"showcase-vertical.mp4": (1080, 1920), "showcase-square.mp4": (1080, 1080)}
    for name, (width, height) in sizes.items():
        target = base / name
        graph = (
            f"[0:v]split=2[bgs][fgs];"
            f"[bgs]scale={width}:{height}:force_original_aspect_ratio=increase,"
            f"crop={width}:{height},gblur=sigma=28,eq=brightness=-0.16:saturation=0.85[bg];"
            f"[fgs]scale={width}:-2:flags=lanczos,pad={width}:ih:(ow-iw)/2:0:black[fg];"
            f"[bg][fg]overlay=0:(H-h)/2:shortest=1,setsar=1,format=yuv420p[v]"
        )
        cmd = [ffmpeg, "-y", "-loglevel", "error", "-i", str(showcase), "-filter_complex", graph,
               "-map", "[v]", "-c:v", "libx264", "-preset", "medium", "-crf", "21",
               "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-an", str(target)]
        if run_ffmpeg(cmd, name):
            outputs.append(target)
    return outputs


def run_ffmpeg(cmd: list[str], label: str) -> bool:
    result = subprocess.run(cmd, cwd=str(ROOT), text=True, capture_output=True)
    if result.returncode != 0:
        print(f"montage: {label} failed")
        for line in (result.stdout + "\n" + result.stderr).strip().splitlines()[-8:]:
            print("  " + line)
        return False
    print(f"montage: {label} ok")
    return True


def png_size(path: Path) -> tuple[int, int] | None:
    """Width and height from a PNG header (IHDR); None when not a PNG."""
    try:
        with path.open("rb") as handle:
            head = handle.read(24)
    except OSError:
        return None
    if len(head) < 24 or head[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    return struct.unpack(">II", head[16:24])


def write_ico(path: Path, entries: list[tuple[int, bytes]]) -> None:
    """Write a Windows .ico with one PNG-compressed image per size."""
    header = struct.pack("<HHH", 0, 1, len(entries))
    offset = 6 + 16 * len(entries)
    directory = b""
    data = b""
    for size, png in entries:
        dim = 0 if size >= 256 else size
        directory += struct.pack("<BBBBHHII", dim, dim, 0, 0, 1, 32, len(png), offset + len(data))
        data += png
    path.write_bytes(header + directory + data)


def run_steam_art(plan: dict) -> bool:
    """Render the hero key art, Steam capsules, library logo and icon."""
    print("[steam-art] key art, capsules and icon", flush=True)
    caps = output_dir(plan) / CAPSULES_DIR
    caps.mkdir(parents=True, exist_ok=True)
    raw = Path(tempfile.mkdtemp(prefix="steam-art-"))
    cmd = [str(GODOT), "--path", str(ROOT), "--resolution", "480x270", "--script", STEAM_ART_SCRIPT,
           "--", f"out={raw.as_posix()}"]
    result = subprocess.run(cmd, cwd=str(ROOT), text=True, capture_output=True)
    ok = result.returncode == 0
    if not ok:
        print(f"  steam-art FAILED ({result.returncode})")
        for line in (result.stdout + "\n" + result.stderr).strip().splitlines()[-12:]:
            print("  " + line)
    if ok:
        for raw_name, final_name, _label, _use, _size in CAPSULE_ART:
            source = raw / raw_name
            if source.exists():
                shutil.copyfile(source, caps / final_name)
            else:
                print(f"  FAILED: steam-art did not write {raw_name}")
                ok = False
        icon_entries = [(size, (raw / f"client-icon-{size}.png").read_bytes())
                        for size in ICON_SIZES if (raw / f"client-icon-{size}.png").exists()]
        if icon_entries:
            write_ico(caps / ICON_FILE, icon_entries)
        else:
            print("  FAILED: no client icon images were written")
            ok = False
        community_raw = raw / COMMUNITY_ART[0]
        if community_raw.exists():
            store_dir = output_dir(plan) / STORE_DIR
            store_dir.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(community_raw, store_dir / COMMUNITY_ART[0])
        else:
            print(f"  FAILED: steam-art did not write {COMMUNITY_ART[0]}")
            ok = False
    shutil.rmtree(raw, ignore_errors=True)
    if ok:
        for _raw_name, final_name, _label, _use, _size in CAPSULE_ART:
            target = caps / final_name
            actual = png_size(target) or (0, 0)
            print(f"  ok -> {target.relative_to(ROOT).as_posix()} ({actual[0]}x{actual[1]}, {target.stat().st_size // 1024} KB)")
        icon = caps / ICON_FILE
        print(f"  ok -> {icon.relative_to(ROOT).as_posix()} ({len(ICON_SIZES)} sizes, {icon.stat().st_size // 1024} KB)")
        community = output_dir(plan) / STORE_DIR / COMMUNITY_ART[0]
        actual = png_size(community) or (0, 0)
        print(f"  ok -> {community.relative_to(ROOT).as_posix()} ({actual[0]}x{actual[1]}, {community.stat().st_size // 1024} KB)")
    return ok


def asset_checklist(plan: dict) -> list[dict]:
    """Every Steam store asset with its real size and whether it matches."""
    base = output_dir(plan)
    rows: list[dict] = []
    for _raw_name, final_name, label, use, expected in CAPSULE_ART:
        path = base / CAPSULES_DIR / final_name
        actual = png_size(path) if path.exists() else None
        kind = "capsule" if "capsule" in final_name else "art"
        rows.append({"kind": kind, "label": label, "use": use, "file": f"{CAPSULES_DIR}/{final_name}",
                     "width": actual[0] if actual else 0, "height": actual[1] if actual else 0,
                     "expected": f"{expected[0]}x{expected[1]}", "ok": actual == expected})
    icon = base / CAPSULES_DIR / ICON_FILE
    rows.append({"kind": "icon", "label": "Client icon", "file": f"{CAPSULES_DIR}/{ICON_FILE}",
                 "use": "Steam client icon (.ico with " + "/".join(str(s) for s in ICON_SIZES) + " px images)",
                 "width": 0, "height": 0, "expected": "ico", "ok": icon.exists() and icon.stat().st_size > 0})
    community_name, community_label, community_use, community_size = COMMUNITY_ART
    community = base / STORE_DIR / community_name
    actual = png_size(community) if community.exists() else None
    rows.append({"kind": "art", "label": community_label, "use": community_use, "file": f"{STORE_DIR}/{community_name}",
                 "width": actual[0] if actual else 0, "height": actual[1] if actual else 0,
                 "expected": f"{community_size[0]}x{community_size[1]}", "ok": actual == community_size})
    for shot in plan.get("shots", []):
        if shot["kind"] != "still":
            continue
        for path in shot_files(plan, shot):
            actual = png_size(path)
            big = actual is not None and actual[0] >= 1280 and actual[1] >= 720
            rows.append({"kind": "screenshot", "label": shot.get("caption", shot["id"]),
                         "file": path.relative_to(base).as_posix(),
                         "use": "Steam store screenshot (1280 x 720 minimum)",
                         "width": actual[0] if actual else 0, "height": actual[1] if actual else 0,
                         "expected": "1280x720", "ok": actual == (1280, 720) or big})
    trailer = base / "showcase.mp4"
    rows.append({"kind": "trailer", "label": "Showcase trailer", "file": "showcase.mp4",
                 "use": "Steam store trailer draft (H.264 MP4, 60 fps)", "width": 1280, "height": 720,
                 "expected": "mp4", "ok": trailer.exists() and trailer.stat().st_size > 0})
    return rows


def write_store(plan: dict) -> list[Path]:
    """Write the copy-paste Steam page (markdown) and its data (JSON)."""
    store = plan.get("store")
    if not store:
        return []
    folder = output_dir(plan) / STORE_DIR
    folder.mkdir(parents=True, exist_ok=True)
    app_name = str(store.get("app_name", plan.get("title", "Game")))
    short = str(store.get("short_description", "")).strip()
    long_text = str(store.get("long_description", "")).strip()
    features = [str(item) for item in store.get("features", [])]
    tags = [str(item) for item in store.get("tags", [])]
    genres = [str(item) for item in store.get("genres", [])]
    requirements = store.get("requirements", {})
    rows = asset_checklist(plan)
    capsules = [row for row in rows if row["kind"] in ("capsule", "art", "icon")]
    screenshots = [row for row in rows if row["kind"] == "screenshot"]
    trailers = [row for row in rows if row["kind"] == "trailer"]
    ready = sum(1 for row in rows if row["ok"])
    shots_ok = len(screenshots) >= 5 and all(row["ok"] for row in screenshots)
    lines: list[str] = [f"# {app_name} — Steam store page kit", ""]
    lines += ["Auto-generated by `python tools/dev/marketing.py` from the `store` block of `tools/dev/marketing-plan.json`.",
              "Paste the blocks below into Steamworks; the checklist at the bottom lists every file and its real size.", "",
              f"## Short description ({len(short)} / 300 characters)", "", f"> {short}", "", "## About This Game", "",
              long_text, ""]
    if features:
        lines += ["## Features", ""] + [f"- {item}" for item in features] + [""]
    lines += ["## Tags, genres and players", "", f"- Steam tags: {', '.join(tags)}", f"- Genres: {', '.join(genres)}",
              f"- Players: {store.get('players', '')}", f"- Languages: {store.get('languages', 'English')}", "",
              "## System requirements", ""]
    for key, title in (("minimum", "Minimum"), ("recommended", "Recommended")):
        items = [str(item) for item in requirements.get(key, [])]
        if items:
            lines += [f"**{title}**", ""] + [f"- {item}" for item in items] + [""]
    lines += ["## Store assets checklist", "", f"Checked by the kit: {ready} of {len(rows)} assets ready.", "",
              "| Asset | File | Size | Status | Use |", "| --- | --- | --- | --- | --- |"]
    for row in capsules:
        size = f"{row['width']} x {row['height']}" if row["width"] else "—"
        lines.append(f"| {row['label']} | `{row['file']}` | {size} | {'OK' if row['ok'] else 'CHECK'} | {row['use']} |")
    lines += ["", f"**Screenshots** ({len(screenshots)}, Steam asks for at least 5; {'OK' if shots_ok else 'CHECK'}):", "",
              "| File | Size | Status |", "| --- | --- | --- |"]
    for row in screenshots:
        lines.append(f"| `{row['file']}` | {row['width']} x {row['height']} | {'OK' if row['ok'] else 'CHECK'} |")
    lines.append("")
    for row in trailers:
        status = "OK" if row["ok"] else "CHECK (run the clip shots so showcase.mp4 exists)"
        lines += [f"**Trailer:** `{row['file']}` — {row['use']} — {status}", ""]
    notes = [str(note) for note in store.get("notes", [])]
    if notes:
        lines += ["## Before you publish (manual Steamworks steps)", ""] + [f"- {note}" for note in notes] + [""]
    md_path = folder / "steam-page.md"
    md_path.write_text("\n".join(lines), encoding="utf-8")
    payload = {"app_name": app_name, "short_description": short, "short_description_length": len(short),
               "short_description_limit": 300, "long_description": long_text, "features": features,
               "tags": tags, "genres": genres, "players": store.get("players", ""),
               "languages": store.get("languages", "English"), "requirements": requirements,
               "assets": rows, "ready": ready, "total": len(rows), "notes": notes}
    json_path = folder / "steam-page.json"
    json_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"store: {len(rows)} assets checked, {ready} ready -> {md_path.relative_to(ROOT).as_posix()}, {json_path.relative_to(ROOT).as_posix()}")
    return [md_path, json_path]


def write_readme(plan: dict, shots: list[dict], montage: list[Path]) -> Path:
    base = output_dir(plan)
    lines: list[str] = [f"# {plan.get('title', 'Marketing kit')}", ""]
    lines += ["Auto-generated by `python tools/dev/marketing.py` from `tools/dev/marketing-plan.json`.",
              "Re-run that command after visual changes; do not edit the media files by hand.", ""]
    stills = [s for s in shots if s["kind"] == "still"]
    clips = [s for s in shots if s["kind"] == "clip"]
    if stills:
        lines += ["## Stills (1280 x 720 PNG)", "", "| File | Caption |", "| --- | --- |"]
        for shot in stills:
            for path in shot_files(plan, shot):
                lines.append(f"| `{path.relative_to(base).as_posix()}` | {shot.get('caption', '')} |")
        lines.append("")
    if clips:
        lines += ["## Clips (1280 x 720, 60 fps H.264 MP4)", "", "| File | Caption |", "| --- | --- |"]
        for shot in clips:
            for path in shot_files(plan, shot):
                lines.append(f"| `{path.relative_to(base).as_posix()}` | {shot.get('caption', '')} |")
        lines.append("")
    if montage:
        lines += ["## Showcase montages", ""]
        for path in montage:
            note = {
                "showcase.mp4": "all clips in a row, 1280 x 720 (Steam trailer draft, YouTube, press kits)",
                "showcase-vertical.mp4": "same montage on a blurred 1080 x 1920 background (Shorts, Reels, TikTok)",
                "showcase-square.mp4": "same montage on a blurred 1080 x 1080 background (feed posts)",
            }.get(path.name, "")
            lines.append(f"- `{path.name}`: {note}")
        lines.append("")
    capsules = [row for row in asset_checklist(plan) if row["kind"] in ("capsule", "art", "icon")]
    if any((base / row["file"]).exists() for row in capsules):
        lines += ["## Steam key art, capsules and icon", "", "| File | Size | Use |", "| --- | --- | --- |"]
        for row in capsules:
            if (base / row["file"]).exists():
                size = f"{row['width']} x {row['height']}" if row["width"] else "ico"
                lines.append(f"| `{row['file']}` | {size} | {row['use']} |")
        lines += ["", "The crew are the real Go Crew sheet with the in-game outline shader and team colours; the rest is the Pop Ticket style.", ""]
    if (base / STORE_DIR / "steam-page.md").exists():
        rows = asset_checklist(plan)
        ready = sum(1 for row in rows if row["ok"])
        lines += ["## Steam store page", "",
                  "- `store/steam-page.md`: copy-paste short description, About This Game, features, tags, requirements and the asset checklist.",
                  "- `store/steam-page.json`: the same copy and the checklist as data.",
                  f"- Checklist right now: {ready} of {len(rows)} store assets ready (screenshots, capsules, icon and trailer).", ""]
    lines += ["## Posting notes", ""] + [f"- {note}" for note in plan.get("notes", [])] + [""]
    target = base / "README.md"
    target.write_text("\n".join(lines), encoding="utf-8")
    return target


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Record the marketing media kit (stills, clips, montage, Steam art and store page).")
    parser.add_argument("--plan", default=str(DEFAULT_PLAN), help="marketing plan JSON")
    parser.add_argument("--only", default="", help="comma-separated groups or shot ids (ui, arenas, clips, capsules, store, <id>)")
    parser.add_argument("--no-clips", action="store_true", help="skip clip shots and the montage")
    parser.add_argument("--no-montage", action="store_true", help="skip showcase.mp4 and its social crops")
    parser.add_argument("--list", action="store_true", help="print the plan and exit")
    args = parser.parse_args(argv)
    plan_path = Path(args.plan)
    if not plan_path.is_absolute():
        plan_path = ROOT / plan_path
    plan = load_plan(plan_path)
    shots: list[dict] = plan.get("shots", [])
    if args.list:
        for shot in shots:
            extra = " ".join(f"{k}={v}" for k, v in shot.get("args", {}).items())
            print(f"{shot['kind']:5} {shot.get('group', 'clips'):6} {shot['id']:26} {extra}")
        print("extra groups: capsules (key art, Steam capsules, icon), store (Steam page text)")
        return 0
    wanted = {token.strip() for token in args.only.split(",") if token.strip()}
    wants_art = not wanted or CAPSULES_DIR in wanted
    wants_store = not wanted or STORE_DIR in wanted or CAPSULES_DIR in wanted
    selected: list[dict] = []
    for shot in shots:
        if args.no_clips and shot["kind"] == "clip":
            continue
        if wanted and shot["id"] not in wanted and shot.get("group", "clips") not in wanted and shot["kind"] not in wanted:
            continue
        selected.append(shot)
    if not selected and not wants_art and not wants_store:
        print("marketing: no shots selected")
        return 1
    failures: list[str] = []
    ok_ids: set[str] = set()
    for index, shot in enumerate(selected, start=1):
        if run_shot(plan, shot, index, len(selected)):
            ok_ids.add(shot["id"])
        else:
            failures.append(shot["id"])
    if wants_art and not run_steam_art(plan):
        failures.append(CAPSULES_DIR)
    if wants_store:
        write_store(plan)
        missing = [row["file"] for row in asset_checklist(plan) if not row["ok"]]
        if missing:
            print("store: checklist incomplete (" + str(len(missing)) + "): " + ", ".join(missing))
            failures.append("store-checklist")
    montage: list[Path] = []
    wants_montage = not wanted or any(shot["kind"] == "clip" for shot in selected)
    if not args.no_montage and not args.no_clips and wants_montage and selected:
        clips = [(shot["id"], shot_file(plan, shot)) for shot in shots
                 if shot["kind"] == "clip" and shot_file(plan, shot).exists()]
        # Use every clip that exists, so a partial --only run still builds the
        # full showcase from the whole plan.
        montage = build_showcase(plan, clips)
    base = output_dir(plan)
    existing = [base / name for name in ("showcase.mp4", "showcase-vertical.mp4", "showcase-square.mp4")
                if (base / name).exists()]
    readme = write_readme(plan, shots, existing)
    print(f"marketing: {len(ok_ids)}/{len(selected)} shots ok, {len(montage)} montage files built, {len(existing)} in the kit, readme {readme.relative_to(ROOT).as_posix()}")
    if failures:
        print("marketing: failed: " + ", ".join(failures))
        return 1
    return 0


if __name__ == "__main__":
    sys.dont_write_bytecode = True
    raise SystemExit(main())
