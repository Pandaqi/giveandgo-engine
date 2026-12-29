class_name WrapSnap
extends RefCounted
## Physics-interpolation snap for teleports and wrap seams. A node and every
## visual descendant (sprites, ghosts, shadows, held balls) forget their old
## interpolated transform together, so no child sprite smears or flickers
## across the arena for a frame after its parent wraps or is moved.


## Resets physics interpolation on `node` and every Node2D below it.
static func reset(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is Node2D:
		(node as Node2D).reset_physics_interpolation()
	for child in node.get_children():
		reset(child)
