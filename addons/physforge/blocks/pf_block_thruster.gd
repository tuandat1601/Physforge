class_name PFBlockThruster
extends PFContraptionBlock

## Rocket thruster block. Applies forward thrust along local -Z when holding `pf_thrust` (Shift).

@export var thrust_force: float = 115.0

var _flame_mesh: MeshInstance3D = null
var _pulse_time: float = 0.0


func _build_procedural_visual(parent: Node3D) -> void:
	# Thruster barrel pointing along Z
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.44
	cyl.height = 0.92
	body.mesh = cyl
	body.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = definition.color if definition != null else Color(0.9, 0.42, 0.12)
	_base_material.metallic = 0.5
	_base_material.roughness = 0.4
	body.material_override = _base_material
	parent.add_child(body)
	_primary_mesh = body

	# Flame cone (visible when firing, shoots out +Z nozzle)
	_flame_mesh = MeshInstance3D.new()
	var flame := CylinderMesh.new()
	flame.top_radius = 0.32
	flame.bottom_radius = 0.02
	flame.height = 1.35
	_flame_mesh.mesh = flame
	_flame_mesh.position = Vector3(0.0, 0.0, 1.05)
	_flame_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(1.0, 0.65, 0.15)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.45, 0.08)
	flame_mat.emission_energy_multiplier = 3.2
	_flame_mesh.material_override = flame_mat
	_flame_mesh.visible = false
	parent.add_child(_flame_mesh)


func on_simulation_stop() -> void:
	if _flame_mesh != null:
		_flame_mesh.visible = false
	if is_inside_tree():
		get_tree().call_group("pf_directors", "notify_thruster_active", global_position, false)


func on_simulation_physics(delta: float) -> void:
	var firing := get_control_bus().is_thrusting()
	if _flame_mesh != null:
		_flame_mesh.visible = firing
		if firing:
			_pulse_time += delta * 28.0
			var s := 0.9 + sin(_pulse_time) * 0.18
			_flame_mesh.scale = Vector3(1.0, s, 1.0)

	if firing:
		# Push along local -Z
		var force_dir := -global_basis.z
		apply_central_force(force_dir * thrust_force)
		if is_inside_tree():
			get_tree().call_group("pf_directors", "notify_thruster_active", global_position, true)
