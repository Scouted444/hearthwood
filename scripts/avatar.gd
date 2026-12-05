extends Node3D
## Chibi character model with procedural animation. Faces +Z.

var profile := {}
var hips: Node3D
var body_mesh: MeshInstance3D
var head: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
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
var _t := 0.0
var _walk := 0.0
var _blink := 2.0
var _heart_cd := 0.0
var _shown_tool := -1

func build(p: Dictionary, show_name: bool = false) -> void:
	profile = p
	for c in get_children():
		c.queue_free()
	eyes.clear()
	tail = null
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
	if outfit == 1:
		top_col = cream if ocol != cream else Color("e86f6f")
		leg_col = ocol
	elif outfit == 6:
		top_col = cream
	elif outfit == 5:
		leg_col = skin

	var rig := Node3D.new()
	rig.scale = Vector3.ONE * 0.86
	add_child(rig)
	hips = Node3D.new()
	hips.position = Vector3(0, 0.45, 0)
	rig.add_child(hips)
	# torso + pants
	body_mesh = Game.part(hips, Game.m_sphere, top_col, Vector3(0, 0.27, 0), Vector3(0.56, 0.6, 0.44), Vector3.ZERO, true)
	Game.part(hips, Game.m_sphere, leg_col if outfit != 5 else ocol, Vector3(0, 0.08, 0), Vector3(0.54, 0.34, 0.44), Vector3.ZERO, true)
	Game.part(hips, Game.m_cyl, skin, Vector3(0, 0.56, 0), Vector3(0.14, 0.12, 0.14))
	match outfit:
		0:
			Game.part(hips, Game.m_torus, top_col.lightened(0.25), Vector3(0, 0.53, 0), Vector3(0.4, 0.5, 0.36))
			for i in 3:
				Game.part(hips, Game.m_box, top_col.lightened(0.3), Vector3(0, 0.12 + i * 0.12, 0.2), Vector3(0.3, 0.025, 0.06), Vector3(-10, 0, 0))
		1:
			Game.part(hips, Game.m_box, ocol, Vector3(0, 0.27, 0.18), Vector3(0.3, 0.24, 0.1), Vector3(-8, 0, 0), true)
			for sx in [-0.13, 0.13]:
				Game.part(hips, Game.m_box, ocol, Vector3(sx, 0.43, 0.13), Vector3(0.06, 0.2, 0.05), Vector3(-25, 0, 0))
				Game.part(hips, Game.m_sphere_lo, Color("f2d35c"), Vector3(sx, 0.36, 0.23), Vector3(0.05, 0.05, 0.03))
			Game.part(hips, Game.m_box, ocol.lightened(0.2), Vector3(0, 0.24, 0.235), Vector3(0.12, 0.08, 0.02))
		2:
			Game.part(hips, Game.m_torus, hcol, Vector3(0, 0.53, 0), Vector3(0.56, 0.9, 0.52), Vector3.ZERO, true)
			Game.part(hips, Game.m_box, hcol, Vector3(0.1, 0.33, 0.23), Vector3(0.12, 0.3, 0.05), Vector3(8, 0, 6), true)
			Game.part(hips, Game.m_box, hcol.darkened(0.15), Vector3(0.1, 0.2, 0.25), Vector3(0.13, 0.04, 0.05), Vector3(8, 0, 6))
		3:
			var bp := ocol.darkened(0.25) if hcol == ocol else hcol
			Game.part(hips, Game.m_box, bp, Vector3(0, 0.3, -0.28), Vector3(0.4, 0.44, 0.2), Vector3.ZERO, true)
			Game.part(hips, Game.m_box, bp.darkened(0.2), Vector3(0, 0.44, -0.36), Vector3(0.41, 0.15, 0.1))
			Game.part(hips, Game.m_box, bp.lightened(0.15), Vector3(0, 0.2, -0.39), Vector3(0.26, 0.14, 0.04))
			for sx in [-0.14, 0.14]:
				Game.part(hips, Game.m_box, bp.darkened(0.3), Vector3(sx, 0.38, 0.0), Vector3(0.05, 0.36, 0.46), Vector3(0, 0, 0))
		4:
			Game.part(hips, Game.m_sphere, ocol, Vector3(0, 0.6, -0.22), Vector3(0.52, 0.4, 0.34), Vector3.ZERO, true)
			Game.part(hips, Game.m_box, ocol.darkened(0.15), Vector3(0, 0.18, 0.21), Vector3(0.3, 0.12, 0.05))
			for sx in [-0.07, 0.07]:
				Game.part(hips, Game.m_cyl, cream, Vector3(sx, 0.37, 0.23), Vector3(0.02, 0.16, 0.02))
		5:
			Game.part(hips, Game.m_cone, ocol, Vector3(0, 0.2, 0), Vector3(0.8, 0.5, 0.72), Vector3(0, 0, 0), true)
			Game.part(hips, Game.m_box, ocol.lightened(0.3), Vector3(0, 0.36, 0.2), Vector3(0.36, 0.05, 0.05))
			Game.part(hips, Game.m_sphere_lo, cream, Vector3(0, 0.27, 0.215), Vector3(0.05, 0.05, 0.03))
		6:
			for sx in [-1, 1]:
				Game.part(hips, Game.m_box, ocol, Vector3(sx * 0.17, 0.27, 0.06), Vector3(0.2, 0.56, 0.36), Vector3(0, sx * 18, 0), true)
			Game.part(hips, Game.m_box, ocol.darkened(0.1), Vector3(0, 0.53, -0.08), Vector3(0.52, 0.08, 0.3))
	# legs
	leg_l = _limb(hips, Vector3(0.12, 0.02, 0), leg_col, 0.36, 0.16)
	leg_r = _limb(hips, Vector3(-0.12, 0.02, 0), leg_col, 0.36, 0.16)
	for leg in [leg_l, leg_r]:
		Game.part(leg, Game.m_sphere, shoe, Vector3(0, -0.36, 0.05), Vector3(0.19, 0.13, 0.28), Vector3.ZERO, true)
		Game.part(leg, Game.m_box, cream, Vector3(0, -0.4, 0.05), Vector3(0.17, 0.03, 0.26))
	# arms (sleeves + hands)
	var sleeve := top_col if outfit != 6 else ocol
	if outfit == 1:
		sleeve = top_col
	arm_l = _limb(hips, Vector3(0.29, 0.44, 0), sleeve, 0.26, 0.14)
	arm_r = _limb(hips, Vector3(-0.29, 0.44, 0), sleeve, 0.26, 0.14)
	for arm in [arm_l, arm_r]:
		Game.part(arm, Game.m_sphere, skin, Vector3(0, -0.3, 0), Vector3(0.12, 0.13, 0.12), Vector3.ZERO, true)
	arm_l.rotation.z = 0.25
	arm_r.rotation.z = -0.25
	hand_r = Node3D.new()
	hand_r.position = Vector3(0, -0.3, 0)
	arm_r.add_child(hand_r)
	# head
	head = Node3D.new()
	head.position = Vector3(0, 0.6, 0)
	hips.add_child(head)
	Game.part(head, Game.m_sphere, skin, Vector3(0, 0.33, 0), Vector3(0.8, 0.78, 0.76), Vector3.ZERO, true)
	for sx in [-0.39, 0.39]:
		Game.part(head, Game.m_sphere, skin, Vector3(sx, 0.31, 0.0), Vector3(0.1, 0.15, 0.09), Vector3.ZERO, true)
	for sx in [-0.15, 0.15]:
		var e := Game.part(head, Game.m_sphere, dark, Vector3(sx, 0.32, 0.345), Vector3(0.1, 0.13, 0.06))
		eyes.append(e)
		Game.part(e, Game.m_sphere_lo, Color.WHITE, Vector3(-0.2 * sign(sx), 0.22, 0.35), Vector3(0.38, 0.3, 0.4), Vector3.ZERO, false, 0.6)
		Game.part(head, Game.m_box, hair.darkened(0.25), Vector3(sx, 0.435, 0.355), Vector3(0.11, 0.025, 0.03), Vector3(-15, 0, -sign(sx) * 8))
	for sx in [-0.24, 0.24]:
		Game.part(head, Game.m_sphere_lo, pink, Vector3(sx, 0.23, 0.31), Vector3(0.11, 0.06, 0.04))
	Game.part(head, Game.m_sphere_lo, skin.darkened(0.12), Vector3(0, 0.26, 0.385), Vector3(0.06, 0.05, 0.05))
	for i in 3:
		var mx := (i - 1) * 0.035
		Game.part(head, Game.m_sphere_lo, Color("8a3b3b"), Vector3(mx, 0.185 - absf(mx) * 0.35 + (0.008 if i == 1 else 0.0), 0.365 - absf(mx) * 0.2), Vector3(0.035, 0.022, 0.02))
	# hair
	var covering := hat in [1, 2, 4, 6, 7]
	var hm := Game.m_sphere
	if hair_style == 9:
		Game.part(head, hm, hair, Vector3(0, 0.49, -0.05), Vector3(0.84, 0.56, 0.8), Vector3.ZERO, true)
	else:
		Game.part(head, hm, hair, Vector3(0, 0.5, -0.05), Vector3(0.88, 0.6, 0.84), Vector3.ZERO, true)
		Game.part(head, hm, hair, Vector3(0, 0.36, -0.14), Vector3(0.8, 0.66, 0.52), Vector3.ZERO, true)
		for sx in [-0.36, 0.36]:
			Game.part(head, hm, hair, Vector3(sx, 0.4, 0.06), Vector3(0.12, 0.26, 0.2), Vector3.ZERO, true)
	match hair_style:
		1:
			if not covering:
				for i in 6:
					var a := i * TAU / 6.0
					Game.part(head, Game.m_cone, hair, Vector3(cos(a) * 0.14, 0.78, sin(a) * 0.14 - 0.02), Vector3(0.14, 0.18, 0.14), Vector3(sin(a) * 30, 0, -cos(a) * 30), true)
			Game.part(head, hm, hair, Vector3(0.1, 0.56, 0.3), Vector3(0.3, 0.12, 0.14), Vector3(0, 0, -20), true)
		2:
			Game.part(head, hm, hair, Vector3(0, 0.12, -0.18), Vector3(0.84, 1.0, 0.46), Vector3.ZERO, true)
			for sx in [-0.37, 0.37]:
				Game.part(head, hm, hair, Vector3(sx, 0.16, 0.06), Vector3(0.17, 0.58, 0.2), Vector3.ZERO, true)
		3:
			Game.part(head, hm, hcol if hat == 0 else hair.darkened(0.2), Vector3(0, 0.5, -0.42), Vector3(0.1, 0.1, 0.1))
			tail = Node3D.new()
			tail.position = Vector3(0, 0.6 + 0.5, -0.45)
			hips.add_child(tail)
			Game.part(tail, hm, hair, Vector3(0, -0.25, -0.05), Vector3(0.2, 0.5, 0.2), Vector3(15, 0, 0), true)
		4:
			for sx in [-0.42, 0.42]:
				Game.part(head, hm, hcol, Vector3(sx, 0.42, -0.08), Vector3(0.08, 0.08, 0.08))
				Game.part(head, hm, hair, Vector3(sx * 1.08, 0.2, -0.1), Vector3(0.17, 0.42, 0.17), Vector3(0, 0, sign(sx) * 12), true)
		5:
			Game.part(head, hm, hair, Vector3(0, 0.33, -0.12), Vector3(0.96, 0.62, 0.86), Vector3.ZERO, true)
		6:
			var pts := [Vector3(0, 0.74, 0), Vector3(0.22, 0.68, 0.12), Vector3(-0.22, 0.68, 0.12), Vector3(0.3, 0.52, -0.12),
				Vector3(-0.3, 0.52, -0.12), Vector3(0, 0.62, -0.28), Vector3(0.2, 0.36, -0.3), Vector3(-0.2, 0.36, -0.3),
				Vector3(0.1, 0.62, 0.28), Vector3(-0.12, 0.64, 0.26), Vector3(0.38, 0.34, -0.05), Vector3(-0.38, 0.34, -0.05)]
			for q in pts:
				if covering and q.y > 0.6:
					continue
				Game.part(head, hm, hair, q, Vector3(0.24, 0.24, 0.24), Vector3.ZERO, true)
		7:
			if not covering:
				for sx in [-0.24, 0.24]:
					Game.part(head, hm, hair, Vector3(sx, 0.78, -0.06), Vector3(0.24, 0.24, 0.24), Vector3.ZERO, true)
		8:
			if not covering:
				for i in 7:
					var a2 := i * TAU / 7.0
					Game.part(head, Game.m_cone, hair, Vector3(cos(a2) * 0.17, 0.76, sin(a2) * 0.17 - 0.03), Vector3(0.12, 0.3, 0.12), Vector3(sin(a2) * 40, 0, -cos(a2) * 40), true)
			Game.part(head, Game.m_cone, hair, Vector3(0.05, 0.6, 0.33), Vector3(0.12, 0.22, 0.1), Vector3(70, 0, 15), true)
		_:
			pass
	# hat
	match hat:
		1:
			Game.part(head, Game.m_sphere, hcol, Vector3(0, 0.55, -0.03), Vector3(0.94, 0.62, 0.9), Vector3(-8, 0, 0), true)
			Game.part(head, Game.m_torus, hcol.darkened(0.15), Vector3(0, 0.52, -0.02), Vector3(0.95, 0.5, 0.91), Vector3(-8, 0, 0))
			Game.part(head, Game.m_sphere, Color("fffaf2"), Vector3(0, 0.9, -0.08), Vector3(0.18, 0.18, 0.18), Vector3.ZERO, true)
		2:
			Game.part(head, Game.m_cyl, Color("e8c977"), Vector3(0, 0.64, 0), Vector3(1.35, 0.04, 1.35), Vector3(-6, 0, 0), true)
			Game.part(head, Game.m_cyl, Color("e8c977"), Vector3(0, 0.77, -0.02), Vector3(0.68, 0.28, 0.68), Vector3(-6, 0, 0), true)
			Game.part(head, Game.m_cyl, hcol, Vector3(0, 0.69, -0.01), Vector3(0.7, 0.07, 0.7), Vector3(-6, 0, 0))
		3:
			Game.part(head, Game.m_cyl, Color("5a8f3e"), Vector3(0, 0.84, 0), Vector3(0.03, 0.2, 0.03))
			Game.part(head, Game.m_sphere, Color("7cc47f"), Vector3(0.12, 0.95, 0), Vector3(0.26, 0.05, 0.14), Vector3(0, 0, 25), true)
		4:
			Game.part(head, Game.m_sphere, hcol, Vector3(0, 0.64, 0), Vector3(1.1, 0.56, 1.1), Vector3.ZERO, true)
			for d in [Vector3(0.2, 0.84, 0.25), Vector3(-0.28, 0.78, 0.1), Vector3(0.05, 0.9, -0.15), Vector3(0.33, 0.72, -0.2)]:
				Game.part(head, Game.m_sphere_lo, Color("fffaf2"), d, Vector3(0.12, 0.08, 0.12))
		5:
			for i in 9:
				var a3 := i * TAU / 9.0
				var fc: Color = hcol if i % 2 == 0 else Color("fff1a8")
				Game.part(head, Game.m_sphere, fc, Vector3(cos(a3) * 0.4, 0.7, sin(a3) * 0.4 - 0.03), Vector3(0.14, 0.12, 0.14), Vector3.ZERO, true)
		6:
			Game.part(head, Game.m_cyl, hcol, Vector3(0, 0.66, 0), Vector3(1.15, 0.04, 1.15), Vector3.ZERO, true)
			Game.part(head, Game.m_cone, hcol, Vector3(0.04, 1.04, -0.05), Vector3(0.66, 0.8, 0.66), Vector3(-10, 0, -10), true)
			Game.part(head, Game.m_sphere_lo, Color("ffe27a"), Vector3(0.0, 0.94, 0.25), Vector3(0.1, 0.1, 0.04), Vector3.ZERO, false, 1.5)
		7:
			Game.part(head, Game.m_pot, hcol, Vector3(0, 0.72, 0), Vector3(0.72, 0.32, 0.72), Vector3(180, 0, 0), true)
			Game.part(head, Game.m_cyl, hcol.darkened(0.1), Vector3(0, 0.6, 0), Vector3(1.05, 0.04, 1.05), Vector3.ZERO, true)
		8:
			for sx in [-0.14, 0.14]:
				Game.part(head, Game.m_sphere, hcol, Vector3(0.3 + sx, 0.72, 0.05), Vector3(0.2, 0.14, 0.08), Vector3(0, -30, sx * 200), true)
			Game.part(head, Game.m_sphere, hcol.darkened(0.15), Vector3(0.3, 0.72, 0.06), Vector3(0.09, 0.09, 0.09))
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
		name_label.position = Vector3(0, 2.05, 0)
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

