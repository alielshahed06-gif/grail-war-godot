extends CharacterBody3D

const SPEED_WALK := 2.6
const SPEED_RUN := 6.2
const ACCEL := 22.0
const GRAVITY := 22.0
const SWING_T := 0.62

@onready var cam: Camera3D = get_parent().get_node("Camera3D")
var yaw := 0.0
var attack_t := 0.0
var swing_id := 0

func _physics_process(delta: float) -> void:
	var input := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	var running := Input.is_action_pressed("dash")
	# on-screen controls feed the same input vector the keyboard does
	var tc := get_parent().get_node_or_null("HUD/TouchControls")
	if tc != null and tc.active:
		if tc.move.length() > 0.12:
			input = tc.move
			if tc.move.length() > 0.82:
				running = true
		if tc.attack_queued:
			tc.attack_queued = false
			_start_swing()
	if demo_walk:
		input = Vector2(0, -1)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var basis_yaw := 0.0
	if cam:
		basis_yaw = cam.global_rotation.y
	var dir: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, basis_yaw)
	var target_speed := SPEED_RUN if running else SPEED_WALK
	if dir.length() > 0.05:
		dir = dir.normalized()
		var target := dir * target_speed
		velocity.x = move_toward(velocity.x, target.x, ACCEL * delta)
		velocity.z = move_toward(velocity.z, target.z, ACCEL * delta)
		yaw = atan2(-dir.x, -dir.z)
	else:
		velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
		velocity.z = move_toward(velocity.z, 0.0, ACCEL * delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	rotation.y = yaw
	if Input.is_action_just_pressed("attack"):
		_start_swing()
	if attack_t > 0.0:
		attack_t += delta
		if attack_t > SWING_T:
			attack_t = 0.0
	# the swing follows the facing captured at the moment the attack starts
	$Swing.visible = attack_t > 0.0
	# a short white pulse so a tap on the attack button is unmistakable
	var fl := get_parent().get_node_or_null("HUD/Flash")
	if fl:
		fl.color = Color(1, 1, 1, 0.22 * (1.0 - attack_t / 0.45)) if attack_t > 0.0 and attack_t < 0.45 else Color(1, 1, 1, 0)
	var p: float = clampf(attack_t / SWING_T, 0.0, 1.0)
	# the blade sweeps across the plane the camera sees, just in front of the body
	$Swing.rotation = Vector3(0.0, yaw, lerpf(1.35, -1.35, p))
	$Swing.position = Vector3(0.34, 0.45, 0.40)

const ALIAS := {
	"LeftShoulder": ["LeftShoulder","shoulder.L"],
	"RightShoulder": ["RightShoulder","shoulder.R"],
	"LeftArm": ["upper_arm.L","LeftUpperArm"],
	"RightArm": ["upper_arm.R","RightUpperArm"],
	"LeftForeArm": ["forearm.L","LeftLowerArm"],
	"RightForeArm": ["forearm.R","RightLowerArm"],
	"LeftUpLeg": ["thigh.L","LeftUpperLeg"],
	"RightUpLeg": ["thigh.R","RightUpperLeg"],
	"LeftLeg": ["shin.L","LeftLowerLeg"],
	"RightLeg": ["shin.R","RightLowerLeg"],
	"LeftFoot": ["foot.L"],
	"RightFoot": ["foot.R"],
	"Spine": ["spine"],
	"Spine1": ["chest"],
	"Spine2": ["upper_chest","chest"],
	"Head": ["head"],
	"Neck": ["neck"],
	"Hips": ["hips"],
}
var char_y_off := 0.0
var base_basis := Basis()
var fit_y := 0.0

var sk: Skeleton3D = null
var bone_idx := {}
var gait_phase := 0.0
var demo_walk := false
var face_cam := false
var orbit := 0.0
var zoom := false
var close_cam := false

func _ready() -> void:
	sk = find_child("Skeleton3D", true, false)
	if sk:
		if sk.find_bone("Hips") != -1:
			_tune_proportions(sk)
		for i in sk.get_bone_count():
			bone_idx[sk.get_bone_name(i)] = i
		for k in ALIAS.keys():
			if not bone_idx.has(k):
				for alt in ALIAS[k]:
					if bone_idx.has(alt):
						bone_idx[k] = bone_idx[alt]
						break
		if not bone_idx.has("Hips"):
			char_y_off = -0.85
		_fit_char()
	call_deferred("_build_forest")
	_make_swing_mesh()
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		if q != null and "walk=1" in str(q):
			demo_walk = true
		if q != null and "face=1" in str(q):
			face_cam = true
		if q != null and "close=1" in str(q):
			close_cam = true
		if q != null and "zoom=1" in str(q):
			zoom = true
		if q != null and "orbit=" in str(q):
			var tail: String = str(q).split("orbit=")[1]
			orbit = float(tail.split("&")[0])

func _tune_proportions(sk: Skeleton3D) -> void:
	# tall, slim, long-limbed anime proportions instead of the base model's chibi build
	var scale_map := {
		"Head": Vector3(0.76, 0.76, 0.76),
		"Neck": Vector3(0.92, 1.06, 0.92),
		"Spine": Vector3(1.0, 1.05, 1.0),
		"Spine1": Vector3(1.0, 1.05, 1.0),
		"LeftUpLeg": Vector3(0.94, 1.34, 0.94),
		"RightUpLeg": Vector3(0.94, 1.34, 0.94),
		"LeftLeg": Vector3(0.92, 1.30, 0.92),
		"RightLeg": Vector3(0.92, 1.30, 0.92),
		"LeftArm": Vector3(0.92, 1.12, 0.92),
		"RightArm": Vector3(0.92, 1.12, 0.92),
		"LeftForeArm": Vector3(0.90, 1.10, 0.90),
		"RightForeArm": Vector3(0.90, 1.10, 0.90),
	}
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if scale_map.has(n):
			sk.set_bone_pose_scale(i, scale_map[n])

func _fit_char() -> void:
	var c := $Char
	for m in c.find_children("*", "MeshInstance3D", true, false):
		var low := String(m.name).to_lower()
		if low.contains("robo") or low.contains("icosphere"):
			m.visible = false
	var inv: Transform3D = c.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible or mi.mesh == null:
			continue
		var a: AABB = inv * mi.global_transform * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
	if first:
		return
	var b := Basis()
	var s := 1.72 / maxf(0.05, box.size.y)
	var flip := Basis()
	var miny := INF
	for ix in 2:
		for iy in 2:
			for iz in 2:
				var corner := box.position + Vector3(box.size.x * ix, box.size.y * iy, box.size.z * iz)
				miny = minf(miny, (flip * corner).y)
	base_basis = Basis(Vector3.UP, PI) * flip.scaled(Vector3(s, s, s))
	fit_y = -miny * s
	c.basis = base_basis
	c.position = Vector3(0, fit_y, 0)
	_apply_toon(c)
	print("FIT size=", box.size, " scale=", s, " y=", fit_y)

func _apply_toon(c: Node3D) -> void:
	var toon: Shader = load("res://toon.gdshader")
	var outline: Shader = load("res://outline.gdshader")
	if toon == null or outline == null:
		return
	for m in c.find_children("*", "MeshInstance3D", true, false):
		if not m.visible or m.mesh == null:
			continue
		# the face features are flat quads: an outline pass turns each of them
		# into a dark rim with skin inside, which reads as a doll mask
		var no_outline: bool = String(m.name).contains("Face")
		for i in m.mesh.get_surface_count():
			var base: Material = m.get_active_material(i)
			var sm := ShaderMaterial.new()
			sm.shader = toon
			if base is BaseMaterial3D and base.albedo_texture != null:
				sm.set_shader_parameter("albedo_tex", base.albedo_texture)
			elif base is BaseMaterial3D:
				sm.set_shader_parameter("tint", base.albedo_color)
			if not no_outline:
				var om := ShaderMaterial.new()
				om.shader = outline
				sm.next_pass = om
			m.set_surface_override_material(i, sm)

func _build_forest() -> void:
	var host := get_parent()
	if host.get_node_or_null("Forest") != null:
		return
	var root := Node3D.new()
	root.name = "Forest"
	host.add_child(root)
	print("FOREST start, host=", host.name)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.09
	trunk.bottom_radius = 0.17
	trunk.height = 3.2
	trunk.radial_segments = 6
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.15, 0.11, 0.09)
	trunk_mat.roughness = 1.0
	var leaf := SphereMesh.new()
	leaf.radius = 1.15
	leaf.height = 1.9
	leaf.radial_segments = 8
	leaf.rings = 5
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.07, 0.15, 0.10)
	leaf_mat.roughness = 1.0
	for i in 95:
		var a := rng.randf() * TAU
		var r := 8.0 + rng.randf() * 24.0
		var pos := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var s := 0.8 + rng.randf() * 0.9
		var t := MeshInstance3D.new()
		t.mesh = trunk
		t.material_override = trunk_mat
		t.position = pos + Vector3(0, 1.6 * s, 0)
		t.scale = Vector3(s, s, s)
		t.rotation.y = rng.randf() * TAU
		root.add_child(t)
		var l := MeshInstance3D.new()
		l.mesh = leaf
		l.material_override = leaf_mat
		l.position = pos + Vector3(0, 3.2 * s + 0.15, 0)
		l.scale = Vector3(s * (0.9 + rng.randf() * 0.5), s * (0.85 + rng.randf() * 0.4), s * (0.9 + rng.randf() * 0.5))
		root.add_child(l)
	var we := host.get_node_or_null("WorldEnvironment")
	if we and we.environment:
		we.environment.fog_enabled = true
		we.environment.fog_light_color = Color(0.42, 0.44, 0.50)
		we.environment.fog_density = 0.018

