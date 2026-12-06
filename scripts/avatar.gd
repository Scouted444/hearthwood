extends Node3D
## Stylized human character with a jointed rig and procedural, blended animation. Faces +Z.

var profile := {}
var rig: Node3D
var hips: Node3D
var spine: Node3D
var head: Node3D
var head_root: Node3D
var body_mesh: MeshInstance3D
var thigh_l: Node3D
var thigh_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D
var hand_r: Node3D
var tool_node: Node3D
var rod_tip: Node3D
var eyes: Array = []
var tail: Node3D
var name_label: Label3D
var zzz: Label3D
var line_mi: MeshInstance3D
var line_mesh: ImmediateMesh

var speed := 0.0
var airborne := false
var emote := 0
var tool := 0
var action := 0          # 0 none, 2 fishing, 3 sleeping, 4 sitting
var bobber := Vector3.ZERO
var swing_t := 1.0
var is_local := false
var look_yaw := 0.0
var look_pitch := 0.0

const HIP_Y := 0.92
var _t := 0.0
var _walk := 0.0
var _blink := 2.0
var _heart_cd := 0.0
var _shown_tool := -1
var _spd := 0.0
var _was_air := false
var _land := 0.0
var _idle_for := 0.0
var _idle_kind := -1
var _idle_left := 0.0
var _step_sign := 0
var _hip_y := HIP_Y
var _root_tilt := 0.0

