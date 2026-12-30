class_name Sfx
extends RefCounted
## Names of every sound effect. Each name matches an .ogg clip inside one of
## the clip folders under core/audio/clips.

const JUMP := &"jump"
const LAND := &"land"
const KICK := &"kick"
const BOUNCE := &"bounce"
const PAD := &"pad"
const CATCH := &"catch"
const THROW := &"throw"
const DASH := &"dash"
const WALL_JUMP := &"wall-jump"
const TARGET := &"target"
const COMBO := &"combo"
const COMBO_BREAK := &"combo-break"
const SPLAT := &"splat"
const CLANK := &"clank"
const HURT := &"hurt"
const SHOOT := &"shoot"
const GOAL := &"goal"
const BOON := &"boon"
const JOIN := &"join"
const START := &"start"
const VICTORY := &"victory"
const TIME_UP := &"time-up"
const GAME_OVER := &"game-over"
const WAVE := &"wave"
const WAVE_CLEAR := &"wave-clear"
const PAUSE := &"pause"
const UI_MOVE := &"ui-move"

const ALL: Array[StringName] = [
	JUMP, LAND, KICK, BOUNCE, PAD, CATCH, THROW, DASH, WALL_JUMP,
	TARGET, COMBO, COMBO_BREAK, SPLAT, CLANK, HURT, SHOOT, GOAL, BOON,
	JOIN, START, VICTORY, TIME_UP, GAME_OVER, WAVE, WAVE_CLEAR, PAUSE, UI_MOVE,
]

const CLIP_DIRS: Array[String] = [
	"res://giveandgo-engine/core/audio/clips/player",
	"res://giveandgo-engine/core/audio/clips/combat",
	"res://giveandgo-engine/core/audio/clips/meta",
]