func _rot(bone: String, ax: float, ay: float, az: float) -> void:
	if sk == null or not bone_idx.has(bone):
		return
	var q := Quaternion(Vector3.RIGHT, ax) * Quaternion(Vector3.UP, ay) * Quaternion(Vector3.BACK, az)
	sk.set_bone_pose_rotation(bone_idx[bone], q)

func _locomotion(delta: float) -> void:
	var spd := Vector2(velocity.x, velocity.z).length()
	if spd < 0.15:
		gait_phase = lerpf(gait_phase, 0.0, delta * 6.0)
		_rot("LeftUpLeg", 0.0, 0.0, 0.02)
		_rot("RightUpLeg", 0.0, 0.0, -0.02)
		_rot("LeftLeg", 0.06, 0.0, 0.0)
		_rot("RightLeg", 0.06, 0.0, 0.0)
		_rot("LeftArm", 0.05, 0.0, 1.15)
		_rot("RightArm", 0.05, 0.0, -1.15)
		_rot("LeftForeArm", -0.18, 0.0, 0.0)
		_rot("RightForeArm", -0.18, 0.0, 0.0)
		_rot("LeftShoulder", 0.0, 0.0, 0.0)
		_rot("RightShoulder", 0.0, 0.0, 0.0)
		_rot("Spine", 0.0, 0.0, 0.0)
		return
	var amp := clampf(spd / 6.2, 0.35, 1.0)
	gait_phase += delta * (4.6 + spd * 1.05)
	var s := sin(gait_phase)
	var c := cos(gait_phase)
	# legs: leading leg reaches, trailing leg pushes, swing leg folds at the knee
	_rot("LeftUpLeg", s * 0.85 * amp, 0.0, 0.03)
	_rot("RightUpLeg", -s * 0.85 * amp, 0.0, -0.03)
	_rot("LeftLeg", maxf(0.0, -s) * 1.25 * amp + 0.06, 0.0, 0.0)
	_rot("RightLeg", maxf(0.0, s) * 1.25 * amp + 0.06, 0.0, 0.0)
	# shoulders lead the arm swing so the whole arm does not move as one piece
	_rot("LeftShoulder", s * 0.12 * amp, 0.0, 0.0)
	_rot("RightShoulder", -s * 0.12 * amp, 0.0, 0.0)
	# arms counter the legs, elbows stay bent like a runner
	_rot("LeftArm", -s * 0.62 * amp, 0.0, 1.05)
	_rot("RightArm", s * 0.62 * amp, 0.0, -1.05)
	_rot("LeftForeArm", -(0.55 + 0.45 * amp), 0.0, 0.0)
	_rot("RightForeArm", -(0.55 + 0.45 * amp), 0.0, 0.0)
	# hips carry the weight: side shift, a little forward lean, and a roll on the feet
	_rot("Hips", 0.05, s * 0.09, s * 0.05)
	_rot("LeftFoot", -s * 0.38 * amp - 0.04, 0.0, 0.0)
	_rot("RightFoot", s * 0.38 * amp - 0.04, 0.0, 0.0)
	# spine leads the turn, head stays level
	_rot("Spine", 0.10 * amp, -s * 0.14 * amp, -s * 0.05)
	_rot("Spine1", 0.04, -s * 0.08 * amp, 0.0)
	_rot("Head", -0.06 - 0.04 * amp, s * 0.05 * amp, 0.0)
	# two bounces per cycle, lowest at contact
	var bob := -0.035 * amp + absf(c) * 0.06 * amp
	$Body.position.y = bob
	$Char.position = Vector3(0, fit_y - 0.8 + bob, 0)

