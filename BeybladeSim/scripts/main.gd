extends Node3D

const Beyblade := preload("res://scripts/beyblade.gd")

@onready var hud: Label = $HUD/Label
@onready var hint: Label = $HUD/Hint

const TIP_MESHES := [
	"res://models/beyblade_tip_1.glb",
	"res://models/beyblade_tip_2.glb",
	"res://models/beyblade_tip_3.glb",
]

var _stadium: Node3D
var _bey_a: RigidBody3D
var _bey_b: RigidBody3D
var _round: int = 0
var _state: String = "READY"
var _mesh_idx: int = 0  # 兩顆共用

func _ready() -> void:
	_spawn_stadium()
	_reset_round()

func _spawn_stadium() -> void:
	var scene: PackedScene = load("res://models/stadium.glb")
	_stadium = scene.instantiate() as Node3D
	# STL 本身碗口已朝上，不需翻轉
	add_child(_stadium)
	_make_static_trimesh(_stadium)
	_add_safety_floor()
	_add_air_walls()

func _add_air_walls() -> void:
	# 碗外圍 8 面圍欄, 防止陀螺彈飛
	var radius := 0.33
	var wall_h := 0.40
	var wall_w := 0.30
	var wall_thick := 0.015
	var n := 8
	for i in range(n):
		var theta := i * TAU / n
		var sb := StaticBody3D.new()
		sb.name = "AirWall_%d" % i
		sb.position = Vector3(cos(theta) * radius, wall_h * 0.5, sin(theta) * radius)
		sb.rotation.y = -theta + PI * 0.5
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(wall_w, wall_h, wall_thick)
		cs.shape = box
		sb.add_child(cs)
		# 高 bounce 把陀螺彈回碗內
		var pm := PhysicsMaterial.new()
		pm.friction = 0.05
		pm.bounce = 0.55
		sb.physics_material_override = pm
		add_child(sb)
		# 可選: 半透明視覺 mesh (按 V 切換)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = box.size
		mi.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.4, 0.8, 1.0, 0.08)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		mi.visible = false
		mi.name = "AirWallVisual"
		sb.add_child(mi)

func _add_safety_floor() -> void:
	# 兜底安全網: 不可見圓盤, 防止 trimesh tunneling 把陀螺漏出去
	var sb := StaticBody3D.new()
	sb.name = "SafetyFloor"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 0.005, 0.9)
	cs.shape = box
	cs.position = Vector3(0, -0.065, 0)  # 略低於碗底 mesh
	sb.add_child(cs)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	pm.bounce = 0.0
	sb.physics_material_override = pm
	add_child(sb)

func _make_static_trimesh(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.create_trimesh_collision()
		print("[stadium] trimesh on %s  AABB=%s" % [mi.name, mi.get_aabb()])
	for child in node.get_children():
		_make_static_trimesh(child)
	_apply_stadium_material(node)

func _apply_stadium_material(node: Node) -> void:
	if node is StaticBody3D:
		var pm := PhysicsMaterial.new()
		pm.friction = 0.35
		pm.bounce = 0.02
		(node as StaticBody3D).physics_material_override = pm
	for child in node.get_children():
		_apply_stadium_material(child)

func _spawn_beyblade(pos: Vector3, color: Color, rpm: float, mesh_res: String, com: Vector3) -> RigidBody3D:
	var bey := RigidBody3D.new()
	bey.set_script(Beyblade)
	bey.color = color
	bey.spin_rpm = rpm
	bey.mesh_path = mesh_res
	bey.com_offset = com
	bey.position = pos
	add_child(bey)
	return bey

func _reset_round() -> void:
	_round += 1
	_state = "READY"
	if is_instance_valid(_bey_a):
		_bey_a.queue_free()
	if is_instance_valid(_bey_b):
		_bey_b.queue_free()
	# RigidBody 中心 y, tip 在其下方 0.010m
	# 碗底斜面接觸高度 ~ -0.025, 所以 RigidBody 中心放 -0.015 → tip 在 -0.025 剛好觸底
	var mesh_res: String = TIP_MESHES[_mesh_idx]
	# com_offset.x/z = 製造不平衡, 控制在 0.05mm 級避免被自己離心力甩飛
	# com_offset.y = 重心高度, 拉高 → 陀螺儀擺動更明顯 (但不能高過 disk 否則翻倒)
	_bey_a = _spawn_beyblade(Vector3(-0.06, 0.0, 0.020), Color(1.0, 0.25, 0.25), 15000.0, mesh_res,
		Vector3(0.00008, 0.012, -0.00003))
	_bey_b = _spawn_beyblade(Vector3(0.06, 0.0, -0.020), Color(0.3, 0.55, 1.0), -15000.0, mesh_res,
		Vector3(-0.00005, 0.012, 0.00007))

func _go() -> void:
	if _state == "FIGHT":
		return
	_state = "FIGHT"
	# 從碗緣高度上方落下, 旋轉後重力負責著陸
	if is_instance_valid(_bey_a):
		_bey_a.launch_from_height(0.10)
	if is_instance_valid(_bey_b):
		_bey_b.launch_from_height(0.10)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_R:
			_reset_round()
		elif k.keycode == KEY_S:
			_go()
		elif k.keycode == KEY_1:
			_mesh_idx = 0
			_reset_round()
		elif k.keycode == KEY_2:
			_mesh_idx = 1
			_reset_round()
		elif k.keycode == KEY_3:
			_mesh_idx = 2
			_reset_round()
		elif k.keycode == KEY_V:
			# 切換空氣牆顯示
			for ch in get_children():
				if ch is StaticBody3D and (ch as Node).name.begins_with("AirWall_"):
					var vis := ch.get_node_or_null("AirWallVisual")
					if vis:
						vis.visible = not vis.visible
		elif k.keycode == KEY_D:
			var vp := get_viewport()
			if vp.debug_draw == Viewport.DEBUG_DRAW_DISABLED:
				vp.debug_draw = Viewport.DEBUG_DRAW_WIREFRAME
			else:
				vp.debug_draw = Viewport.DEBUG_DRAW_DISABLED
		elif k.keycode == KEY_ESCAPE:
			get_tree().quit()

func _process(_delta: float) -> void:
	if hud and is_instance_valid(_bey_a) and is_instance_valid(_bey_b):
		var la := _bey_a.get_angular_momentum().length()
		var lb := _bey_b.get_angular_momentum().length()
		var ca := _bey_a.get_world_com()
		var cb := _bey_b.get_world_com()
		hud.text = "ROUND %d  [%s]  tip%d\nRED  %5.0f rpm  tilt %4.1f°  |L|=%.4f  CoM(%.3f,%.3f,%.3f)\nBLUE %5.0f rpm  tilt %4.1f°  |L|=%.4f  CoM(%.3f,%.3f,%.3f)" % [
			_round, _state, _mesh_idx + 1,
			abs(_bey_a.get_spin_rpm()), _bey_a.get_tilt_deg(), la, ca.x, ca.y, ca.z,
			abs(_bey_b.get_spin_rpm()), _bey_b.get_tilt_deg(), lb, cb.x, cb.y, cb.z,
		]
