class_name ResultColumn
extends RefCounted
## One player column on the results screen: a portrait tinted in the player's
## colour with a title (P1) on top, then one stat per line underneath.

var title: String = ""
var color: Color = Color.WHITE
var portrait: Texture2D
var lines: PackedStringArray = PackedStringArray()


func _init(column_title: String = "", column_color: Color = Color.WHITE, column_portrait: Texture2D = null, column_lines: PackedStringArray = PackedStringArray()) -> void:
	title = column_title
	color = column_color
	portrait = column_portrait
	lines = column_lines