func _process(delta: float) -> void:
	if get_parent().get_node_or_null("Forest") == null:
		_build_forest()
	_locomotion(delta)
	$Char.basis = Basis(Vector3.UP, (PI if face_cam else 0.0)) * base_basis
	var back: Vector3 = Vector3(0, 0, 1).rotated(Vector3.UP, yaw + deg_to_rad(orbit))
	var co := 3.2
	var cu := 1.55
	var cl := 1.05
	if close_cam:
		co = 1.9
		cu = 1.32
		cl = 1.15
	# portrait phones: pull in a little and frame the whole figure, since the
	# vertical fov is fixed the figure keeps its height but the sides are tight
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = vp.x / maxf(1.0, vp.y)
	if zoom:
		co = 0.95
		cu = 1.52
		cl = 1.50
	if aspect < 1.0:
		co *= 0.86
		cu = 1.42
		cl = 1.02
	cam.fov = 60.0 if aspect >= 1.0 else 66.0
	var want: Vector3 = global_position + Vector3(0, cu, 0) + back * co
	cam.global_position = cam.global_position.lerp(want, clampf(delta * 9.0, 0.0, 1.0))
	cam.look_at(global_position + Vector3(0, cl, 0))
	if OS.has_feature("web"):
		var tcx := get_parent().get_node_or_null("HUD/TouchControls")
		var st := {"px": snappedf(global_position.x, 0.01), "pz": snappedf(global_position.z, 0.01),
			"atk": snappedf(attack_t, 0.001), "sid": swing_id,
			"tca": (tcx.active if tcx else false), "mx": snappedf(tcx.move.x, 0.01) if tcx else 0.0,
			"my": snappedf(tcx.move.y, 0.01) if tcx else 0.0,
			"sw": $Swing.visible, "mesh": ($Swing.mesh != null)}
		JavaScriptBridge.eval("window.__state = %s;" % JSON.stringify(st), true)
	var dbg := get_parent().get_node_or_null("HUD/Dbg")
	if dbg:
		dbg.text = "cam %s char %s trees %d" % [str(cam.global_position.snapped(Vector3(0.1,0.1,0.1))), str($Char.scale.snapped(Vector3(0.01,0.01,0.01))), (get_parent().get_node_or_null("Forest").get_child_count() if get_parent().get_node_or_null("Forest") else -1)]

