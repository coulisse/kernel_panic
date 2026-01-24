extends Node2D

@export var instance_count: int = 40
@export var duration: float = 1.2
@export var viewport_size := Vector2i(256, 256)
@export var max_travel: float = 1.6
@export var triangle_size: float = 0.12

func _ready():
	randomize()

func make_triangle_mesh_3d(s: float) -> ArrayMesh:
	var mesh = ArrayMesh.new()
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	var verts = PackedVector3Array([Vector3(-s, -s, 0), Vector3(s, -s, 0), Vector3(0, s, 0)])
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func spawn(global_pos: Vector2, color: Color) -> void:
	# Create a viewport that will render the 3D MultiMesh
	var vp = SubViewport.new()
	vp.name = "Explosion3DViewport"
	vp.size = viewport_size
	# Using default update/usage mode for SubViewport
	add_child(vp)

	# Root 3D node inside the viewport
	var root3 = Node3D.new()
	vp.add_child(root3)

	# Camera
	var cam = Camera3D.new()
	cam.transform = Transform3D(Basis(), Vector3(0, 0, 3))
	cam.fov = 45.0
	root3.add_child(cam)

	# MultiMesh setup
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	# Enable per-instance colors before allocating instances (required by some Godot builds)
	mm.use_colors = true
	mm.instance_count = instance_count
	var mesh = make_triangle_mesh_3d(triangle_size)
	mm.mesh = mesh

	var mmnode = MultiMeshInstance3D.new()
	mmnode.multimesh = mm
	root3.add_child(mmnode)

	# Material for the multimesh: use a simple unshaded StandardMaterial3D
	var mat = StandardMaterial3D.new()
	mat.unshaded = true
	mmnode.material_override = mat

	# Fill instances with per-instance data (store per-instance params for CPU animation)
	var seeds = []
	var angs = []
	var travels = []
	for i in range(instance_count):
		# set default transform for instance (centered)
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		seeds.append(randf())
		angs.append(randf_range(-6.0, 6.0))
		travels.append(randf_range(0.5, 1.0))

	# Enable per-instance colors so set_instance_color works
	mm.use_colors = true

	# Animate instances on CPU: rotate each fragment around its center and move outward
	var elapsed = 0.0
	var last_time = Time.get_ticks_msec() / 1000.0
	while elapsed < duration:
		await get_tree().process_frame
		var now = Time.get_ticks_msec() / 1000.0
		var dt = now - last_time
		last_time = now
		elapsed += dt
		var progress = clamp(elapsed / duration, 0.0, 1.0)
		for i in range(instance_count):
			var seed = seeds[i]
			var angsp = angs[i]
			var travel = travels[i]
			# direction from center
			var ang = seed * TAU
			var dir = Vector3(cos(ang), sin(ang), 0)
			# travel eased
			var ease = progress * progress * (3.0 - 2.0 * progress)
			var offset = dir * travel * ease * max_travel
			# rotation around Z
			var basis = Basis(Vector3(0,0,1), angsp * progress)
			var transform = Transform3D(basis, offset)
			mm.set_instance_transform(i, transform)
			# fade alpha
			var col = color
			col.a = color.a * (1.0 - progress)
			mm.set_instance_color(i, col)

	# small delay to ensure final frame seen
	await get_tree().create_timer(0.1).timeout

	# Sprite2D to show the viewport texture in the 2D world
	var tex = vp.get_texture()
	var spr = Sprite2D.new()
	spr.texture = tex
	spr.centered = true
	spr.global_position = global_pos
	add_child(spr)

	# Timer to clean up
	var t = Timer.new()
	t.one_shot = true
	t.wait_time = duration + 0.2
	add_child(t)
	t.start()
	await t.timeout

	# Free this node (children will be freed automatically). Avoid freeing the SubViewport
	# before the Sprite2D to prevent a leftover black texture showing.
	queue_free()
