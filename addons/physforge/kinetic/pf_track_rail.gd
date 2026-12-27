@tool
class_name PFTrackRail
extends Path3D

## Procedural 3D track / pinball wireform rail / U-chute / closed tube built along a Path3D Curve3D.
## Generates smooth low-friction StaticBody3D trimesh colliders and meshes automatically.

enum TrackProfile {
	WIREFORM_RAILS,
	U_CHUTE,
	CLOSED_TUBE,
}

var _profile: TrackProfile = TrackProfile.WIREFORM_RAILS
@export var profile: TrackProfile = TrackProfile.WIREFORM_RAILS:
	get:
		return _profile
	set(value):
		_profile = value
		_schedule_rebuild()

var _inner_radius: float = 0.30
@export_range(0.15, 2.0, 0.01) var inner_radius: float = 0.30:
	get:
		return _inner_radius
	set(value):
		_inner_radius = value
		_schedule_rebuild()

var _wall_thickness: float = 0.045
@export_range(0.015, 0.25, 0.005) var wall_thickness: float = 0.045:
	get:
		return _wall_thickness
	set(value):
		_wall_thickness = value
		_schedule_rebuild()

var _rail_wire_radius: float = 0.032
@export_range(0.015, 0.12, 0.005) var rail_wire_radius: float = 0.032:
	get:
		return _rail_wire_radius
	set(value):
		_rail_wire_radius = value
		_schedule_rebuild()

var _sample_step: float = 0.28
@export_range(0.10, 1.5, 0.02) var sample_step: float = 0.28:
	get:
		return _sample_step
	set(value):
		_sample_step = value
		_schedule_rebuild()

var _track_friction: float = 0.03
@export_range(0.0, 1.0, 0.01) var track_friction: float = 0.03:
	get:
		return _track_friction
	set(value):
		_track_friction = value
		_schedule_rebuild()

var _track_bounce: float = 0.08
@export_range(0.0, 1.0, 0.02) var track_bounce: float = 0.08:
	get:
		return _track_bounce
	set(value):
		_track_bounce = value
		_schedule_rebuild()

var _track_color: Color = Color(0.80, 0.85, 0.92, 1.0)
@export var track_color: Color = Color(0.80, 0.85, 0.92, 1.0):
	get:
		return _track_color
	set(value):
		_track_color = value
		_schedule_rebuild()

var _translucent_tube: bool = true
@export var translucent_tube: bool = true:
	get:
		return _translucent_tube
	set(value):
		_translucent_tube = value
		_schedule_rebuild()

@export_group("Anti-Stuck Flow Assist")
@export var flow_assist_enabled: bool = true
@export_range(0.5, 20.0, 0.25) var flow_min_speed: float = 3.5
@export_range(2.0, 60.0, 1.0) var flow_boost_accel: float = 22.0

var _rebuild_queued: bool = false
var _generated_root: Node3D = null
var _flow_area: Area3D = null


func _ready() -> void:
	if not curve_changed.is_connected(_schedule_rebuild):
		curve_changed.connect(_schedule_rebuild)
	rebuild_track()


func _schedule_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_flush_rebuild")


func _flush_rebuild() -> void:
	_rebuild_queued = false
	if is_inside_tree():
		rebuild_track()


