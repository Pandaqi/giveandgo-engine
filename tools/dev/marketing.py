#!/usr/bin/env python3
"""Marketing pipeline: record a ready-to-post media kit for the current game.

Drives tools/dev/capture.sh for every planned still and clip, builds the
showcase montage with ffmpeg, renders the Steam key art, capsules and A/B
variants with tools/dev/steam-art.gd, writes README.md, capsules/, store/
(the copy-paste Steam page + checklist) and can zip the whole kit into a
press kit. Plain Python 3 (standard library only); capture needs a display
session and ffmpeg on PATH.

    python giveandgo-engine/tools/dev/marketing.py                  # full kit
    python giveandgo-engine/tools/dev/marketing.py --only ui        # one group or shot ids (ui, arenas, clips, capsules, variants, store, hires, <id>)
    python giveandgo-engine/tools/dev/marketing.py --only capsules  # key art, capsules, icon + store text
    python giveandgo-engine/tools/dev/marketing.py --only store     # only the store text (steam-page.md / .json)
    python giveandgo-engine/tools/dev/marketing.py --hires          # also capture the selected stills at 1920 x 1080 (stills/hires/<group>/)
    python giveandgo-engine/tools/dev/marketing.py --pack           # zip the existing kit into presskit/<slug>-press-kit.zip
    python giveandgo-engine/tools/dev/marketing.py --list           # show the plan
    python giveandgo-engine/tools/dev/marketing.py --no-clips       # stills + capsules + store, no montage

Folder layout (max 10 entries per folder): stills/<group>/, stills/hires/<group>/,
clips/, capsules/, capsule-variants/, store/, presskit/, showcase clips, README.md.
Run from the game project root; the plan is tools/dev/marketing-plan.json.
"""
from __future__ import annotations

import argparse, json, re, shutil, struct, subprocess, sys, tempfile, zipfile
from pathlib import Path

ENGINE_ROOT = Path(__file__).resolve().parents[2]
ROOT = Path.cwd()
DEFAULT_PLAN = ROOT / "tools" / "dev" / "marketing-plan.json"
CAPTURE = str(ENGINE_ROOT / "tools" / "dev" / "capture.sh")
GODOT = ROOT / "engines" / "godot-v4.8.exe"
STEAM_ART_SCRIPT = "res://giveandgo-engine/tools/dev/steam-art.gd"
CAPSULES_DIR, VARIANTS_DIR, STILLS_DIR, HIRES_DIR, PRESSKIT_DIR, STORE_DIR = "capsules", "capsule-variants", "stills", "hires", "presskit", "store"
ICON_FILE, ICON_SIZES, VARIANT_IDS = "client-icon.ico", [16, 32, 48, 64, 256], ["a", "b", "c"]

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
# Raw name written for a variant run, final name template, label, required size.
VARIANT_ART = [
    ("keyart-1920x1080.png", "keyart-1920x1080-{v}.png", "Key art variant {v}", (1920, 1080)),
    ("main-capsule-616x353.png", "main-capsule-616x353-{v}.png", "Main capsule variant {v}", (616, 353)),
]
# Rendered with the same art but stored in store/ (capsules/ stays at 10 entries).
COMMUNITY_ART = ("community-icon-184x184.png", "Community icon", "Steam Community icon (184 x 184 PNG)", (184, 184))

def load_plan(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)

def out_rel(plan: dict) -> str:
    return plan.get("output", "docs/media/marketing").strip("/")

def output_dir(plan: dict) -> Path:
    return ROOT / out_rel(plan)

def shot_out_dir(plan: dict, shot: dict, hires: bool = False) -> str:
    if shot["kind"] == "clip":
        return f"{out_rel(plan)}/clips"
    group = shot.get("group", "arenas")
    return f"{out_rel(plan)}/{STILLS_DIR}/{HIRES_DIR}/{group}" if hires else f"{out_rel(plan)}/{STILLS_DIR}/{group}"

