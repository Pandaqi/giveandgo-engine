#!/usr/bin/env python3
"""Sync the shared giveandgo-engine framework with this game.

This is a thin wrapper around `giveandgo-engine/sync_framework.py`:

    python tools/sync-framework.py push      # game shared files -> framework
    python tools/sync-framework.py status    # list differences
    python tools/sync-framework.py pull [target_dir] [--force] [--project]

The framework repo is cloned into this project as `giveandgo-engine/`.
If that folder is missing, clone it first:

    git clone https://github.com/Pandaqi/giveandgo-engine.git giveandgo-engine
"""
import os
import runpy
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(ROOT, "giveandgo-engine", "sync_framework.py")

if not os.path.isfile(SCRIPT):
    sys.exit(
        "sync-framework: %s not found.\n"
        "Clone the framework into this project first:\n"
        "  git clone https://github.com/Pandaqi/giveandgo-engine.git giveandgo-engine" % SCRIPT
    )

sys.argv[0] = SCRIPT
runpy.run_path(SCRIPT, run_name="__main__")
