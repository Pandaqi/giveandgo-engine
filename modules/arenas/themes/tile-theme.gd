class_name TileTheme
extends Resource
## Look of one arena theme: a 4x5 tile atlas (16 autotile variants, bouncy pad,
## spikes and two decor tiles) plus a 640x360 pixel-art backdrop.

@export var display_name: String = "Theme"
@export var atlas: Texture2D
@export var background: Texture2D
@export var accent: Color = Color(1.0, 0.82, 0.35, 1.0)
