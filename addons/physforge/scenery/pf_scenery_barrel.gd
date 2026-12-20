class_name PFSceneryBarrel
extends Node3D

## Chain-reaction explosive barrel prop.
## Detonates on heavy impact or when caught in another explosion's blast radius,
## triggering nearby PFSceneryBarrels after a short cinematic cascade delay.

@export var barrel_radius: float = 0.42
@export var barrel_height: float = 1.15
@export var barrel_mass: float = 2.6
@export var blast_radius: float = 6.8
@export var blast_impulse: float = 42.0
@export var blast_joint_stress: float = 2.4
@export var impact_detonate_speed: float = 6.2
@export var chain_delay_sec: float = 0.12

var _body: RigidBody3D = null
var _prev_velocity: Vector3 = Vector3.ZERO
var _elapsed: float = 0.0
var _detonated: bool = false
var _chain_countdown: float = -1.0


func _ready() -> void:
	add_to_group("pf_destructible_props")
	add_to_group("pf_explosive_barrels")
	rebuild()


func rebuild() -> void:
	_detonated = false
	_chain_countdown = -1.0
	_elapsed = 0.0
	_prev_velocity = Vector3.ZERO

	if is_instance_valid(_body):
		_body.queue_free()

	_body = RigidBody3D.new()
	_body.name = "BarrelBody"
	_body.mass = barrel_mass
	_body.can_sleep = true
	_body.contact_monitor = true
	_body.max_contacts_reported = 4

	# Visual red barrel + hazard band
	var mesh_inst := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = barrel_radius
	cyl.bottom_radius = barrel_radius
	cyl.height = barrel_height
	cyl.radial_segments = 16
	mesh_inst.mesh = cyl
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.85, 0.14, 0.12)
	red_mat.metallic = 0.35
	red_mat.roughness = 0.38
	mesh_inst.material_override = red_mat
	_body.add_child(mesh_inst)

	var stripe := MeshInstance3D.new()
	var stripe_cyl := CylinderMesh.new()
	stripe_cyl.top_radius = barrel_radius + 0.015
	stripe_cyl.bottom_radius = barrel_radius + 0.015
	stripe_cyl.height = 0.22
	stripe.mesh = stripe_cyl
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.95, 0.78, 0.12)
	stripe_mat.roughness = 0.45
	stripe.material_override = stripe_mat
	_body.add_child(stripe)

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = barrel_radius * 0.96
	shape.height = barrel_height * 0.96
	col.shape = shape
	_body.add_child(col)

	add_child(_body)
	_body.position = Vector3(0.0, barrel_height * 0.5, 0.0)


func get_world_center() -> Vector3:
	return _body.global_position if is_instance_valid(_body) else global_position


func trigger_chain_detonation(delay: float = -1.0) -> void:
	if _detonated or _chain_countdown >= 0.0:
		return
	_chain_countdown = delay if delay >= 0.0 else chain_delay_sec


func _physics_process(delta: float) -> void:
	if _detonated or not is_instance_valid(_body):
		return

	_elapsed += delta
	if _chain_countdown >= 0.0:
		_chain_countdown -= delta
		if _chain_countdown <= 0.0:
			detonate()
		return

	if _elapsed < 0.45:
		_prev_velocity = _body.linear_velocity
		return

	var cur_v := _body.linear_velocity
	if _body.get_contact_count() > 0:
		var dv := (cur_v - _prev_velocity).length()
		if dv >= impact_detonate_speed:
			detonate()
			return
		for other in _body.get_colliding_bodies():
			if other is RigidBody3D:
				var rel := ((other as RigidBody3D).linear_velocity - cur_v).length()
				if rel >= impact_detonate_speed:
					detonate()
					return
	_prev_velocity = cur_v


func detonate() -> void:
	if _detonated or not is_instance_valid(_body):
		return
	_detonated = true

	PFExplosionUtility.trigger_explosion(
		self,
		_body.global_position,
		blast_radius,
		blast_impulse,
		blast_joint_stress,
		_body,
		0.95,
		true
	)

	_body.visible = false
	_body.freeze = true
	_body.global_position = Vector3(0.0, -500.0, 0.0)
