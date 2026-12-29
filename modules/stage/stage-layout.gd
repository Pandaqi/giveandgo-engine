class_name StageLayout
extends Resource
## Minimal stage shape shared by campaign levels and the lab sandbox: the
## arena, the ball loadout and the bonus gate placements. LevelSpec extends
## this with waves and level text, so the lab never imports campaign classes.

@export var arena: ArenaSpec
@export var ball_loadout: Array[BallSpec] = []
@export var goals: Array[GoalPlacement] = []
