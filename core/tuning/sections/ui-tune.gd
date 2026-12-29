class_name UiTune
extends Resource
## Colors, text sizes and spacing for every menu and HUD element.


@export_group("Colors")
@export var text: Color = Color(1.0, 0.98, 0.94, 1.0)
@export var text_dim: Color = Color(0.79, 0.83, 0.92, 1.0)
@export var panel_border: Color = Color(1.0, 1.0, 1.0, 0.16)
@export var accent: Color = Color(1.0, 0.812, 0.29, 1.0)
@export var good: Color = Color(0.494, 0.949, 0.604, 1.0)
@export var bad: Color = Color(1.0, 0.42, 0.506, 1.0)

@export_group("Text")
@export_range(8, 96, 1) var title_size: int = 64
@export_range(8, 64, 1) var heading_size: int = 30
@export_range(6, 48, 1) var body_size: int = 20
@export_range(6, 48, 1) var small_size: int = 15
@export_range(8, 96, 1) var popup_size: int = 30

@export_group("Layout")
@export_range(4, 80, 1) var panel_padding: int = 20
@export var show_controls_hint: bool = true