def shot_files(plan: dict, shot: dict, hires: bool = False) -> list[Path]:
    folder = ROOT / shot_out_dir(plan, shot, hires)
    if shot["kind"] == "clip":
        path = folder / f"{shot['id']}.mp4"
        return [path] if path.exists() else []
    return sorted(folder.glob(f"{shot['id']}*.png"))

def capture_command(plan: dict, shot: dict, hires: bool = False) -> list[str]:
    cmd = ["bash", CAPTURE, shot["kind"], shot["id"]] + [f"{k}={v}" for k, v in shot.get("args", {}).items()]
    if hires:
        cmd.append("hires=1")
    return cmd + [f"out={shot_out_dir(plan, shot, hires)}"]

def run_shot(plan: dict, shot: dict, index: int, total: int, hires: bool = False) -> bool:
    print(f"[{index}/{total}] {shot['kind']}{'-hires' if hires else ''} {shot['id']}", flush=True)
    result = subprocess.run(capture_command(plan, shot, hires), cwd=str(ROOT), text=True, capture_output=True)
    written = shot_files(plan, shot, hires) if result.returncode == 0 else []
    if result.returncode != 0 or not written:
        print(f"  FAILED ({result.returncode})" if result.returncode != 0 else f"  FAILED: no output file was written for {shot['id']}")
        for line in (result.stdout + "\n" + result.stderr).strip().splitlines()[-12:]:
            print("  " + line)
        return False
    for target in written:
        print(f"  ok -> {target.relative_to(ROOT).as_posix()} ({target.stat().st_size // 1024} KB)", flush=True)
    return True

def run_ffmpeg(cmd: list[str], label: str) -> bool:
    result = subprocess.run(cmd, cwd=str(ROOT), text=True, capture_output=True)
    if result.returncode != 0:
        print(f"montage: {label} failed")
        for line in (result.stdout + "\n" + result.stderr).strip().splitlines()[-8:]:
            print("  " + line)
        return False
    print(f"montage: {label} ok")
    return True

def build_showcase(plan: dict, clips: list[tuple[str, Path]]) -> list[Path]:
    """Concatenate clips into showcase.mp4 plus vertical and square crops."""
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg is None or not clips:
        print("montage: ffmpeg not found on PATH, skipped" if ffmpeg is None else "montage: no clips available, skipped")
        return []
    base = output_dir(plan)
    base.mkdir(parents=True, exist_ok=True)
    showcase = base / "showcase.mp4"
    inputs: list[str] = []
    for _, path in clips:
        inputs += ["-i", str(path)]
    concat = "".join(f"[{i}:v:0]" for i in range(len(clips))) + f"concat=n={len(clips)}:v=1:a=0,setsar=1,format=yuv420p[v]"
    cmd = [ffmpeg, "-y", "-loglevel", "error", *inputs, "-filter_complex", concat, "-map", "[v]", "-c:v", "libx264",
           "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-an", str(showcase)]
    if not run_ffmpeg(cmd, "showcase.mp4"):
        return []
    outputs = [showcase]
    for name, (width, height) in {"showcase-vertical.mp4": (1080, 1920), "showcase-square.mp4": (1080, 1080)}.items():
        target = base / name
        graph = (f"[0:v]split=2[bgs][fgs];[bgs]scale={width}:{height}:force_original_aspect_ratio=increase,crop={width}:{height},"
                 f"gblur=sigma=28,eq=brightness=-0.16:saturation=0.85[bg];[fgs]scale={width}:-2:flags=lanczos,"
                 f"pad={width}:ih:(ow-iw)/2:0:black[fg];[bg][fg]overlay=0:(H-h)/2:shortest=1,setsar=1,format=yuv420p[v]")
        cmd = [ffmpeg, "-y", "-loglevel", "error", "-i", str(showcase), "-filter_complex", graph, "-map", "[v]", "-c:v", "libx264",
               "-preset", "medium", "-crf", "21", "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-an", str(target)]
        if run_ffmpeg(cmd, name):
            outputs.append(target)
    return outputs