func _seg(parent: Node3D, pos: Vector3, length: float, thick: float, c: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	Game.part(pivot, Game.m_capsule, c, Vector3(0, -length * 0.5, 0), Vector3(thick, length * 0.5, thick), Vector3.ZERO, true)
	return pivot

func build(p: Dictionary, show_name: bool = false) -> void:
	profile = p
	for c in get_children():
		c.queue_free()
	eyes.clear()
	tail = null
	tool_node = null
	rod_tip = null
	_shown_tool = -1
	var skin: Color = Game.SKIN[int(p.get("skin", 1)) % Game.SKIN.size()]
	var hair_style := int(p.get("hair", 0)) % Game.HAIRS.size()
	var hair: Color = Game.HAIR_COLORS[int(p.get("hair_color", 1)) % Game.HAIR_COLORS.size()]
	var outfit := int(p.get("outfit", 0)) % Game.OUTFITS.size()
	var ocol: Color = Game.COLORS[int(p.get("outfit_color", 3)) % Game.COLORS.size()]
	var hcol: Color = Game.COLORS[int(p.get("hat_color", 0)) % Game.COLORS.size()]
	var pcol: Color = Game.COLORS[int(p.get("pants", 9)) % Game.COLORS.size()]
	var hat := int(p.get("hat", 0)) % Game.HATS.size()
	var pink := Color("ff9fb2")
	var dark := Color("2b2024")
	var shoe := Color("5a3a2a")
	var cream := Color("f7f3e8")
	var top_col := ocol
	var leg_col := pcol
	var shin_col := pcol
	var short_sleeves := false
	match outfit:
		1:
			top_col = cream if ocol != cream else Color("e86f6f")
			leg_col = ocol
			shin_col = ocol
			short_sleeves = true
		5:
			leg_col = skin
			shin_col = skin
			short_sleeves = true
		6:
			top_col = cream
	rig = Node3D.new()
	rig.scale = Vector3.ONE * 0.92
	add_child(rig)
	hips = Node3D.new()
	hips.position = Vector3(0, HIP_Y, 0)
	rig.add_child(hips)
	Game.part(hips, Game.m_sphere, ocol if outfit == 5 else leg_col, Vector3(0, -0.02, 0), Vector3(0.44, 0.3, 0.3), Vector3.ZERO, true)
	spine = Node3D.new()
	spine.position = Vector3(0, 0.06, 0)
	hips.add_child(spine)
	body_mesh = Game.part(spine, Game.m_sphere, top_col, Vector3(0, 0.24, 0), Vector3(0.5, 0.56, 0.32), Vector3.ZERO, true)
	for sx in [-0.19, 0.19]:
		Game.part(spine, Game.m_sphere, top_col if outfit != 6 else ocol, Vector3(sx, 0.39, 0), Vector3(0.2, 0.16, 0.2), Vector3.ZERO, true)
	Game.part(spine, Game.m_cyl, skin, Vector3(0, 0.52, 0), Vector3(0.12, 0.1, 0.12))
	match outfit:
		0:
			Game.part(spine, Game.m_torus, top_col.lightened(0.25), Vector3(0, 0.47, 0), Vector3(0.22, 0.32, 0.18))
			for i in 2:
				Game.part(spine, Game.m_box, top_col.lightened(0.3), Vector3(0, 0.14 + i * 0.12, 0.145), Vector3(0.26, 0.022, 0.04), Vector3(-8, 0, 0))
		1:
			Game.part(spine, Game.m_box, ocol, Vector3(0, 0.17, 0.14), Vector3(0.26, 0.22, 0.06), Vector3(-6, 0, 0), true)
			for sx in [-0.08, 0.08]:
				Game.part(spine, Game.m_box, ocol, Vector3(sx, 0.36, 0.08), Vector3(0.04, 0.22, 0.04), Vector3(-25, 0, 0))
				Game.part(spine, Game.m_sphere_lo, Color("f2d35c"), Vector3(sx, 0.27, 0.155), Vector3(0.035, 0.035, 0.02))
		2:
			Game.part(spine, Game.m_torus, hcol, Vector3(0, 0.46, 0), Vector3(0.3, 0.6, 0.27), Vector3.ZERO, true)
			Game.part(spine, Game.m_box, hcol, Vector3(0.07, 0.32, 0.15), Vector3(0.08, 0.24, 0.035), Vector3(8, 0, 6), true)
			Game.part(spine, Game.m_box, hcol.darkened(0.15), Vector3(0.07, 0.21, 0.16), Vector3(0.085, 0.03, 0.035), Vector3(8, 0, 6))
		3:
			var bp := ocol.darkened(0.25) if hcol == ocol else hcol
			Game.part(spine, Game.m_box, bp, Vector3(0, 0.26, -0.2), Vector3(0.3, 0.36, 0.15), Vector3.ZERO, true)
			Game.part(spine, Game.m_box, bp.darkened(0.2), Vector3(0, 0.38, -0.26), Vector3(0.31, 0.12, 0.07))
			Game.part(spine, Game.m_box, bp.lightened(0.15), Vector3(0, 0.17, -0.285), Vector3(0.2, 0.11, 0.03))
			for sx in [-0.11, 0.11]:
				Game.part(spine, Game.m_box, bp.darkened(0.3), Vector3(sx, 0.32, 0.0), Vector3(0.035, 0.32, 0.3))
		4:
			Game.part(spine, Game.m_sphere, ocol, Vector3(0, 0.48, -0.14), Vector3(0.34, 0.26, 0.2), Vector3.ZERO, true)
			Game.part(spine, Game.m_box, ocol.darkened(0.15), Vector3(0, 0.1, 0.13), Vector3(0.24, 0.09, 0.03))
			for sx in [-0.05, 0.05]:
				Game.part(spine, Game.m_cyl, cream, Vector3(sx, 0.34, 0.14), Vector3(0.015, 0.14, 0.015))
		5:
			Game.part(hips, Game.m_cone, ocol, Vector3(0, -0.12, 0), Vector3(0.6, 0.42, 0.52), Vector3.ZERO, true)
			Game.part(spine, Game.m_box, ocol.lightened(0.3), Vector3(0, 0.03, 0.12), Vector3(0.3, 0.04, 0.04))
			Game.part(spine, Game.m_sphere_lo, cream, Vector3(0, 0.22, 0.14), Vector3(0.04, 0.04, 0.02))
		6:
			for sx in [-1, 1]:
				Game.part(spine, Game.m_box, ocol, Vector3(sx * 0.13, 0.23, 0.03), Vector3(0.15, 0.5, 0.27), Vector3(0, sx * 14, 0), true)
			Game.part(spine, Game.m_box, ocol.darkened(0.1), Vector3(0, 0.46, -0.06), Vector3(0.34, 0.07, 0.18))
	# legs: thigh -> knee -> shoe
	thigh_l = _seg(hips, Vector3(0.11, -0.05, 0), 0.43, 0.2, leg_col)
	thigh_r = _seg(hips, Vector3(-0.11, -0.05, 0), 0.43, 0.2, leg_col)
	knee_l = _seg(thigh_l, Vector3(0, -0.42, 0), 0.42, 0.17, shin_col)
	knee_r = _seg(thigh_r, Vector3(0, -0.42, 0), 0.42, 0.17, shin_col)
	for kn in [knee_l, knee_r]:
		Game.part(kn, Game.m_sphere, shoe, Vector3(0, -0.42, 0.05), Vector3(0.17, 0.12, 0.3), Vector3.ZERO, true)
		Game.part(kn, Game.m_box, cream, Vector3(0, -0.465, 0.05), Vector3(0.16, 0.03, 0.28))
	# arms: shoulder -> elbow -> hand
	var sleeve := ocol if outfit == 6 else top_col
	arm_l = _seg(spine, Vector3(0.27, 0.39, 0), 0.28, 0.15, sleeve)
	arm_r = _seg(spine, Vector3(-0.27, 0.39, 0), 0.28, 0.15, sleeve)
	var fore := skin if short_sleeves else sleeve
	elbow_l = _seg(arm_l, Vector3(0, -0.27, 0), 0.24, 0.13, fore)
	elbow_r = _seg(arm_r, Vector3(0, -0.27, 0), 0.24, 0.13, fore)
	for el in [elbow_l, elbow_r]:
		Game.part(el, Game.m_sphere, skin, Vector3(0, -0.27, 0.01), Vector3(0.12, 0.13, 0.11), Vector3.ZERO, true)
	hand_r = Node3D.new()
	hand_r.position = Vector3(0, -0.28, 0.02)
	elbow_r.add_child(hand_r)
	# head
	head = Node3D.new()
	head.position = Vector3(0, 0.5, 0)
	spine.add_child(head)
	head_root = Node3D.new()
	head_root.position = Vector3(0, -0.04, 0.01)
	head_root.scale = Vector3.ONE * 0.64
	head.add_child(head_root)
	Game.part(head_root, Game.m_sphere, skin, Vector3(0, 0.33, 0), Vector3(0.8, 0.78, 0.76), Vector3.ZERO, true)
	for sx in [-0.39, 0.39]:
		Game.part(head_root, Game.m_sphere, skin, Vector3(sx, 0.31, 0.0), Vector3(0.1, 0.15, 0.09), Vector3.ZERO, true)
	for sx in [-0.15, 0.15]:
		var e := Game.part(head_root, Game.m_sphere, dark, Vector3(sx, 0.32, 0.345), Vector3(0.1, 0.13, 0.06))
		eyes.append(e)
		Game.part(e, Game.m_sphere_lo, Color.WHITE, Vector3(-0.2 * sign(sx), 0.22, 0.35), Vector3(0.38, 0.3, 0.4), Vector3.ZERO, false, 0.6)
		Game.part(head_root, Game.m_box, hair.darkened(0.25), Vector3(sx, 0.435, 0.355), Vector3(0.11, 0.025, 0.03), Vector3(-15, 0, -sign(sx) * 8))
	for sx in [-0.24, 0.24]:
		Game.part(head_root, Game.m_sphere_lo, pink, Vector3(sx, 0.23, 0.31), Vector3(0.11, 0.06, 0.04))
	Game.part(head_root, Game.m_sphere_lo, skin.darkened(0.12), Vector3(0, 0.26, 0.385), Vector3(0.06, 0.05, 0.05))
	for i in 3:
		var mx := (i - 1) * 0.035
		Game.part(head_root, Game.m_sphere_lo, Color("8a3b3b"), Vector3(mx, 0.185 - absf(mx) * 0.35 + (0.008 if i == 1 else 0.0), 0.365 - absf(mx) * 0.2), Vector3(0.035, 0.022, 0.02))
	# hair
	var covering := hat in [1, 2, 4, 6, 7]
	var hm := Game.m_sphere
	if hair_style == 9:
		Game.part(head_root, hm, hair, Vector3(0, 0.49, -0.05), Vector3(0.84, 0.56, 0.8), Vector3.ZERO, true)
	else:
		Game.part(head_root, hm, hair, Vector3(0, 0.5, -0.05), Vector3(0.88, 0.6, 0.84), Vector3.ZERO, true)
		Game.part(head_root, hm, hair, Vector3(0, 0.36, -0.14), Vector3(0.8, 0.66, 0.52), Vector3.ZERO, true)
		for sx in [-0.36, 0.36]:
			Game.part(head_root, hm, hair, Vector3(sx, 0.4, 0.06), Vector3(0.12, 0.26, 0.2), Vector3.ZERO, true)
	match hair_style:
		1:
			if not covering:
				for i in 6:
					var a := i * TAU / 6.0
					Game.part(head_root, Game.m_cone, hair, Vector3(cos(a) * 0.14, 0.78, sin(a) * 0.14 - 0.02), Vector3(0.14, 0.18, 0.14), Vector3(sin(a) * 30, 0, -cos(a) * 30), true)
			Game.part(head_root, hm, hair, Vector3(0.1, 0.56, 0.3), Vector3(0.3, 0.12, 0.14), Vector3(0, 0, -20), true)
		2:
			Game.part(head_root, hm, hair, Vector3(0, 0.12, -0.18), Vector3(0.84, 1.0, 0.46), Vector3.ZERO, true)
			for sx in [-0.37, 0.37]:
				Game.part(head_root, hm, hair, Vector3(sx, 0.16, 0.06), Vector3(0.17, 0.58, 0.2), Vector3.ZERO, true)
		3:
			Game.part(head_root, hm, hcol if hat == 0 else hair.darkened(0.2), Vector3(0, 0.5, -0.42), Vector3(0.1, 0.1, 0.1))
			tail = Node3D.new()
			tail.position = Vector3(0, 0.5, -0.45)
			head_root.add_child(tail)
			Game.part(tail, hm, hair, Vector3(0, -0.25, -0.05), Vector3(0.2, 0.5, 0.2), Vector3(15, 0, 0), true)
		4:
			for sx in [-0.42, 0.42]:
				Game.part(head_root, hm, hcol, Vector3(sx, 0.42, -0.08), Vector3(0.08, 0.08, 0.08))
				Game.part(head_root, hm, hair, Vector3(sx * 1.08, 0.2, -0.1), Vector3(0.17, 0.42, 0.17), Vector3(0, 0, sign(sx) * 12), true)
		5:
			Game.part(head_root, hm, hair, Vector3(0, 0.33, -0.12), Vector3(0.96, 0.62, 0.86), Vector3.ZERO, true)
		6:
			var pts := [Vector3(0, 0.74, 0), Vector3(0.22, 0.68, 0.12), Vector3(-0.22, 0.68, 0.12), Vector3(0.3, 0.52, -0.12),
				Vector3(-0.3, 0.52, -0.12), Vector3(0, 0.62, -0.28), Vector3(0.2, 0.36, -0.3), Vector3(-0.2, 0.36, -0.3),
				Vector3(0.1, 0.62, 0.28), Vector3(-0.12, 0.64, 0.26), Vector3(0.38, 0.34, -0.05), Vector3(-0.38, 0.34, -0.05)]
			for q in pts:
				if covering and q.y > 0.6:
					continue
				Game.part(head_root, hm, hair, q, Vector3(0.24, 0.24, 0.24), Vector3.ZERO, true)
		7:
			if not covering:
				for sx in [-0.24, 0.24]:
					Game.part(head_root, hm, hair, Vector3(sx, 0.78, -0.06), Vector3(0.24, 0.24, 0.24), Vector3.ZERO, true)
		8:
			if not covering:
				for i in 7:
					var a2 := i * TAU / 7.0
					Game.part(head_root, Game.m_cone, hair, Vector3(cos(a2) * 0.17, 0.76, sin(a2) * 0.17 - 0.03), Vector3(0.12, 0.3, 0.12), Vector3(sin(a2) * 40, 0, -cos(a2) * 40), true)
			Game.part(head_root, Game.m_cone, hair, Vector3(0.05, 0.6, 0.33), Vector3(0.12, 0.22, 0.1), Vector3(70, 0, 15), true)
		_:
			pass
	# hat
	match hat:
		1:
			Game.part(head_root, Game.m_sphere, hcol, Vector3(0, 0.55, -0.03), Vector3(0.94, 0.62, 0.9), Vector3(-8, 0, 0), true)
			Game.part(head_root, Game.m_torus, hcol.darkened(0.15), Vector3(0, 0.52, -0.02), Vector3(0.95, 0.5, 0.91), Vector3(-8, 0, 0))
			Game.part(head_root, Game.m_sphere, Color("fffaf2"), Vector3(0, 0.9, -0.08), Vector3(0.18, 0.18, 0.18), Vector3.ZERO, true)
		2:
			Game.part(head_root, Game.m_cyl, Color("e8c977"), Vector3(0, 0.64, 0), Vector3(1.35, 0.04, 1.35), Vector3(-6, 0, 0), true)
			Game.part(head_root, Game.m_cyl, Color("e8c977"), Vector3(0, 0.77, -0.02), Vector3(0.68, 0.28, 0.68), Vector3(-6, 0, 0), true)
			Game.part(head_root, Game.m_cyl, hcol, Vector3(0, 0.69, -0.01), Vector3(0.7, 0.07, 0.7), Vector3(-6, 0, 0))
		3:
			Game.part(head_root, Game.m_cyl, Color("5a8f3e"), Vector3(0, 0.84, 0), Vector3(0.03, 0.2, 0.03))
			Game.part(head_root, Game.m_sphere, Color("7cc47f"), Vector3(0.12, 0.95, 0), Vector3(0.26, 0.05, 0.14), Vector3(0, 0, 25), true)
		4:
			Game.part(head_root, Game.m_sphere, hcol, Vector3(0, 0.64, 0), Vector3(1.1, 0.56, 1.1), Vector3.ZERO, true)
			for d in [Vector3(0.2, 0.84, 0.25), Vector3(-0.28, 0.78, 0.1), Vector3(0.05, 0.9, -0.15), Vector3(0.33, 0.72, -0.2)]:
				Game.part(head_root, Game.m_sphere_lo, Color("fffaf2"), d, Vector3(0.12, 0.08, 0.12))
		5:
			for i in 9:
				var a3 := i * TAU / 9.0
				var fc: Color = hcol if i % 2 == 0 else Color("fff1a8")
				Game.part(head_root, Game.m_sphere, fc, Vector3(cos(a3) * 0.4, 0.7, sin(a3) * 0.4 - 0.03), Vector3(0.14, 0.12, 0.14), Vector3.ZERO, true)
		6:
			Game.part(head_root, Game.m_cyl, hcol, Vector3(0, 0.66, 0), Vector3(1.15, 0.04, 1.15), Vector3.ZERO, true)
			Game.part(head_root, Game.m_cone, hcol, Vector3(0.04, 1.04, -0.05), Vector3(0.66, 0.8, 0.66), Vector3(-10, 0, -10), true)
			Game.part(head_root, Game.m_sphere_lo, Color("ffe27a"), Vector3(0.0, 0.94, 0.25), Vector3(0.1, 0.1, 0.04), Vector3.ZERO, false, 1.5)
		7:
			Game.part(head_root, Game.m_pot, hcol, Vector3(0, 0.72, 0), Vector3(0.72, 0.32, 0.72), Vector3(180, 0, 0), true)
			Game.part(head_root, Game.m_cyl, hcol.darkened(0.1), Vector3(0, 0.6, 0), Vector3(1.05, 0.04, 1.05), Vector3.ZERO, true)
		8:
			for sx in [-0.14, 0.14]:
				Game.part(head_root, Game.m_sphere, hcol, Vector3(0.3 + sx, 0.72, 0.05), Vector3(0.2, 0.14, 0.08), Vector3(0, -30, sx * 200), true)
			Game.part(head_root, Game.m_sphere, hcol.darkened(0.15), Vector3(0.3, 0.72, 0.06), Vector3(0.09, 0.09, 0.09))
	# fishing line
	line_mesh = ImmediateMesh.new()
	line_mi = MeshInstance3D.new()
	line_mi.mesh = line_mesh
	line_mi.top_level = true
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(1, 1, 1, 0.8)
	line_mi.material_override = lm
	add_child(line_mi)
	if show_name:
		name_label = Label3D.new()
		name_label.text = str(p.get("name", "Friend"))
		name_label.position = Vector3(0, 2.15, 0)
		name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_label.font_size = 40
		name_label.outline_size = 12
		name_label.pixel_size = 0.005
		name_label.modulate = Color("fff6e6")
		name_label.outline_modulate = Color("4a3426")
		name_label.no_depth_test = true
		add_child(name_label)
	zzz = Label3D.new()
	zzz.text = "z Z z"
	zzz.position = Vector3(0, 1.2, 0)
	zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	zzz.font_size = 48
	zzz.outline_size = 10
	zzz.pixel_size = 0.006
	zzz.modulate = Color("cfe3ff")
	zzz.visible = false
	add_child(zzz)

func _set_tool(t: int) -> void:
	if t == _shown_tool:
		return
	_shown_tool = t
	if tool_node:
		tool_node.queue_free()
		tool_node = null
	rod_tip = null
	if t == 0 or hand_r == null:
		return
	tool_node = Node3D.new()
	hand_r.add_child(tool_node)
	var handle := Color("9a6a3f")
	match t:
		1:
			Game.part(tool_node, Game.m_cyl, handle, Vector3(0, 0, 0.25), Vector3(0.05, 0.6, 0.05), Vector3(90, 0, 0), true)
			Game.part(tool_node, Game.m_box, Color("c8ccd0"), Vector3(0, 0.08, 0.5), Vector3(0.04, 0.2, 0.16), Vector3.ZERO, true)
		2:
			Game.part(tool_node, Game.m_cyl, handle, Vector3(0, 0, 0.25), Vector3(0.05, 0.6, 0.05), Vector3(90, 0, 0), true)
			Game.part(tool_node, Game.m_cone, Color("aeb3b8"), Vector3(0, 0.12, 0.52), Vector3(0.06, 0.22, 0.06), Vector3.ZERO, true)
			Game.part(tool_node, Game.m_cone, Color("aeb3b8"), Vector3(0, -0.12, 0.52), Vector3(0.06, 0.22, 0.06), Vector3(180, 0, 0), true)
		3:
			Game.part(tool_node, Game.m_cyl, Color("c99a65"), Vector3(0, 0.3, 0.55), Vector3(0.035, 1.3, 0.035), Vector3(60, 0, 0), true)
			Game.part(tool_node, Game.m_cyl, Color("6b5244"), Vector3(0, 0.02, 0.1), Vector3(0.08, 0.1, 0.08), Vector3(0, 0, 90))
			rod_tip = Node3D.new()
			rod_tip.position = Vector3(0, 0.62, 1.1)
			tool_node.add_child(rod_tip)

func swing() -> void:
	swing_t = 0.0

func _rotj(n: Node3D, target: Vector3, f: float) -> void:
	n.rotation = n.rotation.lerp(target, f)

func _process(delta: float) -> void:
	if hips == null:
		return
	_t += delta
	_set_tool(tool)
	_spd = lerpf(_spd, speed, minf(1.0, delta * 10.0))
	var k := clampf(_spd / 3.2, 0.0, 1.0)
	var r := clampf((_spd - 4.6) / 1.8, 0.0, 1.0)
	var grounded := not airborne
	var stride := 1.5 + r * 0.9
	if _spd > 0.2 and grounded:
		_walk += delta * _spd / stride * TAU
	var ph := _walk
	# landing squash
	if _was_air and grounded:
		_land = 1.0
		if is_local and _spd < 9.0:
			Sfx.play("step", 0.8)
			_dust()
	_was_air = airborne
	_land = maxf(0.0, _land - delta * 4.0)
	# idle actions
	var busy := k > 0.1 or airborne or emote != 0 or action != 0 or swing_t < 1.0
	if busy:
		_idle_for = 0.0
		_idle_kind = -1
	else:
		_idle_for += delta
		if _idle_kind < 0 and _idle_for > 7.0 and randf() < delta * 0.25:
			_idle_kind = randi() % 4
			_idle_left = [3.5, 2.6, 2.2, 2.4][_idle_kind]
		if _idle_kind >= 0:
			_idle_left -= delta
			if _idle_left <= 0.0:
				_idle_kind = -1
				_idle_for = 0.0
	var breathe := sin(_t * 1.7)
	# ---------------- base: walk / run / idle
	var thl := Vector3(-sin(ph) * (0.6 + 0.3 * r) * k, 0, 0.03)
	var thr := Vector3(sin(ph) * (0.6 + 0.3 * r) * k, 0, -0.03)
	var knl := Vector3(maxf(0.0, cos(ph)) * (1.0 + 0.6 * r) * k + 0.06, 0, 0)
	var knr := Vector3(maxf(0.0, -cos(ph)) * (1.0 + 0.6 * r) * k + 0.06, 0, 0)
	var arl := Vector3(sin(ph) * (0.5 + 0.5 * r) * k + 0.04 * breathe * (1.0 - k), 0, 0.1 + 0.02 * breathe)
	var arr := Vector3(-sin(ph) * (0.5 + 0.5 * r) * k + 0.04 * breathe * (1.0 - k), 0, -0.1 - 0.02 * breathe)
	var ell := Vector3(-(0.22 + 1.0 * r) - 0.12 * k, 0, 0)
	var elr := Vector3(-(0.22 + 1.0 * r) - 0.12 * k, 0, 0)
	var spn := Vector3(0.04 * k + 0.22 * r + 0.015 * breathe, sin(ph) * 0.14 * k, 0)
	var hipr := Vector3(0, -sin(ph) * 0.1 * k, sin(ph) * 0.05 * k + sin(_t * 0.5) * 0.025 * (1.0 - k))
	var hy := HIP_Y - 0.025 * k - 0.03 * r + cos(2.0 * ph) * (0.025 + 0.04 * r) * k
	var hd := Vector3(look_pitch - spn.x * 0.6, look_yaw - spn.y * 0.8, sin(_t * 0.9) * 0.03)
	var tilt := 0.0
	# idle flavour
	match _idle_kind:
		0:
			hd.y += sin((3.5 - _idle_left) * 2.0) * 0.8
			hd.x += 0.1
		1:
			var s := sin(clampf((2.6 - _idle_left) / 2.6, 0.0, 1.0) * PI)
			arl = arl.lerp(Vector3(-0.2, 0, 2.7), s)
			arr = arr.lerp(Vector3(-0.2, 0, -2.7), s)
			ell = ell.lerp(Vector3(-0.3, 0, 0), s)
			elr = elr.lerp(Vector3(-0.3, 0, 0), s)
			spn.x -= 0.18 * s
			hd.x -= 0.3 * s
			hy += 0.03 * s
		2:
			arr = Vector3(-2.1, 0, -0.75)
			elr = Vector3(-1.9 + sin(_t * 14.0) * 0.15, 0, 0)
			hd.z = 0.18
			hd.x += 0.1
		3:
			knr = Vector3(0.25 + absf(sin(_t * 8.0)) * 0.25, 0, 0)
			thr = Vector3(-0.15, 0, -0.03)
			arl = Vector3(0.1, 0, 0.45)
			arr = Vector3(0.1, 0, -0.45)
			ell = Vector3(-1.4, 0, 0)
			elr = Vector3(-1.4, 0, 0)
	# airborne
	if airborne:
		thl = Vector3(-0.7, 0, 0.08)
		thr = Vector3(-0.2, 0, -0.08)
		knl = Vector3(1.2, 0, 0)
		knr = Vector3(0.7, 0, 0)
		arl = Vector3(-0.4, 0, 1.0)
		arr = Vector3(-0.4, 0, -1.0)
		ell = Vector3(-0.5, 0, 0)
		elr = Vector3(-0.5, 0, 0)
		spn.x = 0.12
	if _land > 0.0:
		hy -= 0.14 * _land
		knl.x += 0.55 * _land
		knr.x += 0.55 * _land
		thl.x -= 0.4 * _land
		thr.x -= 0.4 * _land
		spn.x += 0.15 * _land
	# actions
	match action:
		2:
			arr = Vector3(-1.05, 0.0, -0.05)
			elr = Vector3(-0.45, 0, 0)
			arl = Vector3(-0.85, 0, -0.35)
			ell = Vector3(-1.2, 0, 0)
			spn.x = 0.06 + breathe * 0.01
			hd.x = 0.15
		3:
			tilt = -1.5
			hy = HIP_Y
			thl = Vector3(0, 0, 0.04)
			thr = Vector3(0, 0, -0.04)
			knl = Vector3(0.1, 0, 0)
			knr = Vector3(0.1, 0, 0)
			arl = Vector3(0.1, 0, 0.18)
			arr = Vector3(0.1, 0, -0.18)
			ell = Vector3(-0.3, 0, 0)
			elr = Vector3(-0.3, 0, 0)
			spn = Vector3(0.02 * sin(_t * 1.1), 0, 0)
			hd = Vector3(0.1, 0.0, 0.25)
			hipr = Vector3.ZERO
		4:
			hy = 0.54
			thl = Vector3(-1.5, 0, 0.06)
			thr = Vector3(-1.5, 0, -0.06)
			knl = Vector3(1.45, 0, 0)
			knr = Vector3(1.45 + sin(_t * 1.3) * 0.08, 0, 0)
			arl = Vector3(-0.55, 0, 0.12)
			arr = Vector3(-0.55, 0, -0.12)
			ell = Vector3(-0.7, 0, 0)
			elr = Vector3(-0.7, 0, 0)
			spn.x = 0.06 + breathe * 0.02
			spn.y = 0.0
			hipr = Vector3.ZERO
	# emotes
	match emote:
		1:
			arr = Vector3(-0.2, 0, -2.5 + sin(_t * 9.0) * 0.25)
			elr = Vector3(-0.5 + sin(_t * 9.0) * 0.4, 0, 0)
			hd.z = 0.15 + sin(_t * 4.5) * 0.05
			spn.z = 0.05
		2:
			var b := absf(sin(_t * 7.0))
			hy = HIP_Y - 0.08 + b * 0.09
			hipr = Vector3(0, sin(_t * 3.5) * 0.35, sin(_t * 7.0) * 0.08)
			spn = Vector3(0.05, -sin(_t * 3.5) * 0.25, -sin(_t * 7.0) * 0.06)
			arl = Vector3(-1.2 - sin(_t * 7.0) * 0.6, 0, 0.4)
			arr = Vector3(-1.2 + sin(_t * 7.0) * 0.6, 0, -0.4)
			ell = Vector3(-1.6, 0, 0)
			elr = Vector3(-1.6, 0, 0)
			thl = Vector3(-0.25 * b, 0, 0.1)
			thr = Vector3(-0.25 * (1.0 - b), 0, -0.1)
			knl = Vector3(0.5 * b, 0, 0)
			knr = Vector3(0.5 * (1.0 - b), 0, 0)
			hd = Vector3(sin(_t * 14.0) * 0.12, 0, sin(_t * 3.5) * 0.15)
		3:
			hy = 0.2
			thl = Vector3(-1.45, 0, 0.6)
			thr = Vector3(-1.45, 0, -0.6)
			knl = Vector3(2.3, 0, 0)
			knr = Vector3(2.3, 0, 0)
			arl = Vector3(-0.5, 0, 0.2)
			arr = Vector3(-0.5, 0, -0.2)
			ell = Vector3(-0.9, 0, 0)
			elr = Vector3(-0.9, 0, 0)
			spn = Vector3(0.1 + breathe * 0.02, 0, sin(_t * 0.8) * 0.04)
			hipr = Vector3.ZERO
		4:
			arl = Vector3(-0.85, 0, -0.55)
			arr = Vector3(-0.85, 0, 0.55)
			ell = Vector3(-1.9, 0, 0)
			elr = Vector3(-1.9, 0, 0)
			hd = Vector3(-0.1, 0, sin(_t * 2.5) * 0.18)
			spn = Vector3(-0.05, 0, sin(_t * 2.5) * 0.06)
			_heart_cd -= delta
			if _heart_cd <= 0.0:
				_heart_cd = 0.6
				_spawn_heart()
		5:
			var j := absf(sin(_t * 6.0))
			hy = HIP_Y - 0.1 + j * 0.35
			arl = Vector3(-0.2, 0, 2.6 + sin(_t * 12.0) * 0.2)
			arr = Vector3(-0.2, 0, -2.6 - sin(_t * 12.0) * 0.2)
			ell = Vector3(-0.3, 0, 0)
			elr = Vector3(-0.3, 0, 0)
			knl = Vector3(0.7 * (1.0 - j), 0, 0)
			knr = Vector3(0.7 * (1.0 - j), 0, 0)
			thl = Vector3(-0.35 * (1.0 - j), 0, 0.05)
			thr = Vector3(-0.35 * (1.0 - j), 0, -0.05)
			hd.x = -0.25
	# tool swing (chop / mine / pick up / cast)
	var fast := false
	if swing_t < 1.0:
		swing_t = minf(1.0, swing_t + delta * 2.6)
		fast = true
		var s2 := swing_t
		if tool == 0:
			var bend := sin(s2 * PI)
			spn.x = 0.7 * bend
			hy -= 0.18 * bend
			knl.x += 0.6 * bend
			knr.x += 0.6 * bend
			thl.x -= 0.45 * bend
			thr.x -= 0.45 * bend
			arr = Vector3(-1.3 * bend, 0, -0.15)
			elr = Vector3(-0.2, 0, 0)
		else:
			var up := 0.0
			if s2 < 0.38:
				up = ease(s2 / 0.38, 0.5)
			else:
				up = 1.0 - ease((s2 - 0.38) / 0.25, 2.0) if s2 < 0.63 else 0.0
			var strike := clampf((s2 - 0.38) / 0.25, 0.0, 1.0) * (1.0 - clampf((s2 - 0.75) / 0.25, 0.0, 1.0))
			arr = Vector3(lerpf(-0.6, -2.9, up), 0, -0.1)
			elr = Vector3(lerpf(-0.2, -0.9, up), 0, 0)
			if tool != 3:
				arl = Vector3(lerpf(-0.6, -2.7, up), 0, -0.35)
				ell = Vector3(lerpf(-0.4, -0.9, up), 0, 0)
			spn = Vector3(-0.12 * up + 0.35 * strike, -0.35 * up + 0.3 * strike, 0)
			hy -= 0.06 * strike
			knl.x += 0.25 * strike
			knr.x += 0.25 * strike
			thl.x -= 0.15 * strike
	# apply with smoothing
	var f := 1.0 - exp(-(24.0 if fast else 13.0) * delta)
	_hip_y = lerpf(_hip_y, hy, f)
	hips.position.y = _hip_y
	_rotj(hips, hipr, f)
	_rotj(spine, spn, f)
	_rotj(head, hd, 1.0 - exp(-8.0 * delta))
	_rotj(thigh_l, thl, f)
	_rotj(thigh_r, thr, f)
	_rotj(knee_l, knl, f)
	_rotj(knee_r, knr, f)
	_rotj(arm_l, arl, f)
	_rotj(arm_r, arr, f)
	_rotj(elbow_l, ell, f)
	_rotj(elbow_r, elr, f)
	_root_tilt = lerpf(_root_tilt, tilt, 1.0 - exp(-6.0 * delta))
	rig.rotation.x = _root_tilt
	body_mesh.scale.y = 0.56 + breathe * (0.008 if action != 3 else 0.02)
	if tail:
		tail.rotation.x = sin(ph) * 0.3 * k + sin(_t * 2.0) * 0.06 + (0.3 if airborne else 0.0)
		tail.rotation.z = sin(ph * 0.5) * 0.15 * k + sin(_t * 1.7) * 0.05
	# footsteps
	var ss := 1 if sin(ph) >= 0.0 else -1
	if ss != _step_sign:
		_step_sign = ss
		if k > 0.3 and grounded and action == 0 and emote == 0:
			if is_local:
				Sfx.play("step", 0.9 + randf() * 0.2 + r * 0.1)
			if r > 0.4 and randf() < 0.5:
				_dust()
	# blinking
	_blink -= delta
	var eye_s := 1.0
	if _blink < 0.0:
		eye_s = 0.15
		if _blink < -0.12:
			_blink = randf_range(2.0, 5.5)
			if randf() < 0.2:
				_blink = 0.18
	if action == 3:
		eye_s = 0.15
	for e in eyes:
		e.scale.y = 0.13 * eye_s
	zzz.visible = action == 3
	if zzz.visible:
		zzz.position.y = 1.0 + fmod(_t * 0.4, 0.6)
	# fishing line
	line_mesh.clear_surfaces()
	if action == 2 and rod_tip and bobber != Vector3.ZERO:
		var a := rod_tip.global_position
		line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for i in 9:
			var fi := i / 8.0
			var pnt := a.lerp(bobber, fi)
			pnt.y -= sin(fi * PI) * 0.6
			line_mesh.surface_add_vertex(pnt)
		line_mesh.surface_end()

func _dust() -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var d := Game.particles("dust")
	get_parent().add_child(d)
	d.global_position = global_position + Vector3(0, 0.08, 0)
	d.emitting = true
	get_tree().create_timer(1.2).timeout.connect(d.queue_free)

func _spawn_heart() -> void:
	var h := Node3D.new()
	get_parent().add_child(h)
	h.global_position = global_position + Vector3(randf_range(-0.3, 0.3), 1.95, randf_range(-0.3, 0.3))
	var c := Color("ff6f91")
	Game.part(h, Game.m_sphere_lo, c, Vector3(-0.07, 0.05, 0), Vector3(0.16, 0.16, 0.12), Vector3.ZERO, false, 0.8)
	Game.part(h, Game.m_sphere_lo, c, Vector3(0.07, 0.05, 0), Vector3(0.16, 0.16, 0.12), Vector3.ZERO, false, 0.8)
	Game.part(h, Game.m_box, c, Vector3(0, -0.04, 0), Vector3(0.14, 0.14, 0.1), Vector3(0, 0, 45), false, 0.8)
	var tw := h.create_tween()
	tw.tween_property(h, "global_position", h.global_position + Vector3(0, 1.2, 0), 1.4)
	tw.parallel().tween_property(h, "scale", Vector3.ONE * 0.2, 1.4)
	tw.tween_callback(h.queue_free)