func rebuild_track() -> void:
	if _generated_root != null and is_instance_valid(_generated_root):
		_generated_root.queue_free()
		_generated_root = null

	var existing := get_node_or_null("_PFGeneratedTrack")
	if existing != null:
		existing.queue_free()

	if curve == null or curve.get_point_count() < 2:
		return

	var total_len := curve.get_baked_length()
	if total_len < 0.05:
		return

	var frames := _sample_frames(total_len)
	if frames.size() < 2:
		return

	_generated_root = Node3D.new()
	_generated_root.name = "_PFGeneratedTrack"
	add_child(_generated_root)

	var body := StaticBody3D.new()
	body.name = "TrackBody"
	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = _track_friction
	phys_mat.bounce = _track_bounce
	body.physics_material_override = phys_mat
	_generated_root.add_child(body)

	var visual_mesh := MeshInstance3D.new()
	visual_mesh.name = "TrackMesh"
	_generated_root.add_child(visual_mesh)

	var col_shape := CollisionShape3D.new()
	col_shape.name = "TrackCollider"
	body.add_child(col_shape)

	var visual_st := SurfaceTool.new()
	visual_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_faces := PackedVector3Array()

	match _profile:
		TrackProfile.WIREFORM_RAILS:
			# 4 parallel stainless-steel rails (2 bottom cradling rails + 2 upper guard rails)
			var r_in := _inner_radius
			var rail_offsets: Array[Vector2] = [
				Vector2(-r_in * 0.56, -r_in * 0.78),
				Vector2(r_in * 0.56, -r_in * 0.78),
				Vector2(-r_in * 1.02, 0.08),
				Vector2(r_in * 1.02, 0.08),
			]
			for off in rail_offsets:
				_extrude_tube_along_frames(frames, off, _rail_wire_radius, 6, visual_st, col_faces)
			_build_wireform_ribs(frames, rail_offsets, visual_st)

		TrackProfile.U_CHUTE:
			var pts := _make_u_chute_cross_section(_inner_radius, _wall_thickness)
			_extrude_closed_loop(frames, pts, visual_st, col_faces)

		TrackProfile.CLOSED_TUBE:
			var outer_pts := _make_circle_cross_section(_inner_radius + _wall_thickness, 12)
			var inner_pts := _make_circle_cross_section(_inner_radius, 12)
			# Visual uses outer + inner shell; collider uses inner shell (backface enabled)
			_extrude_closed_loop(frames, outer_pts, visual_st, PackedVector3Array())
			_extrude_closed_loop_inverted(frames, inner_pts, visual_st, col_faces)

	visual_st.generate_normals()
	var arr_mesh := visual_st.commit()
	var mat := _create_track_material()
	if arr_mesh.get_surface_count() > 0:
		arr_mesh.surface_set_material(0, mat)
	visual_mesh.mesh = arr_mesh

	if not col_faces.is_empty():
		var trimesh := ConcavePolygonShape3D.new()
		trimesh.backface_collision = true
		trimesh.set_faces(col_faces)
		col_shape.shape = trimesh

	# Build lightweight runtime Flow Assist Area3D along curve to prevent bodies stalling inside tubes/chutes
	_flow_area = null
	if flow_assist_enabled and not Engine.is_editor_hint():
		_flow_area = Area3D.new()
		_flow_area.name = "_PFFlowArea"
		_flow_area.monitoring = true
		_flow_area.monitorable = false
		var sphere_r := _inner_radius * 0.95
		var shared_sphere := SphereShape3D.new()
		shared_sphere.radius = sphere_r
		var stride := maxi(1, int(round((sphere_r * 1.4) / maxf(_sample_step, 0.08))))
		for i in range(0, frames.size(), stride):
			var sc := CollisionShape3D.new()
			sc.shape = shared_sphere
			sc.position = frames[i].origin
			_flow_area.add_child(sc)
		_generated_root.add_child(_flow_area)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or not flow_assist_enabled:
		return
	if _flow_area == null or not is_instance_valid(_flow_area) or curve == null:
		return
	var total_len := curve.get_baked_length()
	if total_len < 0.2:
		return

	for body in _flow_area.get_overlapping_bodies():
		if not (body is RigidBody3D):
			continue
		var rb := body as RigidBody3D
		if rb.freeze:
			continue
		var local_pos := to_local(rb.global_position)
		var off := curve.get_closest_offset(local_pos)
		var p0 := curve.sample_baked(maxf(0.0, off - 0.08), true)
		var p1 := curve.sample_baked(minf(total_len, off + 0.16), true)
		var local_tan := (p1 - p0)
		if local_tan.length_squared() < 1e-6:
			continue
		var world_tan := (global_basis * local_tan.normalized()).normalized()
		var speed_along := rb.linear_velocity.dot(world_tan)
		if speed_along < flow_min_speed:
			rb.sleeping = false
			rb.apply_central_force(world_tan * (rb.mass * flow_boost_accel))


