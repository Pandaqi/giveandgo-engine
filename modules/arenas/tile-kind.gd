class_name TileKind
extends RefCounted
## The kinds of cells a tile arena can hold. Map characters: '#' solid,
## 'B' bouncy pad, '^' permanent spikes, 'T' timed (pop-up) spikes, '.' empty.

enum Kind {
	EMPTY,
	SOLID,
	BOUNCY,
	SPIKE,
	## Retracted it is solid ground; on its schedule it pops out as SPIKE.
	TIMED_SPIKE,
}

const CHAR_SOLID := "#"
const CHAR_BOUNCY := "B"
const CHAR_SPIKE := "^"
const CHAR_TIMED_SPIKE := "T"
const CHAR_EMPTY := "."
const CHAR_BLANK := " "


## Tile kind for a map character. Unknown characters are EMPTY (ArenaSpec
## validation reports them separately).
static func from_char(character: String) -> int:
	match character:
		CHAR_SOLID:
			return Kind.SOLID
		CHAR_BOUNCY:
			return Kind.BOUNCY
		CHAR_SPIKE:
			return Kind.SPIKE
		CHAR_TIMED_SPIKE:
			return Kind.TIMED_SPIKE
		CHAR_EMPTY, CHAR_BLANK:
			return Kind.EMPTY
	return Kind.EMPTY


## True for the map characters a row may use.
static func is_valid_char(character: String) -> bool:
	return character == CHAR_SOLID or character == CHAR_BOUNCY or character == CHAR_SPIKE \
		or character == CHAR_TIMED_SPIKE or character == CHAR_EMPTY or character == CHAR_BLANK


## True when bodies stand on a tile of this kind (bouncy pads bounce them).
static func is_solid(kind: int) -> bool:
	return kind == Kind.SOLID or kind == Kind.BOUNCY


## True when a tile of this kind is filled for shape rules, autotiling and
## clearance (timed spikes count as filled: they only ever pop out of a floor).
static func is_filled(kind: int) -> bool:
	return is_solid(kind) or kind == Kind.TIMED_SPIKE or kind == Kind.SPIKE
