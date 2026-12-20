class_name PFSceneryWatchtower
extends PFDestructibleStructure

## Multi-story medieval watchtower built from timber pillars, floor decks, and stone battlements.
## Collapses dramatically floor-by-floor when lower pillars are rammed or blasted.

@export_range(2, 6, 1) var floors: int = 3
@export var tower_width: float = 3.2
@export var floor_height: float = 2.4
@export var pillar_thickness: float = 0.46
@export var deck_thickness: float = 0.32


func _build_structure() -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.52, 0.34, 0.19)
	wood_mat.roughness = 0.88

	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.66, 0.48, 0.28)
	deck_mat.roughness = 0.84

	var roof_stone_mat := StandardMaterial3D.new()
	roof_stone_mat.albedo_color = Color(0.56, 0.54, 0.50)
	roof_stone_mat.roughness = 0.92

	var half_w := (tower_width - pillar_thickness) * 0.5
	var corner_offsets: Array[Vector2] = [
		Vector2(-half_w, -half_w),
		Vector2(half_w, -half_w),
		Vector2(-half_w, half_w),
		Vector2(half_w, half_w),
	]

	var prev_deck: RigidBody3D = null
	var pillar_h := floor_height - deck_thickness

	for f in range(floors):
		var base_y := f * floor_height
		var pillars: Array[RigidBody3D] = []

		for i in range(corner_offsets.size()):
			var c := corner_offsets[i]
			var p_pos := Vector3(c.x, base_y + pillar_h * 0.5, c.y)
			var p_size := Vector3(pillar_thickness, pillar_h, pillar_thickness)
			var pillar := _create_box_piece("Pillar_F%d_%d" % [f, i], p_pos, p_size, 2.2, wood_mat)
			pillars.append(pillar)
			if prev_deck != null:
				_weld_pieces(prev_deck, pillar, 0.08, 0.16, 7.5)

		# Floor deck slab sitting on top of the 4 pillars
		var deck_y := base_y + pillar_h + deck_thickness * 0.5
		var deck_size := Vector3(tower_width + 0.3, deck_thickness, tower_width + 0.3)
		var deck := _create_box_piece("Deck_F%d" % f, Vector3(0.0, deck_y, 0.0), deck_size, 3.6, deck_mat)
		for pillar in pillars:
			_weld_pieces(pillar, deck, 0.08, 0.16, 7.5)

		prev_deck = deck

	# Top stone battlements around the roof deck
	if prev_deck != null:
		var top_y := floors * floor_height + 0.45
		var merlon_size := Vector3(0.75, 0.85, 0.45)
		var merlon_positions: Array[Vector3] = [
			Vector3(-half_w, top_y, -half_w),
			Vector3(half_w, top_y, -half_w),
			Vector3(-half_w, top_y, half_w),
			Vector3(half_w, top_y, half_w),
		]
		for i in range(merlon_positions.size()):
			var merlon := _create_box_piece("Battlement_%d" % i, merlon_positions[i], merlon_size, 1.5, roof_stone_mat)
			_weld_pieces(prev_deck, merlon, 0.06, 0.14, 5.0)
