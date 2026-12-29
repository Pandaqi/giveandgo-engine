"""Synthesizes all 27 sound effects and encodes them as small mono OGG Vorbis clips.

Samples are synthesized with the Python standard library only, written to a
temporary WAV and then compressed with ffmpeg (libvorbis, quality 4). ffmpeg
must be on PATH; WAV files are never kept in the project because they are far
larger than OGG for the same audio.

Clips live in three folders under core/audio/clips (<= 10 files per folder):
player/ (movement), combat/ (ball, enemies, goals) and meta/ (menus, waves, results).

Encoding is deterministic and idempotent: ffmpeg runs in bitexact mode and the
fresh OGG bytes are compared with the file on disk, so an unchanged clip is
never rewritten (no timestamp or serial-number churn in git).
"""
import math
import os
import random
import shutil
import struct
import subprocess
import tempfile
import wave

SR = 22050
TAU = math.pi * 2.0

PLAYER_CLIPS = ["jump", "land", "dash", "wall-jump", "catch", "throw", "pad"]
COMBAT_CLIPS = ["kick", "bounce", "target", "combo", "combo-break", "hurt", "splat", "clank", "shoot", "boon"]
META_CLIPS = ["join", "start", "victory", "time-up", "game-over", "wave", "wave-clear", "pause", "ui-move", "goal"]


def _buffer(duration):
    return [0.0] * max(1, int(SR * duration))


def _osc(kind, phase):
    if kind == "square":
        return 1.0 if (phase % 1.0) < 0.5 else -1.0
    if kind == "saw":
        return 2.0 * (phase % 1.0) - 1.0
    if kind == "triangle":
        t = phase % 1.0
        return 4.0 * t - 1.0 if t < 0.5 else 3.0 - 4.0 * t
    return math.sin(phase * TAU)


def tone(buf, start, dur, f0, f1=None, kind="sine", vol=0.5, attack=0.004, decay=0.0, release=0.02, vibrato=0.0, vib_hz=18.0):
    f1 = f0 if f1 is None else f1
    i0 = int(start * SR)
    n = int(dur * SR)
    phase = 0.0
    for i in range(n):
        index = i0 + i
        if index >= len(buf):
            break
        t = i / max(1, n - 1)
        freq = f0 + (f1 - f0) * t
        if vibrato > 0.0:
            freq *= 1.0 + vibrato * math.sin(TAU * vib_hz * (i / SR))
        phase += freq / SR
        env = 1.0
        if i < attack * SR:
            env = i / max(1.0, attack * SR)
        if decay > 0.0:
            env *= math.exp(-decay * (i / SR))
        tail = int(release * SR)
        if tail > 0 and i > n - tail:
            env *= (n - i) / float(tail)
        buf[index] += _osc(kind, phase) * vol * env


def noise(buf, start, dur, vol=0.4, decay=14.0, lowpass=0.0, attack=0.003, seed=1):
    rng = random.Random(seed)
    i0 = int(start * SR)
    n = int(dur * SR)
    state = 0.0
    for i in range(n):
        index = i0 + i
        if index >= len(buf):
            break
        sample = rng.uniform(-1.0, 1.0)
        if lowpass > 0.0:
            state += (sample - state) * lowpass
            sample = state
        env = math.exp(-decay * (i / SR))
        if i < attack * SR:
            env *= i / max(1.0, attack * SR)
        buf[index] += sample * vol * env


def mixed(duration, parts):
    buf = _buffer(duration)
    for part in parts:
        part(buf)
    return buf


def _clamp(buf):
    peak = max(1e-6, max(abs(v) for v in buf))
    gain = 0.86 if peak > 0.86 else 1.0
    return [max(-1.0, min(1.0, v * gain)) for v in buf]


def _ffmpeg():
    exe = shutil.which("ffmpeg")
    if exe is None:
        raise RuntimeError("ffmpeg is required on PATH to encode OGG sound clips")
    return exe


