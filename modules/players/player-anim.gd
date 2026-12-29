class_name PlayerAnim
extends RefCounted
## Frame indices in the player pixel-art sprite sheet.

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
}

const FRAME_COUNT := 12
const RUN_FRAMES: Array[int] = [Frame.RUN_0, Frame.RUN_1, Frame.RUN_2, Frame.RUN_3]
## The player sheet has one row of frames per playable character.
const CHARACTER_COUNT := 4
const CHARACTER_NAMES: Array[String] = ["Scout", "Knight", "Mage", "Rogue"]