def png_size(path: Path) -> tuple[int, int] | None:
    """Width and height from a PNG header (IHDR); None when not a PNG."""
    try:
        with path.open("rb") as handle:
            head = handle.read(24)
    except OSError:
        return None
    return struct.unpack(">II", head[16:24]) if len(head) == 24 and head[:8] == b"\x89PNG\r\n\x1a\n" else None

def write_ico(path: Path, entries: list[tuple[int, bytes]]) -> None:
    """Write a Windows .ico with one PNG-compressed image per size."""
    offset, directory, data = 6 + 16 * len(entries), b"", b""
    for size, png in entries:
        dim = 0 if size >= 256 else size
        directory += struct.pack("<BBBBHHII", dim, dim, 0, 0, 1, 32, len(png), offset + len(data))
        data += png
    path.write_bytes(struct.pack("<HHH", 0, 1, len(entries)) + directory + data)

def brand_args(plan: dict) -> list[str]:
    """Capsule branding arguments for steam-art.gd from the plan's store.branding block."""
    store = plan.get("store", {})
    branding = dict(store.get("branding") or {})
    branding.setdefault("title", str(store.get("app_name", "")).upper())
    stills = output_dir(plan) / STILLS_DIR / "arenas"
    return [f"{key}={branding[key]}" for key in ("title", "tagline", "short", "players", "sticker", "footer") if branding.get(key)] + ([f"stills={stills.as_posix()}"] if stills.is_dir() else [])

def run_steam_art(plan: dict) -> bool:
    """Render the hero key art, Steam capsules, library logo and icon."""
    print("[steam-art] key art, capsules and icon", flush=True)
    caps = output_dir(plan) / CAPSULES_DIR
    caps.mkdir(parents=True, exist_ok=True)
    raw = Path(tempfile.mkdtemp(prefix="steam-art-"))
    cmd = [str(GODOT), "--path", str(ROOT), "--resolution", "480x270", "--script", STEAM_ART_SCRIPT, "--"] + brand_args(plan) + [f"out={raw.as_posix()}"]
    result = subprocess.run(cmd, cwd=str(ROOT), text=True, capture_output=True)
    ok = result.returncode == 0
    if not ok:
        print(f"  steam-art FAILED ({result.returncode})")
        for line in (result.stdout + "\n" + result.stderr).strip().splitlines()[-12:]:
            print("  " + line)
    if ok:
        for raw_name, final_name, _label, _use, _size in CAPSULE_ART:
            if (raw / raw_name).exists():
                shutil.copyfile(raw / raw_name, caps / final_name)
            else:
                print(f"  FAILED: steam-art did not write {raw_name}")
                ok = False
        icon_entries = [(size, (raw / f"client-icon-{size}.png").read_bytes()) for size in ICON_SIZES if (raw / f"client-icon-{size}.png").exists()]
        if icon_entries:
            write_ico(caps / ICON_FILE, icon_entries)
        else:
            print("  FAILED: no client icon images were written")
            ok = False
        if (raw / COMMUNITY_ART[0]).exists():
            (output_dir(plan) / STORE_DIR).mkdir(parents=True, exist_ok=True)
            shutil.copyfile(raw / COMMUNITY_ART[0], output_dir(plan) / STORE_DIR / COMMUNITY_ART[0])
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

