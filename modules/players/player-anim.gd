class_name PlayerAnim
extends RefCounted
## Frame indices in the crew pixel-art sprite sheet (tools/art/crew/).

enum Frame {
	IDLE,
	RUN_0,
	RUN_1,
	RUN_2,
	RUN_3,
	JUMP,
	FALL,
	KICK,
	HOLD,
	CHEER,
	DASH,
	HURT,
	THROW,
	CATCH,
	CLING,
	WIN,
	LOSE,
	WAVE,
}

const FRAME_COUNT := 18
const RUN_FRAMES: Array[int] = [Frame.RUN_0, Frame.RUN_1, Frame.RUN_2, Frame.RUN_3]
## The crew sheet has one row of frames per avatar; every Give & Go game uses
## the same 12-avatar roster (tools/art/crew/sheets.py).
const CHARACTER_COUNT := 12
const CHARACTER_NAMES: Array[String] = [
	"Wizard", "Explorer", "Knight", "Dragon", "Ninja", "Pirate",
	"Chef", "Robot", "Astronaut", "Ghost", "Viking", "Mushroom",
]
