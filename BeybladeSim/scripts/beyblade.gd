extends RigidBody3D

# 真實陀螺物理擬真:
#  - tip = 矮圓柱 (CylinderShape3D)，提供面接觸 → 摩擦力矩自然消耗 spin
#  - disk = 圓柱，兩顆陀螺互撞面
#  - 手動 inertia: Iyy (自轉軸) > Ixx,Izz → Bullet 自然解 Euler 方程 → 歲差/章動
#  - 不人工壓制 X/Z 角速度，重力扭矩 + tip 接觸面摩擦自然產生陀螺運動
#  - spin 衰減 100% 來自 friction，不用 damp

@export var color: Color = Color(1, 1, 1)
@export var spin_rpm: float = 15000.0
@export var mesh_path: String = "res://models/beyblade_tip_1.glb"
@export var mesh_rotation_deg: Vector3 = Vector3(180, 0, 0)
@export var mesh_y_offset: float = -0.005
@export var com_offset: Vector3 = Vector3(0.0006, 0.004, 0.0)
# com_offset.x/z = 模擬製造不平衡, 偏軸 0.6mm → 高速旋轉產生離心力, 讓陀螺繞圓圈走
# com_offset.y = disk 比 tip 重, 重心在 RigidBody 中心略上方

const DISK_RADIUS := 0.022
const DISK_HEIGHT := 0.012
const TIP_RADIUS := 0.005          # 面接觸半徑 (越大摩擦力矩越強, spin 衰減越快)
const TIP_HEIGHT := 0.002          # 矮圓柱厚度
const TIP_DROP := 0.012            # tip 中心相對 RigidBody 中心向下

const COLLISION_SPIN_LOSS := 0.04  # 碰撞額外動能損失

var _mesh_visual: Node3D
var _spinning: bool = false
var _last_collision_time := 0.0
var _spin_sign: float = 1.0

func _ready() -> void:
	mass = 0.05
	gravity_scale = 1.0
	linear_damp = 0.05         # 幾乎只靠摩擦
	angular_damp = 0.0         # 完全交給物理引擎
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 8
	can_sleep = false

	# 重心: 自設位置 (CUSTOM mode)
	#  - 幾何中心 = RigidBody origin (cylinder shape 中心)
	#  - 真實重心 = disk 比 tip 重, 偏上 (+Y)
	#  - 不平衡偏移 = X/Z 偏軸幾百微米, 自旋產生離心力 → 陀螺在水平面劃圓
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = com_offset

	# 手動 inertia tensor (disk 形狀):
	#   Iyy = 0.5 m r² (自轉軸, 最大)
	#   Ixx = Izz = 0.25 m r² + (1/12) m h²  (傾倒軸, 小)
	# Iyy > Ixx 是陀螺穩定的必要條件
	var iy := 0.5 * mass * DISK_RADIUS * DISK_RADIUS
	var ixz := 0.25 * mass * DISK_RADIUS * DISK_RADIUS + (1.0 / 12.0) * mass * DISK_HEIGHT * DISK_HEIGHT
	inertia = Vector3(ixz, iy, ixz)

	# 陀螺本體摩擦
	var pm := PhysicsMaterial.new()
	pm.friction = 0.22
	pm.bounce = 0.1
	physics_material_override = pm

	# 視覺 mesh
	var mesh_scene: PackedScene = load(mesh_path)
	_mesh_visual = mesh_scene.instantiate()
	_mesh_visual.rotation_degrees = mesh_rotation_deg
	_mesh_visual.position.y = mesh_y_offset
	add_child(_mesh_visual)
	_apply_color(_mesh_visual, color)

	# Tip 面接觸 collider (矮圓柱平躺底部)
	var tip_shape := CylinderShape3D.new()
	tip_shape.radius = TIP_RADIUS
	tip_shape.height = TIP_HEIGHT
	var tip_cs := CollisionShape3D.new()
	tip_cs.shape = tip_shape
	tip_cs.position = Vector3(0, -TIP_DROP, 0)
	add_child(tip_cs)

	# Disk 互撞 collider
	var disk_shape := CylinderShape3D.new()
	disk_shape.radius = DISK_RADIUS
	disk_shape.height = DISK_HEIGHT
	var disk_cs := CollisionShape3D.new()
	disk_cs.shape = disk_shape
	add_child(disk_cs)

	body_entered.connect(_on_body_entered)

func _apply_color(node: Node, c: Color) -> void:
	if node is MeshInstance3D:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		mat.metallic = 0.7
		mat.roughness = 0.25
		(node as MeshInstance3D).material_override = mat
	for child in node.get_children():
		_apply_color(child, c)

func spin_up() -> void:
	_spinning = true
	_spin_sign = sign(spin_rpm) if spin_rpm != 0 else 1.0
	var omega_y := spin_rpm * TAU / 60.0
	angular_velocity = Vector3(0, omega_y, 0)

func launch_from_height(h: float) -> void:
	# 拉繩發射: 抬高 + 旋轉, 重力負責落下到盤子
	global_position.y += h
	linear_velocity = Vector3.ZERO
	spin_up()

func _on_body_entered(_body: Node) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_collision_time < 0.05:
		return
	_last_collision_time = now
	# 碰撞額外動能損耗 (Bullet 對 high-spin 碰撞的動量交換不夠激進, 手動補)
	var av := angular_velocity
	av.y *= (1.0 - COLLISION_SPIN_LOSS)
	angular_velocity = av

func get_spin_rpm() -> float:
	return abs(angular_velocity.y) * 60.0 / TAU

func get_world_com() -> Vector3:
	# 動態世界座標重心 = body transform * local CoM
	return global_transform * center_of_mass

func get_angular_momentum() -> Vector3:
	# L = I · ω (近似, 假設主軸對齊)
	return inertia * angular_velocity

func get_tilt_deg() -> float:
	# 陀螺軸 (body Y) 與世界垂直軸的夾角
	var body_up := global_basis.y.normalized()
	var dot_v := clamp(body_up.dot(Vector3.UP), -1.0, 1.0)
	return rad_to_deg(acos(dot_v))