def run_variants(plan: dict) -> bool:
    """Render the A/B capsule test set (key art + main capsule) for a, b and c."""
    print("[variants] capsule A/B variants (a = Ticket Band, b = Big Type, c = Ticket Stub)", flush=True)
    folder = output_dir(plan) / VARIANTS_DIR
    folder.mkdir(parents=True, exist_ok=True)
    ok = True
    for variant in VARIANT_IDS:
        raw = Path(tempfile.mkdtemp(prefix=f"variant-{variant}-"))
        cmd = [str(GODOT), "--path", str(ROOT), "--resolution", "480x270", "--script", STEAM_ART_SCRIPT, "--",
               f"out={raw.as_posix()}", f"variant={variant}"] + brand_args(plan)
        result = subprocess.run(cmd, cwd=str(ROOT), text=True, capture_output=True)
        if result.returncode != 0:
            print(f"  variant {variant} FAILED ({result.returncode})")
            for line in (result.stdout + "\n" + result.stderr).strip().splitlines()[-10:]:
                print("  " + line)
            ok = False
        for raw_name, template, _label, expected in VARIANT_ART if result.returncode == 0 else []:
            source = raw / raw_name
            target = folder / template.format(v=variant)
            if not source.exists():
                print(f"  FAILED: steam-art did not write {raw_name} for variant {variant}")
                ok = False
                continue
            shutil.copyfile(source, target)
            actual = png_size(target) or (0, 0)
            ok = ok and actual == expected
            print(f"  {'ok ->' if actual == expected else 'FAILED:'} {target.relative_to(ROOT).as_posix()} ({actual[0]}x{actual[1]}, {target.stat().st_size // 1024} KB)")
        shutil.rmtree(raw, ignore_errors=True)
    return ok

def asset_checklist(plan: dict) -> list[dict]:
    """Every Steam store asset with its real size and whether it matches."""
    base = output_dir(plan)
    rows: list[dict] = []
    for _raw, final_name, label, use, expected in CAPSULE_ART:
        path = base / CAPSULES_DIR / final_name
        actual = png_size(path) if path.exists() else None
        rows.append({"kind": "capsule" if "capsule" in final_name else "art", "label": label, "use": use,
                     "file": f"{CAPSULES_DIR}/{final_name}", "width": actual[0] if actual else 0,
                     "height": actual[1] if actual else 0, "expected": f"{expected[0]}x{expected[1]}", "ok": actual == expected})
    icon = base / CAPSULES_DIR / ICON_FILE
    rows.append({"kind": "icon", "label": "Client icon", "file": f"{CAPSULES_DIR}/{ICON_FILE}", "width": 0, "height": 0,
                 "use": "Steam client icon (.ico with " + "/".join(str(s) for s in ICON_SIZES) + " px images)",
                 "expected": "ico", "ok": icon.exists() and icon.stat().st_size > 0})
    name, label, use, size = COMMUNITY_ART
    community = base / STORE_DIR / name
    actual = png_size(community) if community.exists() else None
    rows.append({"kind": "art", "label": label, "use": use, "file": f"{STORE_DIR}/{name}",
                 "width": actual[0] if actual else 0, "height": actual[1] if actual else 0,
                 "expected": f"{size[0]}x{size[1]}", "ok": actual == size})
    for shot in plan.get("shots", []):
        if shot["kind"] != "still":
            continue
        for hires in (False, True):
            for path in shot_files(plan, shot, hires):
                actual, want = png_size(path), (1920, 1080) if hires else (1280, 720)
                ok = actual is not None and (actual == want or (not hires and actual[0] >= 1280 and actual[1] >= 720))
                rows.append({"kind": "screenshot", "label": shot.get("caption", shot["id"]) + (" (1920 x 1080)" if hires else ""),
                             "file": path.relative_to(base).as_posix(), "use": "Steam store screenshot",
                             "width": actual[0] if actual else 0, "height": actual[1] if actual else 0,
                             "expected": f"{want[0]}x{want[1]}", "ok": ok})
    trailer = base / "showcase.mp4"
    rows.append({"kind": "trailer", "label": "Showcase trailer", "file": "showcase.mp4", "width": 1280, "height": 720,
                 "use": "Steam store trailer draft (H.264 MP4, 60 fps)", "expected": "mp4", "ok": trailer.exists() and trailer.stat().st_size > 0})
    return rows

def dim_text(row: dict, fallback: str = "—") -> str:
    return f"{row['width']} x {row['height']}" if row["width"] else fallback

