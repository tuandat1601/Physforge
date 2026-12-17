class_name PFAspectOverlay
extends CanvasLayer

## Non-destructive framing overlay for composing 16:9 (YouTube), 9:16 (Shorts/Reels),
## or 2.39:1 (Cinema Widescreen) shots directly inside the live viewport.
## Automatically hides itself when recording via Godot Movie Maker unless keep_in_movie is enabled.

signal aspect_mode_changed(mode_name: String)

enum AspectMode {
	FULL_16_9,
	SHORTS_9_16,
	CINEMA_239,
}

@export var active_mode: AspectMode = AspectMode.FULL_16_9
@export var show_rule_of_thirds: bool = true
@export var mask_opacity: float = 0.72
@export var keep_in_movie: bool = false

var _mask_a: ColorRect = null
var _mask_b: ColorRect = null
var _frame_border: ReferenceRect = null


func _ready() -> void:
	layer = 50
	if OS.has_feature("movie") and not keep_in_movie:
		visible = false
		return

	_build_overlay()
	get_viewport().size_changed.connect(_update_layout)
	_update_layout()


func _build_overlay() -> void:
	_mask_a = ColorRect.new()
	_mask_a.color = Color(0.0, 0.0, 0.0, mask_opacity)
	_mask_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mask_a)

	_mask_b = ColorRect.new()
	_mask_b.color = Color(0.0, 0.0, 0.0, mask_opacity)
	_mask_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mask_b)

	_frame_border = ReferenceRect.new()
	_frame_border.border_color = Color(1.0, 0.85, 0.25, 0.75)
	_frame_border.border_width = 2.0
	_frame_border.editor_only = false
	_frame_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame_border)


func get_mode_name() -> String:
	match active_mode:
		AspectMode.FULL_16_9:
			return "16:9 Full"
		AspectMode.SHORTS_9_16:
			return "9:16 Shorts"
		AspectMode.CINEMA_239:
			return "2.39:1 Cinema"
	return "16:9 Full"


func set_aspect_mode(mode: AspectMode) -> void:
	active_mode = mode
	_update_layout()
	aspect_mode_changed.emit(get_mode_name())


func cycle_aspect_mode() -> void:
	var next_idx := (int(active_mode) + 1) % 3
	set_aspect_mode(next_idx as AspectMode)


func _update_layout() -> void:
	if _mask_a == null or _mask_b == null or _frame_border == null:
		return

	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return

	match active_mode:
		AspectMode.FULL_16_9:
			_mask_a.visible = false
			_mask_b.visible = false
			_frame_border.visible = false

		AspectMode.SHORTS_9_16:
			var target_w := minf(vp_size.y * (9.0 / 16.0), vp_size.x)
			var side_w := maxf((vp_size.x - target_w) * 0.5, 0.0)
			_mask_a.visible = true
			_mask_b.visible = true
			_frame_border.visible = true

			_mask_a.position = Vector2.ZERO
			_mask_a.size = Vector2(side_w, vp_size.y)
			_mask_b.position = Vector2(vp_size.x - side_w, 0.0)
			_mask_b.size = Vector2(side_w, vp_size.y)
			_frame_border.position = Vector2(side_w, 0.0)
			_frame_border.size = Vector2(target_w, vp_size.y)

		AspectMode.CINEMA_239:
			var target_h := minf(vp_size.x / 2.39, vp_size.y)
			var bar_h := maxf((vp_size.y - target_h) * 0.5, 0.0)
			_mask_a.visible = true
			_mask_b.visible = true
			_frame_border.visible = true

			_mask_a.position = Vector2.ZERO
			_mask_a.size = Vector2(vp_size.x, bar_h)
			_mask_b.position = Vector2(0.0, vp_size.y - bar_h)
			_mask_b.size = Vector2(vp_size.x, bar_h)
			_frame_border.position = Vector2(0.0, bar_h)
			_frame_border.size = Vector2(vp_size.x, target_h)
