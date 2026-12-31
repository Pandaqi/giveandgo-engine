extends RefCounted
## Banner and finish-band painting for the store art generator (steam-art.gd).
## Kept in its own script so steam-art.gd stays short.
##
## Banners are the series' semi-fantastical "cut-in-side" rectangles: a
## swallowtail notch on both short ends, an ink border, a soft drop shadow, a
## cream pinstripe along the top and bottom edges and ink lettering. No random
## decoration: every detail sits on the banner edge.

const INK := Color(0.05, 0.05, 0.12, 1.0)
const CREAM := Color(1.0, 0.96, 0.86, 0.55)


## Draws one swallowtail banner: shadow, ink border, coloured fill, pinstripes
## and the centred ink label.
static func ribbon(canvas: CanvasItem, bold: Font, ribbon_data: Dictionary) -> void:
	var box: Vector2 = ribbon_data["box"]
	var font_size: int = int(ribbon_data["size"])
	var center: Vector2 = ribbon_data["pos"] as Vector2
	var color: Color = ribbon_data["color"] as Color
	var rect := Rect2(center - box * 0.5, box)
	var notch: float = roundf(minf(box.y * 0.32, 10.0))
	# Soft drop shadow below the banner.
	canvas.draw_colored_polygon(_points(rect.position + Vector2(4.0, 4.0), box, notch), Color(0.0, 0.0, 0.0, 0.36))
	# Ink border grown by 3.5 px around the same swallowtail shape.
	var ink_rect := Rect2(rect.position - Vector2(3.5, 3.5), box + Vector2(7.0, 7.0))
	canvas.draw_colored_polygon(_points(ink_rect.position, ink_rect.size, notch + 3.5), INK)
	canvas.draw_colored_polygon(_points(rect.position, box, notch), color)
	# Cream pinstripes along the top and bottom edges (stitched banner trim).
	var inset := notch * 0.5 + 5.0
	var top_y := rect.position.y + 4.0
	var bottom_y := rect.end.y - 4.0
	canvas.draw_line(Vector2(rect.position.x + inset, top_y), Vector2(rect.end.x - inset, top_y), CREAM, 1.5)
	canvas.draw_line(Vector2(rect.position.x + inset, bottom_y), Vector2(rect.end.x - inset, bottom_y), CREAM, 1.5)
	var text := str(ribbon_data["text"])
	var width := bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	canvas.draw_string(bold, Vector2(rect.position.x + round((box.x - width) * 0.5), center.y + font_size * 0.34),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)


## Swallowtail polygon: left notch cut in, right notch cut in.
static func _points(top_left: Vector2, size: Vector2, notch: float) -> PackedVector2Array:
	var x0 := top_left.x
	var y0 := top_left.y
	var x1 := x0 + size.x
	var y1 := y0 + size.y
	var cy := y0 + size.y * 0.5
	return PackedVector2Array([
		Vector2(x0, y0), Vector2(x1, y0), Vector2(x1 - notch, cy),
		Vector2(x1, y1), Vector2(x0, y1), Vector2(x0 + notch, cy),
	])


## Draws one finish_band.png strip (the simple checker band) at a band entry of
## the layout: y, height, width, colour and flip (bottom edge of a screen).
static func finish_band(canvas: CanvasItem, band_tex: Texture2D, full_w: float, band: Dictionary) -> void:
	if band_tex == null:
		return
	var w := float(band.get("width", full_w))
	var height := float(band["height"])
	var y := float(band["y"])
	if bool(band["flip"]):
		canvas.draw_set_transform(Vector2(0.0, y + height), 0.0, Vector2(w / 1280.0, -height / 24.0))
	else:
		canvas.draw_set_transform(Vector2(0.0, y), 0.0, Vector2(w / 1280.0, height / 24.0))
	canvas.draw_texture_rect(band_tex, Rect2(0.0, 0.0, 1280.0, 24.0), false, band["color"] as Color)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
