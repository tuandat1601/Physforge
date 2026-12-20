class_name PFBlockDecoupler
extends PFContraptionBlock

## Mechanical decoupler block. Pressing `pf_detach` (X) snaps all structural joints
## attached to this block and applies a small separation kick.

@export var separation_impulse: float = 8.0

var _has_detached: bool = false


func _build_procedural_visual(parent: Node3D) -> void:
	super._build_procedural_visual(parent)

	# Dark hazard ring around the center
	var band := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.01, 0.28, 1.01)
	band.mesh = box

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.12, 0.12)
	mat.roughness = 0.6
	band.material_override = mat
	parent.add_child(band)


func on_simulation_start() -> void:
	_has_detached = false


func on_simulation_stop() -> void:
	_has_detached = false


func on_simulation_physics(_delta: float) -> void:
	if _has_detached:
		return
	if get_control_bus().is_detach_triggered():
		detach()


func detach() -> void:
	if _has_detached:
		return
	_has_detached = true
	if assembly != null and assembly.has_method("detach_joints_for_block"):
		assembly.detach_joints_for_block(self)
	apply_central_impulse(-global_basis.z * separation_impulse)
