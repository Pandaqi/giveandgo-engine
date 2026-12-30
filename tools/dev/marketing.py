#!/usr/bin/env python3
"""Marketing pipeline: record a ready-to-post media kit for the current game.

Reads tools/dev/marketing-plan.json (stills + clips with captions), drives
tools/dev/capture.sh for every shot, builds a showcase montage (16:9 plus
vertical and square crops on a blurred background for social media) and
writes a README.md with captions.

    python tools/dev/marketing.py                # full kit
    python tools/dev/marketing.py --only ui      # only the "ui" stills (no montage)
    python tools/dev/marketing.py --list         # show the plan
    python tools/dev/marketing.py --no-clips     # stills only, no montage

The showcase montage is rebuilt when the selection includes at least one clip
(or when no --only filter is given), using every clip file that exists.

Plan entries:
  id       output file name (no extension)
  kind     "still" (PNG screenshot) or "clip" (H.264 MP4)
  group    "ui" or "arenas" for stills (subfolder of stills/); clips always
           go to clips/
  args     key=value pairs passed to tools/dev/capture.gd (see its header)
  caption  short text used in the README and as a suggested post caption

The folder layout stays tiny (max 10 entries per folder):
  <out>/stills/<group>/<id>.png
  <out>/clips/<id>.mp4
  <out>/showcase.mp4, showcase-vertical.mp4, showcase-square.mp4
  <out>/README.md
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_PLAN = ROOT / "tools" / "dev" / "marketing-plan.json"
CAPTURE = "tools/dev/capture.sh"


def load_plan(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def shot_out_dir(plan: dict, shot: dict) -> str:
    """Output folder of a shot, relative to the project root (POSIX slashes)."""
    base = plan.get("output", "docs/media/marketing").strip("/")
    if shot["kind"] == "clip":
        return f"{base}/clips"
    group = shot.get("group", "arenas")
    return f"{base}/stills/{group}"


def shot_file(plan: dict, shot: dict) -> Path:
    ext = "mp4" if shot["kind"] == "clip" else "png"
    return ROOT / shot_out_dir(plan, shot) / f"{shot['id']}.{ext}"


def shot_files(plan: dict, shot: dict) -> list[Path]:
    """Every file a shot writes: `<id>.png` or `<id>-1.png, <id>-2.png, ...` for
    multi-still shots, or `<id>.mp4` for a clip. Empty when nothing exists yet."""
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
    base = ROOT / plan.get("output", "docs/media/marketing").strip("/")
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


def write_readme(plan: dict, shots: list[dict], montage: list[Path]) -> Path:
    base = ROOT / plan.get("output", "docs/media/marketing").strip("/")
    lines: list[str] = [f"# {plan.get('title', 'Marketing kit')}", ""]
    lines.append("Auto-generated by `python tools/dev/marketing.py` from `tools/dev/marketing-plan.json`.")
    lines.append("Re-run that command after visual changes; do not edit the media files by hand.")
    lines.append("")
    stills = [s for s in shots if s["kind"] == "still"]
    clips = [s for s in shots if s["kind"] == "clip"]
    if stills:
        lines += ["## Stills (1280 x 720 PNG)", "", "| File | Caption |", "| --- | --- |"]
        for shot in stills:
            for path in shot_files(plan, shot):
                rel = path.relative_to(base).as_posix()
                lines.append(f"| `{rel}` | {shot.get('caption', '')} |")
        lines.append("")
    if clips:
        lines += ["## Clips (1280 x 720, 60 fps H.264 MP4)", "", "| File | Caption |", "| --- | --- |"]
        for shot in clips:
            for path in shot_files(plan, shot):
                rel = path.relative_to(base).as_posix()
                lines.append(f"| `{rel}` | {shot.get('caption', '')} |")
        lines.append("")
    if montage:
        lines += ["## Showcase montages", ""]
        for path in montage:
            note = {
                "showcase.mp4": "all clips in a row, 1280 x 720 (Steam page, YouTube, press kits)",
                "showcase-vertical.mp4": "same montage on a blurred 1080 x 1920 background (Shorts, Reels, TikTok)",
                "showcase-square.mp4": "same montage on a blurred 1080 x 1080 background (feed posts)",
            }.get(path.name, "")
            lines.append(f"- `{path.name}`: {note}")
        lines.append("")
    lines += ["## Posting notes", ""]
    lines += [f"- {note}" for note in plan.get("notes", [])]
    lines.append("")
    target = base / "README.md"
    target.write_text("\n".join(lines), encoding="utf-8")
    return target


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Record the marketing media kit (stills, clips, montage).")
    parser.add_argument("--plan", default=str(DEFAULT_PLAN), help="marketing plan JSON")
    parser.add_argument("--only", default="", help="comma-separated groups or shot ids (ui, arenas, clips, <id>)")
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
        return 0
    wanted = {token.strip() for token in args.only.split(",") if token.strip()}
    selected: list[dict] = []
    for shot in shots:
        if args.no_clips and shot["kind"] == "clip":
            continue
        if wanted and shot["id"] not in wanted and shot.get("group", "clips") not in wanted and shot["kind"] not in wanted:
            continue
        selected.append(shot)
    if not selected:
        print("marketing: no shots selected")
        return 1
    failures: list[str] = []
    ok_ids: set[str] = set()
    for index, shot in enumerate(selected, start=1):
        if run_shot(plan, shot, index, len(selected)):
            ok_ids.add(shot["id"])
        else:
            failures.append(shot["id"])
    montage: list[Path] = []
    wants_montage = not wanted or any(shot["kind"] == "clip" for shot in selected)
    if not args.no_montage and not args.no_clips and wants_montage:
        clips: list[tuple[str, Path]] = []
        for shot in shots:
            if shot["kind"] != "clip":
                continue
            path = shot_file(plan, shot)
            # Use every clip that exists, so a partial --only run still builds
            # the full showcase from the whole plan.
            if path.exists():
                clips.append((shot["id"], path))
        montage = build_showcase(plan, clips)
    readme = write_readme(plan, shots, montage)
    print(f"marketing: {len(ok_ids)}/{len(selected)} shots ok, {len(montage)} montage files, readme {readme.relative_to(ROOT).as_posix()}")
    if failures:
        print("marketing: failed shots: " + ", ".join(failures))
        return 1
    return 0


if __name__ == "__main__":
    sys.dont_write_bytecode = True
    raise SystemExit(main())