def write_store(plan: dict) -> list[Path]:
    """Write the copy-paste Steam page (markdown) and its data (JSON)."""
    store = plan.get("store")
    if not store:
        return []
    folder = output_dir(plan) / STORE_DIR
    folder.mkdir(parents=True, exist_ok=True)
    app_name = str(store.get("app_name", plan.get("title", "Game")))
    short, long_text = str(store.get("short_description", "")).strip(), str(store.get("long_description", "")).strip()
    features, tags, genres = [[str(x) for x in store.get(k, [])] for k in ("features", "tags", "genres")]
    requirements = store.get("requirements", {})
    rows = asset_checklist(plan)
    capsules = [r for r in rows if r["kind"] in ("capsule", "art", "icon")]
    screenshots = [r for r in rows if r["kind"] == "screenshot"]
    trailers = [r for r in rows if r["kind"] == "trailer"]
    ready = sum(1 for r in rows if r["ok"])
    shots_ok = len(screenshots) >= 5 and all(r["ok"] for r in screenshots)
    lines: list[str] = [f"# {app_name} — Steam store page kit", "",
                        "Auto-generated by `python tools/dev/marketing.py` from the `store` block of `tools/dev/marketing-plan.json`.",
                        "Paste the blocks below into Steamworks; the checklist at the bottom lists every file and its real size.", "",
                        f"## Short description ({len(short)} / 300 characters)", "", f"> {short}", "", "## About This Game", "", long_text, ""]
    if features:
        lines += ["## Features", ""] + [f"- {item}" for item in features] + [""]
    lines += ["## Tags, genres and players", "", f"- Steam tags: {', '.join(tags)}", f"- Genres: {', '.join(genres)}",
              f"- Players: {store.get('players', '')}", f"- Languages: {store.get('languages', 'English')}", "", "## System requirements", ""]
    for key, title in (("minimum", "Minimum"), ("recommended", "Recommended")):
        items = [str(item) for item in requirements.get(key, [])]
        if items:
            lines += [f"**{title}**", ""] + [f"- {item}" for item in items] + [""]
    lines += ["## Store assets checklist", "", f"Checked by the kit: {ready} of {len(rows)} assets ready.", "",
              "| Asset | File | Size | Status | Use |", "| --- | --- | --- | --- | --- |"]
    for r in capsules:
        lines.append(f"| {r['label']} | `{r['file']}` | {dim_text(r)} | {'OK' if r['ok'] else 'CHECK'} | {r['use']} |")
    lines += ["", f"**Screenshots** ({len(screenshots)}, Steam asks for at least 5; {'OK' if shots_ok else 'CHECK'}):", "",
              "| File | Size | Status |", "| --- | --- | --- |"]
    lines += [f"| `{r['file']}` | {r['width']} x {r['height']} | {'OK' if r['ok'] else 'CHECK'} |" for r in screenshots]
    lines.append("")
    for r in trailers:
        lines += [f"**Trailer:** `{r['file']}` — {r['use']} — {'OK' if r['ok'] else 'CHECK (run the clip shots so showcase.mp4 exists)'}", ""]
    notes = [str(note) for note in store.get("notes", [])]
    if notes:
        lines += ["## Before you publish (manual Steamworks steps)", ""] + [f"- {note}" for note in notes] + [""]
    md_path = folder / "steam-page.md"
    md_path.write_text("\n".join(lines), encoding="utf-8")
    payload = {"app_name": app_name, "short_description": short, "short_description_length": len(short), "short_description_limit": 300,
               "long_description": long_text, "features": features, "tags": tags, "genres": genres, "players": store.get("players", ""),
               "languages": store.get("languages", "English"), "requirements": requirements, "assets": rows, "ready": ready,
               "total": len(rows), "notes": notes}
    json_path = folder / "steam-page.json"
    json_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"store: {len(rows)} assets checked, {ready} ready -> {md_path.relative_to(ROOT).as_posix()}, {json_path.relative_to(ROOT).as_posix()}")
    return [md_path, json_path]

