class_name PFBlockExplosive
extends PFContraptionBlock

## Explosive bomb block.
## Detonates manually on `pf_explode` (E) or automatically on high-speed impact,
## applying radial physics impulse and shattering nearby PFBreakableJoint welds.

@export var blast_radius: float = 7.5
@export var blast_impulse: float = 48.0
@export var blast_joint_stress: float = 2.6
@export var impact_detonate_speed: float = 11.0

var _detonated: bool = false
var _prev_velocity: Vector3 = Vector3.ZERO
var _arm_timer: float = 0.0


func _build_procedural_visual(parent: Node3D) -> void:
	var sphere_inst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.46
	sphere.height = 0.92
	sphere_inst.mesh = sphere

	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = definition.color if definition != null else Color(0.82, 0.16, 0.16)
	_base_material.metallic = 0.35
	_base_material.roughness = 0.35
	sphere_inst.material_override = _base_material
	parent.add_child(sphere_inst)
	_primary_mesh = sphere_inst

	# Metallic fuse cap on top
	var cap := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.14
	cyl.bottom_radius = 0.18
	cyl.height = 0.20
	cap.mesh = cyl
	cap.position = Vector3(0.0, 0.46, 0.0)
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.22, 0.22, 0.25)
	cap_mat.metallic = 0.7
	cap.material_override = cap_mat
	parent.add_child(cap)


func on_simulation_start() -> void:
	_detonated = false
	_prev_velocity = Vector3.ZERO
	_arm_timer = 0.0
	visible = true


func on_simulation_stop() -> void:
	_detonated = false
	visible = true


func on_simulation_physics(delta: float) -> void:
	if _detonated:
		return

	_arm_timer += delta

	# Manual / ControlBus trigger
	if get_control_bus().is_explode_triggered():
		detonate()
		return

	# Impact trigger (after 0.5s arming delay so spawn settling doesn't blow it up)
	if _arm_timer > 0.5 and get_contact_count() > 0:
		var delta_v := (linear_velocity - _prev_velocity).length()
		if delta_v >= impact_detonate_speed:
			detonate()
			return

	_prev_velocity = linear_velocity


func detonate() -> void:
	if _detonated:
		return
	_detonated = true

	PFExplosionUtility.trigger_explosion(
		self,
		global_position,
		blast_radius,
		blast_impulse,
		blast_joint_stress,
		self,
		1.0,
		true
	)

	# Hide and disable this bomb until Reset
	visible = false
	freeze = true
	global_position = Vector3(0.0, -500.0, 0.0)
