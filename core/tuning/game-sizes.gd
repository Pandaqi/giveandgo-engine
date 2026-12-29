class_name GameSizes
extends RefCounted
## The one place that defines the game's unit system. One tile (32 px) is the
## base unit and equals one ball diameter. Bodies, gaps and arena sizes are
## derived from it, so every map and every tune value stays in proportion.
## Arenas are 32 x 18 tiles = 1024 x 576 px; the camera shows them at zoom
## 1.25 on a 1280 x 720 screen.

## Base unit: one tile. One ball (radius 16) fits it exactly.
const TILE := 32.0
const ARENA_COLUMNS := 32
const ARENA_ROWS := 18
const BALL_RADIUS := TILE * 0.5
const BALL_DIAMETER := TILE

## Default player collision box: 28 x 28 px, a ~1 tile square. Small players
## and big balls: a ball (32 px across) is wider than the default player, and
## the compact body slips through one-tile gaps the classic body cannot.
const PLAYER_SIZE := Vector2(TILE * 0.875, TILE * 0.875)
## Round player body used for automatic ball kicks: 14 px radius.
const PLAYER_BODY_RADIUS := TILE * 0.4375
## Classic (old prototype) look and body: 22 x 34 px, 1 tile wide and 2 tall.
const PLAYER_CLASSIC_SIZE := Vector2(TILE * 0.6875, TILE * 1.0625)
const PLAYER_CLASSIC_BODY_RADIUS := TILE * 0.46875
## Widest monster body (Shellback 40 x 30, Spitter 32 x 36) plus slack.
const ENEMY_MAX_SIZE := Vector2(TILE * 1.25, TILE * 1.125)

## Smallest opening that is a clear gate: 2 x 2 empty tiles (64 px). The
## heaviest ball is 41.6 px wide and the bulkiest player body is 34 px tall,
## so both pass with room to spare. Validators enforce this on every arena.
const GATE_TILES := 2
## Vertical distance between platform tiers: one full jump (108 px apex).
const TIER_TILES := 3
## Bonus gates float this far from every ball spawn (never triggered for free).
const GATE_CLEARANCE := TILE * 2.5