def write_readme(plan: dict, shots: list[dict], montage: list[Path]) -> Path:
    base = output_dir(plan)
    lines: list[str] = [f"# {plan.get('title', 'Marketing kit')}", "",
                        "Auto-generated by `python tools/dev/marketing.py` from `tools/dev/marketing-plan.json`.",
                        "Re-run that command after visual changes; do not edit the media files by hand.", ""]
    for kind, title in (("still", "Stills (1280 x 720 PNG)"), ("clip", "Clips (1280 x 720, 60 fps H.264 MP4)")):
        group = [s for s in shots if s["kind"] == kind]
        if group:
            lines += [f"## {title}", "", "| File | Caption |", "| --- | --- |"]
            lines += [f"| `{p.relative_to(base).as_posix()}` | {s.get('caption', '')} |" for s in group for p in shot_files(plan, s)]
            lines.append("")
    for hires, title in ((True, "Stills (1920 x 1080 PNG)"),):
        files = [(s, p) for s in shots if s["kind"] == "still" for p in shot_files(plan, s, hires)]
        if files:
            lines += [f"## {title}", "", "| File | Caption |", "| --- | --- |"]
            lines += [f"| `{p.relative_to(base).as_posix()}` | {s.get('caption', '')} |" for s, p in files] + [""]
    if montage:
        notes = {"showcase.mp4": "all clips in a row, 1280 x 720 (Steam trailer draft, YouTube, press kits)",
                 "showcase-vertical.mp4": "same montage on a blurred 1080 x 1920 background (Shorts, Reels, TikTok)",
                 "showcase-square.mp4": "same montage on a blurred 1080 x 1080 background (feed posts)"}
        lines += ["## Showcase montages", ""] + [f"- `{p.name}`: {notes.get(p.name, '')}" for p in montage] + [""]
    capsules = [r for r in asset_checklist(plan) if r["kind"] in ("capsule", "art", "icon")]
    if any((base / r["file"]).exists() for r in capsules):
        lines += ["## Steam key art, capsules and icon", "", "| File | Size | Use |", "| --- | --- | --- |"]
        lines += [f"| `{r['file']}` | {dim_text(r, 'ico')} | {r['use']} |" for r in capsules if (base / r["file"]).exists()]
        lines += ["", "The gameplay stills are clean real arena captures with the real cooks and customers inside the world; the rest is the Pass Ticket style.", ""]
    variants = sorted((base / VARIANTS_DIR).glob("*.png")) if (base / VARIANTS_DIR).is_dir() else []
    if variants:
        lines += ["## Capsule A/B variants", "",
                  "A/B test set rendered by `steam-art.gd` from real in-arena stills: a = Ticket Band (shipped), b = Big Type (giant centred title, warm palette), c = Ticket Stub (cream ticket strip, cool palette).", "",
                  "| File | Size |", "| --- | --- |"]
        lines += [f"| `{p.relative_to(base).as_posix()}` | {png_size(p)[0]} x {png_size(p)[1]} |" for p in variants] + [""]
    if (base / STORE_DIR / "steam-page.md").exists():
        rows = asset_checklist(plan)
        ready = sum(1 for r in rows if r["ok"])
        lines += ["## Steam store page", "",
                  "- `store/steam-page.md`: copy-paste short description, About This Game, features, tags, requirements and the asset checklist.",
                  "- `store/steam-page.json`: the same copy and the checklist as data.",
                  f"- Checklist right now: {ready} of {len(rows)} store assets ready (screenshots, capsules, icon and trailer).", ""]
    kits = sorted((base / PRESSKIT_DIR).glob("*.zip")) if (base / PRESSKIT_DIR).is_dir() else []
    if kits:
        lines += ["## Press kit", "", "Everything above plus a short press release is zipped by `python tools/dev/marketing.py --pack`:", ""] + [f"- `{p.relative_to(base).as_posix()}`" for p in kits] + [""]
    lines += ["## Posting notes", ""] + [f"- {note}" for note in plan.get("notes", [])] + [""]
    target = base / "README.md"
    target.write_text("\n".join(lines), encoding="utf-8")
    return target

