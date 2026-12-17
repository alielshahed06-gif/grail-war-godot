extends CharacterBody3D

const SPEED_WALK := 2.6
const SPEED_RUN := 6.2
const ACCEL := 22.0
const GRAVITY := 22.0

@onready var cam: Camera3D = get_parent().get_node("Camera3D")
var yaw := 0.0
var attack_t := 0.0
var swing_id := 0

func _physics_process(delta: float) -> void:
	var input := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	if demo_walk:
		input = Vector2(0, -1)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var basis_yaw := 0.0
	if cam:
		basis_yaw = cam.global_rotation.y
	var dir: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, basis_yaw)
	var running := Input.is_action_pressed("dash")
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
		attack_t = 0.0001
		swing_id += 1
	if attack_t > 0.0:
		attack_t += delta
		if attack_t > 0.62:
			attack_t = 0.0
	# the swing follows the facing captured at the moment the attack starts
	$Swing.visible = attack_t > 0.0
	$Swing.rotation.y = yaw
	var p: float = clampf(attack_t / 0.62, 0.0, 1.0)
	$Swing.rotation.x = lerpf(-0.9, 1.1, p)
	$Swing.position = Vector3(0, 1.1, 0)

const ALIAS := {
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
var close_cam := false

func _ready() -> void:
	sk = find_child("Skeleton3D", true, false)
	if sk:
		if find_child("Skeleton3D", true, false) and sk.get_bone_count() > 0 and bone_idx.is_empty():
			pass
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
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		if q != null and "walk=1" in str(q):
			demo_walk = true
		if q != null and "face=1" in str(q):
			face_cam = true
		if q != null and "close=1" in str(q):
			close_cam = true

func _tune_proportions(sk: Skeleton3D) -> void:
	# tall, slim, long-limbed anime proportions instead of the base model's chibi build
	var scale_map := {
		"Head": Vector3(0.86, 0.86, 0.86),
		"Neck": Vector3(0.92, 1.06, 0.92),
		"Spine": Vector3(1.0, 1.05, 1.0),
		"Spine1": Vector3(1.0, 1.05, 1.0),
		"LeftUpLeg": Vector3(0.94, 1.20, 0.94),
		"RightUpLeg": Vector3(0.94, 1.20, 0.94),
		"LeftLeg": Vector3(0.92, 1.16, 0.92),
		"RightLeg": Vector3(0.92, 1.16, 0.92),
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
	var box := AABB()
	var first := true
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = mi.transform * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
	if first:
		return
	var b := Basis()
	if box.size.z > box.size.y * 1.2:
		b = Basis(Vector3.RIGHT, -PI * 0.5)
		var t := box.size.y
		box.size.y = box.size.z
		box.size.z = t
		box.position = Vector3(box.position.x, box.position.z, -box.position.y)
	var s := 1.72 / maxf(0.05, box.size.y)
	base_basis = b.scaled(Vector3(s, s, s))
	fit_y = -box.position.y * s
	c.basis = base_basis
	c.position = Vector3(0, fit_y, 0)
	print("FIT size=", box.size, " scale=", s, " y=", fit_y)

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
	# arms counter the legs, elbows stay bent like a runner
	_rot("LeftArm", -s * 0.62 * amp, 0.0, 1.05)
	_rot("RightArm", s * 0.62 * amp, 0.0, -1.05)
	_rot("LeftForeArm", -(0.55 + 0.45 * amp), 0.0, 0.0)
	_rot("RightForeArm", -(0.55 + 0.45 * amp), 0.0, 0.0)
	# spine leads the turn, head stays level
	_rot("Spine", 0.10 * amp, -s * 0.14 * amp, 0.0)
	_rot("Spine1", 0.04, -s * 0.08 * amp, 0.0)
	_rot("Head", -0.06 - 0.04 * amp, s * 0.05 * amp, 0.0)
	# two bounces per cycle, lowest at contact
	var bob := -0.02 * amp + absf(c) * 0.045 * amp
	$Body.position.y = bob
		$Char.position = Vector3(0, fit_y + bob, 0)

func _process(delta: float) -> void:
	_locomotion(delta)
	$Char.basis = Basis(Vector3.UP, (PI if face_cam else 0.0)) * base_basis
	var back: Vector3 = Vector3(0, 0, 1).rotated(Vector3.UP, yaw)
	var co := 4.2
	var cu := 2.05
	var cl := 1.05
	if close_cam:
		co = 1.05
		cu = 1.55
		cl = 1.40
	var want: Vector3 = global_position + Vector3(0, cu, 0) + back * co
	cam.global_position = cam.global_position.lerp(want, clampf(delta * 9.0, 0.0, 1.0))
	cam.look_at(global_position + Vector3(0, cl, 0))