func _limb(parent: Node3D, pos: Vector3, c: Color, length: float, thick: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	Game.part(pivot, Game.m_sphere, c, Vector3(0, -length * 0.5, 0), Vector3(thick, length + thick * 0.6, thick), Vector3.ZERO, true)
	return pivot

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

func _process(delta: float) -> void:
	if hips == null:
		return
	_t += delta
	_set_tool(tool)
	var k := clampf(speed / 5.0, 0.0, 1.0)
	_walk += delta * (4.0 + speed * 1.6) * (1.0 if speed > 0.3 else 0.0)
	var sw := sin(_walk) * k
	var hy := 0.45 + absf(cos(_walk)) * 0.07 * k + sin(_t * 2.2) * 0.01
	var lx := sw * 0.9
	var rx := -sw * 0.9
	var alx := -sw * 0.8
	var arx := sw * 0.8
	var alz := 0.25
	var arz := -0.25
	var hip_rot := Vector3.ZERO
	var head_rot := Vector3(0, 0, sin(_t * 1.3) * 0.04)
	rotation.x = 0.0
	if airborne:
		alz = 1.2
		arz = -1.2
		lx = 0.4
		rx = -0.3
	if action == 3:
		hy = 0.3
		rotation.x = -1.45
		alz = 0.4
		arz = -0.4
		lx = 0.0
		rx = 0.0
	elif action == 4 or emote == 3:
		hy = 0.18
		lx = -1.45
		rx = -1.45
		alx = -0.3
		arx = -0.3
	elif action == 2:
		arx = -0.9
	match emote:
		1:
			arz = -2.6 + sin(_t * 12.0) * 0.35
			arx = 0.0
			head_rot.z = sin(_t * 6.0) * 0.1
		2:
			hip_rot.y = sin(_t * 5.0) * 0.5
			hy += absf(sin(_t * 10.0)) * 0.1
			alz = 2.4 + sin(_t * 10.0) * 0.4
			arz = -2.4 + sin(_t * 10.0 + PI) * 0.4
			alx = 0.0
			arx = 0.0
			head_rot.z = sin(_t * 5.0) * 0.2
		4:
			alx = -1.2
			arx = -1.2
			alz = -0.4
			arz = 0.4
			head_rot.z = sin(_t * 3.0) * 0.12
			_heart_cd -= delta
			if _heart_cd <= 0.0:
				_heart_cd = 0.6
				_spawn_heart()
		5:
			hy += absf(sin(_t * 7.0)) * 0.35
			alz = 2.7
			arz = -2.7
			alx = 0.0
			arx = 0.0
	if swing_t < 1.0:
		swing_t = minf(1.0, swing_t + delta * 3.2)
		var s := swing_t
		if s < 0.35:
			arx = lerpf(0.0, -2.9, s / 0.35)
		else:
			arx = lerpf(-2.9, -0.4, ease((s - 0.35) / 0.65, 0.4))
		arz = -0.1
	hips.position.y = hy
	hips.rotation = hip_rot
	head.rotation = head_rot
	leg_l.rotation.x = lx
	leg_r.rotation.x = rx
	arm_l.rotation = Vector3(alx, 0, alz)
	arm_r.rotation = Vector3(arx, 0, arz)
	body_mesh.scale.y = 0.66 + sin(_t * 2.2) * 0.012
	if tail:
		tail.rotation.x = sin(_walk) * 0.25 * k + sin(_t * 2.0) * 0.05
		tail.rotation.z = sin(_t * 1.7) * 0.06
	_blink -= delta
	var eye_s := 1.0
	if _blink < 0.0:
		eye_s = 0.15
		if _blink < -0.12:
			_blink = randf_range(2.0, 5.0)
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
			var f := i / 8.0
			var pnt := a.lerp(bobber, f)
			pnt.y -= sin(f * PI) * 0.6
			line_mesh.surface_add_vertex(pnt)
		line_mesh.surface_end()

func _spawn_heart() -> void:
	var h := Node3D.new()
	get_parent().add_child(h)
	h.global_position = global_position + Vector3(randf_range(-0.3, 0.3), 1.9, randf_range(-0.3, 0.3))
	var c := Color("ff6f91")
	Game.part(h, Game.m_sphere_lo, c, Vector3(-0.07, 0.05, 0), Vector3(0.16, 0.16, 0.12), Vector3.ZERO, false, 0.8)
	Game.part(h, Game.m_sphere_lo, c, Vector3(0.07, 0.05, 0), Vector3(0.16, 0.16, 0.12), Vector3.ZERO, false, 0.8)
	Game.part(h, Game.m_box, c, Vector3(0, -0.04, 0), Vector3(0.14, 0.14, 0.1), Vector3(0, 0, 45), false, 0.8)
	var tw := h.create_tween()
	tw.tween_property(h, "global_position", h.global_position + Vector3(0, 1.2, 0), 1.4)
	tw.parallel().tween_property(h, "scale", Vector3.ONE * 0.2, 1.4)
	tw.tween_callback(h.queue_free)