def slugify(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-") or "game"

def press_text(plan: dict) -> str:
    """Short press release / fact sheet written into the press-kit zip."""
    store = plan.get("store", {})
    title = str(store.get("app_name") or plan.get("title", "Game")).strip()
    facts = [f"- Players: {store.get('players', '')}", f"- Languages: {store.get('languages', 'English')}",
             f"- Genres: {', '.join(str(x) for x in store.get('genres', []))}", f"- Tags: {', '.join(str(x) for x in store.get('tags', []))}"]
    assets = ["- capsules/: hero key art (1920 x 1080), every Steam capsule size, library hero, library logo, page background, client icon",
              "- capsule-variants/: A/B test key art and main capsules (a = Ticket Band, b = Big Type, c = Ticket Stub)",
              "- stills/: 1280 x 720 screenshots; stills/hires/: 1920 x 1080 screenshots",
              "- clips/ and showcase*.mp4: gameplay clips and the showcase trailer (16:9, vertical, square)",
              "- store/: copy-paste Steam store page and the same copy as JSON", "- README.md: every file with its suggested caption"]
    lines = [f"{title} — press kit", "=" * (len(title) + 13), "", "About the game", "-" * 14, "",
             str(store.get("short_description", "")).strip(), "", str(store.get("long_description", "")).strip(), "",
             "Features", "--------"] + [f"- {x}" for x in store.get("features", [])] + ["", "Fact sheet", "----------", f"- Game: {title}"] + facts + [
             "", "Assets in this kit", "-------------------"] + assets + ["", "Press contact", "-------------",
             "Add your name, email and website before sending this kit out.", ""]
    return "\n".join(lines)

def pack_press_kit(plan: dict) -> bool:
    """Zip the existing media kit + press release into presskit/<slug>-press-kit.zip."""
    base = output_dir(plan)
    required = (base / STORE_DIR / "steam-page.md", base / CAPSULES_DIR / "keyart-1920x1080.png")
    missing = [p.relative_to(base).as_posix() for p in required if not p.exists()]
    if missing:
        print("pack: cannot build the press kit; missing " + ", ".join(missing) + " (run --only capsules first)")
        return False
    root_name = f"{slugify(str(plan.get('store', {}).get('app_name') or plan.get('title', 'game')))}-press-kit"
    target = base / PRESSKIT_DIR / f"{root_name}.zip"
    target.parent.mkdir(parents=True, exist_ok=True)
    # Refresh the kit README first so the zip lists the press kit itself.
    write_readme(plan, plan.get("shots", []), [base / n for n in ("showcase.mp4", "showcase-vertical.mp4", "showcase-square.mp4") if (base / n).exists()])
    files = [p for p in sorted(base.rglob("*")) if p.is_file() and PRESSKIT_DIR not in p.relative_to(base).parts]
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        payloads = [("press-release.txt", press_text(plan).encode("utf-8"))] + [(p.relative_to(base).as_posix(), p.read_bytes()) for p in files]
        for name, payload in payloads:
            info = zipfile.ZipInfo(f"{root_name}/{name}", date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            archive.writestr(info, payload)
    print(f"pack: {len(payloads)} files -> {target.relative_to(ROOT).as_posix()} ({target.stat().st_size // 1024} KB)")
    return True

def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Record the marketing media kit (stills, clips, montage, variants, Steam art, store page, press kit).")
    parser.add_argument("--plan", default=str(DEFAULT_PLAN), help="marketing plan JSON")
    parser.add_argument("--only", default="", help="comma-separated groups or shot ids (ui, arenas, clips, capsules, variants, store, hires, <id>)")
    parser.add_argument("--hires", action="store_true", help="also capture every selected still at 1920 x 1080 into stills/hires/")
    parser.add_argument("--pack", action="store_true", help="zip the existing kit into presskit/<slug>-press-kit.zip (runs alone unless --only is given)")
    parser.add_argument("--no-clips", action="store_true", help="skip clip shots and the montage")
    parser.add_argument("--no-montage", action="store_true", help="skip showcase.mp4 and its social crops")
    parser.add_argument("--list", action="store_true", help="print the plan and exit")
    args = parser.parse_args(argv)
    plan_path = Path(args.plan)
    plan = load_plan(plan_path if plan_path.is_absolute() else ROOT / plan_path)
    shots: list[dict] = plan.get("shots", [])
    if args.list:
        for shot in shots:
            extra = " ".join(f"{k}={v}" for k, v in shot.get("args", {}).items())
            print(f"{shot['kind']:5} {shot.get('group', 'clips'):6} {shot['id']:26} {extra}")
        print("extra groups: capsules (key art, Steam capsules, icon), variants (A/B capsule test set),")
        print("              store (Steam page text), hires (1920 x 1080 stills), pack (press-kit zip)")
        return 0
    wanted = {token.strip() for token in args.only.split(",") if token.strip()}
    if args.pack and not wanted and not args.hires:
        return 0 if pack_press_kit(plan) else 1
    wants_art = not wanted or CAPSULES_DIR in wanted
    wants_variants = not wanted or "variants" in wanted or VARIANTS_DIR in wanted
    wants_store = not wanted or STORE_DIR in wanted or CAPSULES_DIR in wanted
    only_hires = wanted == {"hires"}
    normal_wanted = wanted - {"hires"}
    plan_hires = bool(plan.get("hires")) or args.hires or "hires" in wanted
    selected = [s for s in shots if not only_hires and not (args.no_clips and s["kind"] == "clip")
                and (not normal_wanted or s["id"] in normal_wanted or s.get("group", "clips") in normal_wanted or s["kind"] in normal_wanted)]
    hires_shots = [s for s in shots if s["kind"] == "still"] if only_hires else ([s for s in selected if s["kind"] == "still"] if plan_hires else [])
    if not selected and not hires_shots and not wants_art and not wants_store and not wants_variants:
        print("marketing: no shots selected")
        return 1
    failures: list[str] = []
    ok_ids: set[str] = set()
    for index, shot in enumerate(selected, start=1):
        if run_shot(plan, shot, index, len(selected)):
            ok_ids.add(shot["id"])
        else:
            failures.append(shot["id"])
    for index, shot in enumerate(hires_shots, start=1):
        if run_shot(plan, shot, index, len(hires_shots), hires=True):
            ok_ids.add(f"hires:{shot['id']}")
        else:
            failures.append(f"hires:{shot['id']}")
    if wants_art and not run_steam_art(plan):
        failures.append(CAPSULES_DIR)
    if wants_variants and not run_variants(plan):
        failures.append(VARIANTS_DIR)
    if wants_store:
        write_store(plan)
        missing = [r["file"] for r in asset_checklist(plan) if not r["ok"]]
        if missing:
            print("store: checklist incomplete (" + str(len(missing)) + "): " + ", ".join(missing))
            failures.append("store-checklist")
    montage: list[Path] = []
    wants_montage = not wanted or any(s["kind"] == "clip" for s in selected)
    if not args.no_montage and not args.no_clips and wants_montage and selected:
        clips = [(s["id"], ROOT / shot_out_dir(plan, s) / f"{s['id']}.mp4") for s in shots
                 if s["kind"] == "clip" and (ROOT / shot_out_dir(plan, s) / f"{s['id']}.mp4").exists()]
        montage = build_showcase(plan, clips)
    base = output_dir(plan)
    existing = [base / n for n in ("showcase.mp4", "showcase-vertical.mp4", "showcase-square.mp4") if (base / n).exists()]
    readme = write_readme(plan, shots, existing)
    if args.pack and not pack_press_kit(plan):
        failures.append(PRESSKIT_DIR)
    print(f"marketing: {len(ok_ids)}/{len(selected) + len(hires_shots)} shots ok, {len(montage)} montage files built, {len(existing)} in the kit, readme {readme.relative_to(ROOT).as_posix()}")
    if failures:
        print("marketing: failed: " + ", ".join(failures))
        return 1
    return 0

if __name__ == "__main__":
    sys.dont_write_bytecode = True
    raise SystemExit(main())
