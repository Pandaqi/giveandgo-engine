class_name InputAction
extends RefCounted
## Logical actions every input scheme can bind: four directions (movement and,
## while holding the throw button, 8-way keyboard aim), JUMP, DASH, THROW and
## GRAB. Kicks and dash-catches come from movement. THROW and GRAB are only
## bound in the three- and four-button setups; the two-button setup uses DASH
## for throwing and grabbing.

enum Kind {
	LEFT,
	RIGHT,
	UP,
	DOWN,
	JUMP,
	DASH,
	THROW,
	GRAB,
}
