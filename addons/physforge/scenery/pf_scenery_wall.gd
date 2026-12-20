class_name PFSceneryWall
extends PFDestructibleStructure

## Reusable destructible stone wall prefab.

@export var columns: int = 8
@export var rows: int = 5
@export var brick_size: Vector3 = Vector3(1.35, 0.88, 0.85)
@export var brick_mass: float = 2.0


func _build_structure() -> void:
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.64, 0.61, 0.56)
	stone_mat.roughness = 0.92

	var dark_stone_mat := StandardMaterial3D.new()
	dark_stone_mat.albedo_color = Color(0.50, 0.48, 0.44)
	dark_stone_mat.roughness = 0.95

	var grid: Array = []
	var start_x := -((columns - 1) * brick_size.x) * 0.5

	for r in range(rows):
		var row_arr: Array = []
		var stagger := (brick_size.x * 0.35) if (r % 2 == 1) else 0.0
		for c in range(columns):
			var pos := Vector3(
				start_x + c * brick_size.x + stagger,
				brick_size.y * 0.5 + r * brick_size.y,
				0.0
			)
			var mat := stone_mat if ((r + c) % 2 == 0) else dark_stone_mat
			var brick := _create_box_piece("Brick_%d_%d" % [r, c], pos, brick_size, brick_mass, mat)
			row_arr.append(brick)
		grid.append(row_arr)

	for r in range(rows):
		for c in range(columns):
			var cur: RigidBody3D = grid[r][c]
			if c + 1 < columns:
				_weld_pieces(cur, grid[r][c + 1])
			if r + 1 < rows:
				_weld_pieces(cur, grid[r + 1][c])