def _save(root, folder, name, buf):
    """Encodes one clip and writes it only when its bytes changed; True if written."""
    out_dir = os.path.join(root, "core", "audio", "clips", folder)
    os.makedirs(out_dir, exist_ok=True)
    samples = b"".join(struct.pack("<h", int(v * 32000)) for v in _clamp(buf))
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, name + ".wav")
        with wave.open(wav_path, "wb") as handle:
            handle.setnchannels(1)
            handle.setsampwidth(2)
            handle.setframerate(SR)
            handle.writeframes(samples)
        ogg_path = os.path.join(tmp, name + ".ogg")
        subprocess.run([_ffmpeg(), "-y", "-loglevel", "error", "-i", wav_path,
                        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-c:a", "libvorbis", "-q:a", "4", "-ac", "1", ogg_path], check=True)
        with open(ogg_path, "rb") as handle:
            fresh = handle.read()
    target = os.path.join(out_dir, name + ".ogg")
    if os.path.isfile(target):
        with open(target, "rb") as handle:
            if handle.read() == fresh:
                return False
    with open(target, "wb") as handle:
        handle.write(fresh)
    return True


def _make_player():
    clips = {}
    clips["jump"] = mixed(0.14, [
        lambda b: tone(b, 0.0, 0.13, 340.0, 720.0, "triangle", 0.6, decay=9.0),
        lambda b: tone(b, 0.0, 0.08, 680.0, 1240.0, "sine", 0.18, decay=18.0),
    ])
    clips["land"] = mixed(0.14, [
        lambda b: tone(b, 0.0, 0.12, 150.0, 58.0, "sine", 0.75, decay=16.0),
        lambda b: noise(b, 0.0, 0.08, 0.32, 34.0, lowpass=0.12, seed=11),
    ])
    clips["dash"] = mixed(0.2, [
        lambda b: noise(b, 0.0, 0.18, 0.5, 13.0, lowpass=0.5, seed=3),
        lambda b: tone(b, 0.0, 0.16, 980.0, 280.0, "saw", 0.22, decay=11.0),
    ])
    clips["wall-jump"] = mixed(0.16, [
        lambda b: tone(b, 0.0, 0.15, 280.0, 620.0, "triangle", 0.58, decay=9.0),
        lambda b: noise(b, 0.0, 0.05, 0.3, 40.0, lowpass=0.35, seed=5),
        lambda b: tone(b, 0.03, 0.1, 560.0, 900.0, "sine", 0.2, decay=16.0),
    ])
    clips["catch"] = mixed(0.09, [
        lambda b: tone(b, 0.0, 0.08, 460.0, 820.0, "sine", 0.6, decay=16.0),
        lambda b: tone(b, 0.0, 0.04, 920.0, 1100.0, "triangle", 0.18, decay=30.0),
    ])
    clips["throw"] = mixed(0.12, [
        lambda b: tone(b, 0.0, 0.11, 300.0, 680.0, "saw", 0.42, decay=10.0),
        lambda b: noise(b, 0.0, 0.09, 0.24, 22.0, lowpass=0.4, seed=7),
    ])
    clips["pad"] = mixed(0.3, [
        lambda b: tone(b, 0.0, 0.28, 180.0, 600.0, "triangle", 0.62, decay=6.0, vibrato=0.05, vib_hz=22.0),
        lambda b: tone(b, 0.0, 0.12, 360.0, 1100.0, "sine", 0.2, decay=14.0),
    ])
    return clips


def _make_combat():
    clips = {}
    clips["kick"] = mixed(0.11, [
        lambda b: tone(b, 0.0, 0.1, 280.0, 86.0, "square", 0.38, decay=18.0),
        lambda b: noise(b, 0.0, 0.06, 0.45, 40.0, lowpass=0.4, seed=21),
        lambda b: tone(b, 0.0, 0.07, 720.0, 420.0, "sine", 0.25, decay=22.0),
    ])
    clips["bounce"] = mixed(0.09, [
        lambda b: tone(b, 0.0, 0.08, 230.0, 150.0, "sine", 0.62, decay=20.0),
        lambda b: noise(b, 0.0, 0.03, 0.24, 60.0, lowpass=0.5, seed=23),
    ])
    clips["target"] = mixed(0.26, [
        lambda b: tone(b, 0.0, 0.2, 880.0, None, "triangle", 0.42, decay=11.0),
        lambda b: tone(b, 0.045, 0.2, 1318.5, None, "sine", 0.34, decay=11.0),
        lambda b: tone(b, 0.09, 0.17, 1760.0, None, "sine", 0.26, decay=12.0),
        lambda b: noise(b, 0.0, 0.04, 0.2, 50.0, seed=25),
    ])
    clips["combo"] = mixed(0.3, [
        lambda b: tone(b, 0.0, 0.1, 659.3, None, "triangle", 0.4, decay=10.0),
        lambda b: tone(b, 0.07, 0.1, 880.0, None, "triangle", 0.4, decay=10.0),
        lambda b: tone(b, 0.14, 0.15, 1108.7, None, "triangle", 0.42, decay=9.0),
    ])
    clips["combo-break"] = mixed(0.28, [
        lambda b: tone(b, 0.0, 0.26, 540.0, 190.0, "saw", 0.34, decay=8.0),
        lambda b: tone(b, 0.0, 0.26, 270.0, 95.0, "square", 0.16, decay=8.0),
    ])
    clips["hurt"] = mixed(0.3, [
        lambda b: tone(b, 0.0, 0.28, 520.0, 130.0, "square", 0.38, decay=8.0, vibrato=0.04, vib_hz=26.0),
        lambda b: noise(b, 0.0, 0.12, 0.38, 22.0, lowpass=0.3, seed=31),
        lambda b: tone(b, 0.0, 0.12, 150.0, 64.0, "sine", 0.45, decay=16.0),
    ])
    clips["splat"] = mixed(0.22, [
        lambda b: noise(b, 0.0, 0.2, 0.55, 16.0, lowpass=0.18, seed=37),
        lambda b: tone(b, 0.0, 0.16, 210.0, 62.0, "sine", 0.55, decay=14.0),
        lambda b: noise(b, 0.0, 0.05, 0.35, 50.0, lowpass=0.7, seed=39),
    ])
    clips["clank"] = mixed(0.17, [
        lambda b: tone(b, 0.0, 0.16, 1240.0, None, "sine", 0.36, decay=22.0),
        lambda b: tone(b, 0.0, 0.14, 1870.0, None, "sine", 0.26, decay=26.0),
        lambda b: tone(b, 0.0, 0.1, 2630.0, None, "sine", 0.16, decay=34.0),
        lambda b: noise(b, 0.0, 0.03, 0.3, 70.0, seed=41),
    ])
    clips["shoot"] = mixed(0.15, [
        lambda b: tone(b, 0.0, 0.14, 920.0, 380.0, "square", 0.24, decay=13.0),
        lambda b: tone(b, 0.0, 0.14, 460.0, 190.0, "sine", 0.36, decay=13.0),
    ])
    clips["boon"] = mixed(0.42, [
        lambda b: tone(b, 0.0, 0.16, 1046.5, None, "triangle", 0.36, decay=12.0),
        lambda b: tone(b, 0.06, 0.16, 1318.5, None, "triangle", 0.34, decay=12.0),
        lambda b: tone(b, 0.12, 0.18, 1568.0, None, "triangle", 0.32, decay=11.0),
        lambda b: tone(b, 0.18, 0.22, 2093.0, None, "sine", 0.3, decay=11.0),
    ])
    return clips


def _make_meta():
    clips = {}
    clips["goal"] = mixed(0.45, [
        lambda b: tone(b, 0.0, 0.18, 523.3, None, "triangle", 0.38, decay=9.0),
        lambda b: tone(b, 0.08, 0.18, 659.3, None, "triangle", 0.38, decay=9.0),
        lambda b: tone(b, 0.16, 0.18, 784.0, None, "triangle", 0.38, decay=9.0),
        lambda b: tone(b, 0.24, 0.2, 1046.5, None, "triangle", 0.4, decay=8.0),
    ])
    clips["join"] = mixed(0.22, [
        lambda b: tone(b, 0.0, 0.1, 523.3, None, "triangle", 0.45, decay=10.0),
        lambda b: tone(b, 0.08, 0.13, 784.0, None, "triangle", 0.48, decay=9.0),
    ])
    clips["start"] = mixed(0.4, [
        lambda b: tone(b, 0.0, 0.12, 392.0, None, "triangle", 0.42, decay=9.0),
        lambda b: tone(b, 0.08, 0.12, 523.3, None, "triangle", 0.42, decay=9.0),
        lambda b: tone(b, 0.16, 0.12, 659.3, None, "triangle", 0.42, decay=9.0),
        lambda b: tone(b, 0.24, 0.16, 784.0, None, "triangle", 0.46, decay=8.0),
    ])
    clips["victory"] = mixed(1.0, [
        lambda b: tone(b, 0.0, 0.16, 523.3, None, "triangle", 0.4, decay=8.0),
        lambda b: tone(b, 0.14, 0.16, 659.3, None, "triangle", 0.4, decay=8.0),
        lambda b: tone(b, 0.28, 0.16, 784.0, None, "triangle", 0.4, decay=8.0),
        lambda b: tone(b, 0.42, 0.2, 1046.5, None, "triangle", 0.42, decay=7.0),
        lambda b: tone(b, 0.6, 0.36, 1046.5, None, "triangle", 0.36, decay=6.0),
        lambda b: tone(b, 0.6, 0.36, 1318.5, None, "sine", 0.26, decay=6.0),
        lambda b: tone(b, 0.6, 0.36, 1568.0, None, "sine", 0.22, decay=6.0),
    ])
    clips["time-up"] = mixed(0.85, [
        lambda b: tone(b, 0.0, 0.2, 784.0, None, "square", 0.22, decay=7.0),
        lambda b: tone(b, 0.18, 0.2, 587.3, None, "square", 0.22, decay=7.0),
        lambda b: tone(b, 0.36, 0.2, 440.0, None, "square", 0.22, decay=7.0),
        lambda b: tone(b, 0.54, 0.3, 293.7, None, "square", 0.24, decay=6.0),
    ])
    clips["game-over"] = mixed(1.15, [
        lambda b: tone(b, 0.0, 0.26, 392.0, None, "saw", 0.28, decay=5.0),
        lambda b: tone(b, 0.24, 0.26, 329.6, None, "saw", 0.28, decay=5.0),
        lambda b: tone(b, 0.48, 0.28, 261.6, None, "saw", 0.28, decay=5.0),
        lambda b: tone(b, 0.72, 0.42, 196.0, None, "saw", 0.32, decay=4.0),
        lambda b: tone(b, 0.72, 0.42, 98.0, None, "sine", 0.3, decay=4.0),
    ])
    clips["wave"] = mixed(0.42, [
        lambda b: tone(b, 0.0, 0.38, 196.0, None, "saw", 0.34, decay=5.0, attack=0.03),
        lambda b: tone(b, 0.0, 0.38, 293.7, None, "square", 0.2, decay=5.0, attack=0.03),
        lambda b: tone(b, 0.0, 0.38, 392.0, None, "triangle", 0.24, decay=5.0, attack=0.03),
    ])
    clips["wave-clear"] = mixed(0.55, [
        lambda b: tone(b, 0.0, 0.14, 659.3, None, "triangle", 0.4, decay=9.0),
        lambda b: tone(b, 0.09, 0.14, 784.0, None, "triangle", 0.4, decay=9.0),
        lambda b: tone(b, 0.18, 0.14, 987.8, None, "triangle", 0.4, decay=9.0),
        lambda b: tone(b, 0.27, 0.24, 1318.5, None, "triangle", 0.42, decay=8.0),
    ])
    clips["pause"] = mixed(0.12, [
        lambda b: tone(b, 0.0, 0.1, 660.0, 440.0, "sine", 0.42, decay=12.0),
        lambda b: tone(b, 0.0, 0.06, 330.0, 220.0, "triangle", 0.2, decay=16.0),
    ])
    clips["ui-move"] = mixed(0.07, [
        lambda b: tone(b, 0.0, 0.06, 880.0, 990.0, "sine", 0.42, decay=24.0),
    ])
    return clips


def write_all(root):
    """Writes changed OGG clips and drops stale WAV files; returns (total, written)."""
    _ffmpeg()
    groups = (("player", _make_player(), PLAYER_CLIPS), ("combat", _make_combat(), COMBAT_CLIPS), ("meta", _make_meta(), META_CLIPS))
    total = 0
    written = 0
    for folder, clips, names in groups:
        clip_dir = os.path.join(root, "core", "audio", "clips", folder)
        if os.path.isdir(clip_dir):
            for stale in os.listdir(clip_dir):
                if stale.endswith(".wav") or stale.endswith(".wav.import"):
                    os.remove(os.path.join(clip_dir, stale))
        for name in names:
            if _save(root, folder, name, clips[name]):
                written += 1
            total += 1
    return total, written
