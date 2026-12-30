#!/usr/bin/env python3
"""Sync the shared giveandgo-engine framework with this game.

This is a thin wrapper around the framework repo's `sync_framework.py`, which
lives next to the game folder in the workspace:

    workspace/
      giveandgo-engine/   the one shared framework git repo
      kickback/           this game (a synced copy of the shared files)
      foodball/           the next game

    python tools/sync-framework.py push      # game shared files -> framework
    python tools/sync-framework.py status    # list differences
    python tools/sync-framework.py pull [target_dir] [--force] [--project]

The framework folder is found through the GIVEANDGO_ENGINE environment
variable, the sibling `../giveandgo-engine`, or a legacy nested
`giveandgo-engine/` folder. If it is missing, clone the framework next to the
game project first:

    git clone https://github.com/Pandaqi/giveandgo-engine.git ../giveandgo-engine
"""
import os
import runpy
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CANDIDATES = [
    os.environ.get("GIVEANDGO_ENGINE", ""),
    os.path.join(os.path.dirname(ROOT), "giveandgo-engine"),
    os.path.join(ROOT, "giveandgo-engine"),
]
SCRIPT = next((os.path.join(c, "sync_framework.py") for c in CANDIDATES if c and os.path.isfile(os.path.join(c, "sync_framework.py"))), "")

if not SCRIPT:
    sys.exit(
        "sync-framework: giveandgo-engine/sync_framework.py not found next to this game.\n"
        "Clone the framework beside the game project first:\n"
        "  git clone https://github.com/Pandaqi/giveandgo-engine.git ../giveandgo-engine"
    )

ARGS = sys.argv[1:]
if ARGS and ARGS[0] in ("push", "status", "pull") and "--game" not in ARGS:
    # push/status need the game root; pull defaults to it when no target is given.
    if ARGS[0] in ("push", "status") or not any(not a.startswith("-") for a in ARGS[1:]):
        ARGS += ["--game", ROOT]

sys.argv = [SCRIPT] + ARGS
runpy.run_path(SCRIPT, run_name="__main__")
