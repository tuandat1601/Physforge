class_name PFBlockCore
extends PFContraptionBlock

## Indestructible command core of the contraption.
## Clearly marks FRONT (-Z) with a bright cyan headlight bar & top arrow,
## and BACK (+Z) with a red tail-light bar.


func _build_procedural_visual(parent: Node3D) -> void:
	super._build_procedural_visual(parent)

	var front_mat := StandardMaterial3D.new()
	front_mat.albedo_color = Color(0.55, 0.95, 1.0)
	front_mat.emission_enabled = true
	front_mat.emission = Color(0.25, 0.85, 1.0)
	front_mat.emission_energy_multiplier = 2.4

	# Bright FRONT visor / headlight bar on -Z face
	var headlight := MeshInstance3D.new()
	var hl_box := BoxMesh.new()
	hl_box.size = Vector3(0.76, 0.28, 0.10)
	headlight.mesh = hl_box
	headlight.position = Vector3(0.0, 0.14, -0.49)
	headlight.material_override = front_mat
	parent.add_child(headlight)

	# Large top forward chevron arrow pointing toward -Z
	var arrow := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.62, 0.68, 0.16)
	arrow.mesh = prism
	arrow.position = Vector3(0.0, 0.56, -0.05)
	arrow.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	arrow.material_override = front_mat
	parent.add_child(arrow)

	# Red REAR tail-light bar on +Z face so back is unmistakable
	var rear_mat := StandardMaterial3D.new()
	rear_mat.albedo_color = Color(1.0, 0.25, 0.2)
	rear_mat.emission_enabled = true
	rear_mat.emission = Color(1.0, 0.15, 0.1)
	rear_mat.emission_energy_multiplier = 2.0

	var taillight := MeshInstance3D.new()
	var tl_box := BoxMesh.new()
	tl_box.size = Vector3(0.72, 0.20, 0.10)
	taillight.mesh = tl_box
	taillight.position = Vector3(0.0, 0.10, 0.49)
	taillight.material_override = rear_mat
	parent.add_child(taillight)
