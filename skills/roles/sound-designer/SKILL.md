# Skill: Sound designer

## Mission
Make every action audible and satisfying without noise fatigue. All sounds are
procedural, short and readable.

## You own
- `tools/art/audio.py`: synthesizes 27 OGG Vorbis clips. Samples are made with
  the Python standard library only; the final OGG encoding calls `ffmpeg`
  (libvorbis), so no WAV files are kept. Clips are written to
  `core/audio/clips/{player,combat,meta}/`.
- `core/audio/sfx.gd`: clip names.
- Mix levels in `core/tuning/sections/feedback-tune.gd`: `sfx_*_db` values,
  pitch jitter, hit-stop and shake amounts.
- `core/audio/audio-director.gd`: playback and pooling.

## Workflow
1. Change the synth in `tools/art/audio.py`.
2. `python tools/generate-assets.py` (needs `ffmpeg` on PATH)
3. `../engines/godot-v4.8.exe --headless --path . --import`
4. To change volume or pitch feel, edit `tools/authoring/steps/author-tuning.gd` and
   re-run `../engines/godot-v4.8.exe --headless --path . --script res://tools/author-resources.gd`.

## Checklist
- [ ] New event has a clip constant in `Sfx`, a file in `clips/`, a call from
      `FeedbackDirector`, and a `sfx_*_db` field in `FeedbackTune`.
- [ ] Player, ball, monster, gate and meta sounds are distinguishable.
- [ ] No literal volume offsets in scripts; put them in the tune.
- [ ] Clips stay short (well under a second except victory/game over).
