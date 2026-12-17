class_name PFBlockFrame
extends PFContraptionBlock

## Structural block (Wood Frame or Heavy Iron Ballast) with subtle bevel-frame trim.


func _build_procedural_visual(parent: Node3D) -> void:
	super._build_procedural_visual(parent)

	# Add a dark metallic corner band so blocks read clearly in a grid
	var trim := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 0.18, 1.0)
	trim.mesh = box

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = (definition.color * 0.62) if definition != null else Color(0.3, 0.3, 0.3)
	trim_mat.metallic = 0.45
	trim_mat.roughness = 0.5
	trim.material_override = trim_mat
	parent.add_child(trim)