func _start_swing() -> void:
	attack_t = 0.0001
	swing_id += 1

func _make_swing_mesh() -> void:
	# the attack needs something visible on screen: a blade that sweeps in front
	var blade := BoxMesh.new()
	blade.size = Vector3(0.09, 0.95, 0.09)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.90, 0.92, 0.97)
	m.emission_enabled = true
	m.emission = Color(0.62, 0.68, 0.82)
	m.emission_energy_multiplier = 1.2
	$Swing.mesh = blade
	$Swing.material_override = m

func _update_slash(p: float) -> void:
	# ribbon between two radii, swept from the start angle to the current one
	var a0 := -1.30
	var a1: float = lerpf(a0, 1.30, clampf(p, 0.0, 1.0))
	var steps := 18
	_swing_im.clear_surfaces()
	_swing_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in steps + 1:
		var t := float(i) / float(steps)
		var a: float = lerpf(a0, a1, t)
		var r_mid := 0.66
		var half := 0.17 * (1.0 - 0.55 * t)
		var c := Vector3(cos(a), sin(a), 0.0)
		_swing_im.surface_add_vertex(c * (r_mid - half))
		_swing_im.surface_add_vertex(c * (r_mid + half))
	_swing_im.surface_end()
	if _swing_mat:
		_swing_mat.albedo_color = Color(1, 1, 1, 0.95 * (1.0 - 0.75 * clampf(p, 0.0, 1.0)))