func _sample_frames(total_len: float) -> Array[Transform3D]:
	var count := maxi(2, int(ceil(total_len / maxf(_sample_step, 0.08))))
	var frames: Array[Transform3D] = []
	var prev_up := Vector3.UP

	for i in range(count + 1):
		var dist := total_len * (float(i) / float(count))
		var pos := curve.sample_baked(dist, true)
		var d_prev := maxf(0.0, dist - 0.05)
		var d_next := minf(total_len, dist + 0.05)
		var forward := (curve.sample_baked(d_next, true) - curve.sample_baked(d_prev, true))
		if forward.length_squared() < 1e-6:
			forward = Vector3.FORWARD
		forward = forward.normalized()

		# Stabilized parallel-transport up vector to prevent sudden 180-deg twists
		var up_ref := prev_up
		if absf(forward.dot(up_ref)) > 0.96:
			up_ref = Vector3.RIGHT if absf(forward.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
		var right := forward.cross(up_ref).normalized()
		var up := right.cross(forward).normalized()
		prev_up = up

		var basis := Basis(right, up, -forward)
		frames.append(Transform3D(basis, pos))

	return frames


func _extrude_tube_along_frames(
	frames: Array[Transform3D],
	offset_2d: Vector2,
	wire_r: float,
	sides: int,
	st: SurfaceTool,
	col_faces: PackedVector3Array
) -> void:
	var ring_local: Array[Vector2] = []
	for s in range(sides):
		var ang := TAU * float(s) / float(sides)
		ring_local.append(offset_2d + Vector2(cos(ang), sin(ang)) * wire_r)
	_extrude_closed_loop(frames, ring_local, st, col_faces)


func _build_wireform_ribs(
	frames: Array[Transform3D],
	rail_offsets: Array[Vector2],
	st: SurfaceTool
) -> void:
	# Add decorative U-shaped cross-ties every ~5 frames
	var stride := maxi(4, int(round(1.4 / maxf(_sample_step, 0.1))))
	var rib_r := _rail_wire_radius * 0.72
	for i in range(0, frames.size(), stride):
		var f := frames[i]
		# Connect outer-left -> bottom-left -> bottom-right -> outer-right
		var order: Array[int] = [2, 0, 1, 3]
		for k in range(order.size() - 1):
			var p0 := f * Vector3(rail_offsets[order[k]].x, rail_offsets[order[k]].y, 0.0)
			var p1 := f * Vector3(rail_offsets[order[k + 1]].x, rail_offsets[order[k + 1]].y, 0.0)
			_add_prism_segment(st, p0, p1, rib_r)


func _add_prism_segment(st: SurfaceTool, p0: Vector3, p1: Vector3, r: float) -> void:
	var dir := p1 - p0
	if dir.length_squared() < 1e-6:
		return
	var fwd := dir.normalized()
	var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var right := fwd.cross(up_ref).normalized() * r
	var up := right.normalized().cross(fwd).normalized() * r
	var dirs: Array[Vector3] = [right, up, -right, -up]
	for s in range(4):
		var n := (s + 1) % 4
		var a0 := p0 + dirs[s]
		var a1 := p0 + dirs[n]
		var b0 := p1 + dirs[s]
		var b1 := p1 + dirs[n]
		_push_quad(st, a0, b0, b1, a1)


func _make_u_chute_cross_section(r: float, t: float) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var arc_steps := 8
	# Inner U arc from right wall top (+r, +0.35*r) through bottom (0, -r) to left wall top (-r, +0.35*r)
	pts.append(Vector2(r, r * 0.45))
	for i in range(arc_steps + 1):
		var ang := lerpf(0.0, -PI, float(i) / float(arc_steps))
		pts.append(Vector2(cos(ang) * r, sin(ang) * r))
	pts.append(Vector2(-r, r * 0.45))
	# Outer rim back to start
	pts.append(Vector2(-(r + t), r * 0.45))
	for i in range(arc_steps + 1):
		var ang := lerpf(-PI, 0.0, float(i) / float(arc_steps))
		pts.append(Vector2(cos(ang) * (r + t), sin(ang) * (r + t)))
	pts.append(Vector2(r + t, r * 0.45))
	return pts


func _make_circle_cross_section(r: float, sides: int) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for s in range(sides):
		var ang := TAU * float(s) / float(sides)
		pts.append(Vector2(cos(ang) * r, sin(ang) * r))
	return pts


func _extrude_closed_loop(
	frames: Array[Transform3D],
	profile_pts: Array[Vector2],
	st: SurfaceTool,
	col_faces: PackedVector3Array
) -> void:
	var n := profile_pts.size()
	for i in range(frames.size() - 1):
		var f0 := frames[i]
		var f1 := frames[i + 1]
		for k in range(n):
			var kn := (k + 1) % n
			var a0 := f0 * Vector3(profile_pts[k].x, profile_pts[k].y, 0.0)
			var a1 := f0 * Vector3(profile_pts[kn].x, profile_pts[kn].y, 0.0)
			var b0 := f1 * Vector3(profile_pts[k].x, profile_pts[k].y, 0.0)
			var b1 := f1 * Vector3(profile_pts[kn].x, profile_pts[kn].y, 0.0)
			_push_quad(st, a0, b0, b1, a1)
			col_faces.append(a0)
			col_faces.append(b0)
			col_faces.append(b1)
			col_faces.append(a0)
			col_faces.append(b1)
			col_faces.append(a1)


func _extrude_closed_loop_inverted(
	frames: Array[Transform3D],
	profile_pts: Array[Vector2],
	st: SurfaceTool,
	col_faces: PackedVector3Array
) -> void:
	var n := profile_pts.size()
	for i in range(frames.size() - 1):
		var f0 := frames[i]
		var f1 := frames[i + 1]
		for k in range(n):
			var kn := (k + 1) % n
			var a0 := f0 * Vector3(profile_pts[k].x, profile_pts[k].y, 0.0)
			var a1 := f0 * Vector3(profile_pts[kn].x, profile_pts[kn].y, 0.0)
			var b0 := f1 * Vector3(profile_pts[k].x, profile_pts[k].y, 0.0)
			var b1 := f1 * Vector3(profile_pts[kn].x, profile_pts[kn].y, 0.0)
			_push_quad(st, a0, a1, b1, b0)
			col_faces.append(a0)
			col_faces.append(a1)
			col_faces.append(b1)
			col_faces.append(a0)
			col_faces.append(b1)
			col_faces.append(b0)


func _push_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	st.add_vertex(p0)
	st.add_vertex(p1)
	st.add_vertex(p2)
	st.add_vertex(p0)
	st.add_vertex(p2)
	st.add_vertex(p3)


func _create_track_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _track_color
	match _profile:
		TrackProfile.WIREFORM_RAILS:
			mat.metallic = 0.90
			mat.roughness = 0.18
		TrackProfile.U_CHUTE:
			mat.metallic = 0.25
			mat.roughness = 0.35
		TrackProfile.CLOSED_TUBE:
			mat.metallic = 0.10
			mat.roughness = 0.15
			if _translucent_tube:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color = Color(_track_color.r, _track_color.g, _track_color.b, 0.38)
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
