"""Crew animation frames and sheet assembly (12 avatars x 18 frames)."""
import os

from raster import Image
from .paint import FRAME, Geo, finish, streaks, blank
from . import roster_a
from . import roster_b

AVATAR_NAMES = [
    "Wizard", "Explorer", "Knight", "Dragon", "Ninja", "Pirate",
    "Chef", "Robot", "Astronaut", "Ghost", "Viking", "Mushroom",
]
AVATARS = [
    roster_a.wizard, roster_a.explorer, roster_a.knight,
    roster_a.dragon, roster_a.ninja, roster_a.pirate,
    roster_b.chef, roster_b.robot, roster_b.astronaut,
    roster_b.ghost, roster_b.viking, roster_b.mushroom,
]

# Frame order must match PlayerAnim.Frame in modules/players/player-anim.gd.
FRAME_NAMES = [
    "IDLE", "RUN_0", "RUN_1", "RUN_2", "RUN_3", "JUMP", "FALL", "KICK",
    "HOLD", "CHEER", "DASH", "HURT", "THROW", "CATCH", "CLING",
    "WIN", "LOSE", "WAVE",
]
POSES = [
    {"leg_front": (3, 0), "leg_back": (-3, 0), "arm_front": (6, 4), "arm_back": (-6, 4)},
    {"dy": -1, "lean": 1.0, "leg_front": (6, 3), "leg_back": (-6, 1), "arm_front": (-4, 4), "arm_back": (5, 2), "sway": 1},
    {"dy": 0, "lean": 0.5, "leg_front": (2, 2), "leg_back": (-2, 0), "arm_front": (4, 4), "arm_back": (-4, 4), "sway": 0},
    {"dy": -1, "lean": 1.0, "leg_front": (6, 3), "leg_back": (-6, 1), "arm_front": (5, 1), "arm_back": (-4, 4), "sway": -1},
    {"dy": 0, "lean": 0.5, "leg_front": (-1, 0), "leg_back": (3, 2), "arm_front": (-4, 4), "arm_back": (4, 4), "sway": 0},
    {"dy": -1, "lean": 0.5, "leg_front": (3, 3), "leg_back": (-4, 2), "arm_front": (5, -5), "arm_back": (-6, -4), "sway": -1},
    {"dy": 1, "lean": 0.0, "leg_front": (4, 0), "leg_back": (-4, 0), "arm_front": (7, -2), "arm_back": (-7, -1), "sway": 1},
    {"dy": 0, "lean": 1.5, "leg_front": (8, 5), "leg_back": (-5, 0), "arm_front": (7, -2), "arm_back": (-7, 3), "sway": 1},
    {"dy": 0, "lean": 0.5, "leg_front": (3, 0), "leg_back": (-3, 0), "arm_front": (5, -11), "arm_back": (-5, -11)},
    {"dy": -1, "lean": 0.0, "leg_front": (3, 0), "leg_back": (-3, 0), "arm_front": (5, -12), "arm_back": (-6, -12), "eyes": "happy"},
    {"dy": -1, "lean": 2.5, "leg_front": (5, 0), "leg_back": (-8, 3), "arm_front": (8, 0), "arm_back": (-8, 1), "streak": True, "sway": 2},
    {"dy": 1, "lean": -1.5, "leg_front": (5, 0), "leg_back": (-5, 1), "arm_front": (5, -7), "arm_back": (-7, -3), "eyes": "x", "sway": -2},
    {"dy": 0, "lean": 1.2, "leg_front": (5, 1), "leg_back": (-4, 0), "arm_front": (9, -3), "arm_back": (-4, 3), "sway": 1},
    {"dy": 0, "lean": 0.8, "leg_front": (4, 0), "leg_back": (-4, 0), "arm_front": (9, 1), "arm_back": (5, 3), "sway": 1},
    {"dy": 0, "lean": -0.6, "leg_front": (2, 4), "leg_back": (-1, 2), "arm_front": (4, -10), "arm_back": (-2, -8)},
    # 15 WIN: both arms thrown up in a cheer, happy eyes, bouncing stance.
    {"dy": -1, "lean": 0.0, "leg_front": (4, 2), "leg_back": (-4, 2), "arm_front": (6, -15), "arm_back": (-6, -15), "eyes": "happy", "blush": True},
    # 16 LOSE: slumped shoulders, arms hanging low, downcast eyes.
    {"dy": 2, "lean": -1.4, "leg_front": (3, 0), "leg_back": (-3, 0), "arm_front": (3, 9), "arm_back": (-3, 9), "eyes": "sad"},
    # 17 WAVE: one arm raised in a friendly wave, happy eyes.
    {"dy": 0, "lean": 0.4, "leg_front": (3, 0), "leg_back": (-3, 0), "arm_front": (8, -14), "arm_back": (-6, 4), "eyes": "happy", "sway": 1},
]


def render_frame(avatar, pose):
    img = blank()
    g = Geo(pose)
    streaks(img, g, pose)
    avatar(img, g, pose)
    return finish(img)


def make_players_compact():
    """Compact crew sheet: 18 animation frames across, 12 avatars down.

    Each frame is 44 x 44 px; feet rest on y = 36. Team-colour cloth uses
    neutral greys so the game can tint it with the player colour.
    """
    out = Image(FRAME * len(POSES), FRAME * len(AVATARS))
    for row, avatar in enumerate(AVATARS):
        for col, pose in enumerate(POSES):
            out.blit(render_frame(avatar, pose), col * FRAME, row * FRAME, blend=False)
    return out


def write_all(root):
    """Writes the crew sheet under root; returns the list of rewritten files."""
    changed = []
    path = os.path.join(root, "modules", "players", "art", "players-compact.png")
    if make_players_compact().save(path):
        changed.append("players-compact.png")
    return changed
