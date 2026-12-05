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
	var species := int(p.get("species", 0)) % Game.SPECIES.size()
	var fur: Color = Game.FUR[int(p.get("fur", 0)) % Game.FUR.size()]
	var outfit := int(p.get("outfit", 0)) % Game.OUTFITS.size()
	var ocol: Color = Game.COLORS[int(p.get("outfit_color", 3)) % Game.COLORS.size()]
	var hcol: Color = Game.COLORS[int(p.get("hat_color", 0)) % Game.COLORS.size()]
	var light_fur := fur.lightened(0.35)
	var pink := Color("ff9fb2")
	var dark := Color("2b2024")

	var rig := Node3D.new()
	rig.scale = Vector3.ONE * 0.86
	add_child(rig)
	hips = Node3D.new()
	hips.position = Vector3(0, 0.45, 0)
	rig.add_child(hips)
	# body / outfit
	var body_col := ocol
	if outfit == 1:
		body_col = Color("f7f3e8") if ocol != Color("f7f3e8") else Color("e86f6f")
	body_mesh = Game.part(hips, Game.m_sphere, body_col, Vector3(0, 0.24, 0), Vector3(0.62, 0.66, 0.54), Vector3.ZERO, true)
	Game.part(hips, Game.m_sphere, light_fur, Vector3(0, 0.2, 0.17), Vector3(0.36, 0.38, 0.24))
	match outfit:
		1:
			Game.part(hips, Game.m_sphere, ocol, Vector3(0, 0.12, 0), Vector3(0.64, 0.42, 0.56), Vector3.ZERO, true)
			Game.part(hips, Game.m_box, ocol, Vector3(0, 0.3, 0.21), Vector3(0.3, 0.22, 0.08))
			for sx in [-0.14, 0.14]:
				Game.part(hips, Game.m_box, ocol, Vector3(sx, 0.42, 0.18), Vector3(0.06, 0.2, 0.05), Vector3(-20, 0, 0))
				Game.part(hips, Game.m_sphere_lo, Color("f2d35c"), Vector3(sx, 0.36, 0.25), Vector3(0.05, 0.05, 0.03))
		2:
			Game.part(hips, Game.m_torus, ocol, Vector3(0, 0.5, 0), Vector3(0.62, 0.9, 0.62), Vector3.ZERO, true)
			Game.part(hips, Game.m_box, ocol, Vector3(0.12, 0.3, 0.27), Vector3(0.12, 0.3, 0.05), Vector3(8, 0, 6), true)
		3:
			Game.part(hips, Game.m_box, ocol, Vector3(0, 0.28, -0.32), Vector3(0.42, 0.46, 0.22), Vector3.ZERO, true)
			Game.part(hips, Game.m_box, ocol.darkened(0.2), Vector3(0, 0.42, -0.4), Vector3(0.43, 0.16, 0.1))
			Game.part(hips, Game.m_sphere_lo, Color("f2d35c"), Vector3(0, 0.35, -0.45), Vector3(0.06, 0.06, 0.04))
		4:
			Game.part(hips, Game.m_sphere, ocol, Vector3(0, 0.62, -0.2), Vector3(0.6, 0.45, 0.4), Vector3.ZERO, true)
			for sx in [-0.08, 0.08]:
				Game.part(hips, Game.m_cyl, Color("f7f3e8"), Vector3(sx, 0.35, 0.26), Vector3(0.02, 0.18, 0.02))
	# legs
	leg_l = _limb(hips, Vector3(0.14, 0.02, 0), fur, 0.36, 0.17)
	leg_r = _limb(hips, Vector3(-0.14, 0.02, 0), fur, 0.36, 0.17)
	for leg in [leg_l, leg_r]:
		Game.part(leg, Game.m_sphere, fur.darkened(0.15), Vector3(0, -0.36, 0.05), Vector3(0.2, 0.14, 0.26), Vector3.ZERO, true)
	# arms
	arm_l = _limb(hips, Vector3(0.3, 0.42, 0), fur, 0.3, 0.14)
	arm_r = _limb(hips, Vector3(-0.3, 0.42, 0), fur, 0.3, 0.14)
	arm_l.rotation.z = 0.25
	arm_r.rotation.z = -0.25
	hand_r = Node3D.new()
	hand_r.position = Vector3(0, -0.3, 0)
	arm_r.add_child(hand_r)
	# head
	head = Node3D.new()
	head.position = Vector3(0, 0.6, 0)
	hips.add_child(head)
	Game.part(head, Game.m_sphere, fur, Vector3(0, 0.32, 0), Vector3(0.84, 0.76, 0.78), Vector3.ZERO, true)
	var eye_y := 0.34
	var eye_x := 0.15
	var eye_z := 0.35
	if species == 3:
		for sx in [-0.19, 0.19]:
			Game.part(head, Game.m_sphere, fur, Vector3(sx, 0.62, 0.12), Vector3(0.26, 0.24, 0.24), Vector3.ZERO, true)
		eye_y = 0.64
		eye_x = 0.19
		eye_z = 0.23
	for sx in [-eye_x, eye_x]:
		var e := Game.part(head, Game.m_sphere, dark, Vector3(sx, eye_y, eye_z), Vector3(0.1, 0.13, 0.06))
		eyes.append(e)
		Game.part(e, Game.m_sphere_lo, Color.WHITE, Vector3(-0.2 * sign(sx), 0.22, 0.35), Vector3(0.38, 0.3, 0.4), Vector3.ZERO, false, 0.6)
	for sx in [-0.25, 0.25]:
		Game.part(head, Game.m_sphere_lo, pink, Vector3(sx, 0.24, 0.31), Vector3(0.12, 0.07, 0.04))
	# muzzle / mouth
	if species == 0 or species == 4:
		Game.part(head, Game.m_sphere, light_fur, Vector3(0, 0.23, 0.34), Vector3(0.24, 0.16, 0.14))
		Game.part(head, Game.m_sphere_lo, dark, Vector3(0, 0.27, 0.42), Vector3(0.08, 0.06, 0.05))
	elif species == 1:
		Game.part(head, Game.m_sphere_lo, pink.darkened(0.1), Vector3(0, 0.26, 0.385), Vector3(0.06, 0.045, 0.04))
		for sx in [-1, 1]:
			for dy in [0.0, 0.04]:
				Game.part(head, Game.m_box, dark, Vector3(sx * 0.3, 0.24 + dy, 0.3), Vector3(0.18, 0.008, 0.008), Vector3(0, -sx * 25, sx * (8 - dy * 300)))
	elif species == 2:
		Game.part(head, Game.m_sphere_lo, pink, Vector3(0, 0.26, 0.385), Vector3(0.06, 0.045, 0.04))
	elif species == 3:
		Game.part(head, Game.m_box, dark, Vector3(0, 0.22, 0.37), Vector3(0.22, 0.02, 0.02))
	Game.part(head, Game.m_sphere_lo, dark, Vector3(0, 0.19, 0.37), Vector3(0.05, 0.025, 0.02))
	# ears / features
	match species:
		0:
			for sx in [-0.27, 0.27]:
				Game.part(head, Game.m_sphere, fur, Vector3(sx, 0.64, -0.02), Vector3(0.2, 0.2, 0.12), Vector3.ZERO, true)
				Game.part(head, Game.m_sphere_lo, pink, Vector3(sx, 0.64, 0.03), Vector3(0.11, 0.11, 0.05))
			tail = Node3D.new()
			hips.add_child(tail)
			Game.part(tail, Game.m_sphere, fur, Vector3(0, 0.12, -0.3), Vector3(0.14, 0.14, 0.14), Vector3.ZERO, true)
		1:
			for sx in [-0.22, 0.22]:
				Game.part(head, Game.m_cone, fur, Vector3(sx, 0.7, 0), Vector3(0.22, 0.26, 0.12), Vector3(0, 0, -sx * 60), true)
				Game.part(head, Game.m_cone, pink, Vector3(sx, 0.69, 0.04), Vector3(0.12, 0.16, 0.04), Vector3(0, 0, -sx * 60))
			tail = Node3D.new()
			tail.position = Vector3(0, 0.12, -0.28)
			hips.add_child(tail)
			Game.part(tail, Game.m_cyl, fur, Vector3(0, 0.2, -0.05), Vector3(0.09, 0.45, 0.09), Vector3(-25, 0, 0), true)
		2:
			for sx in [-0.13, 0.13]:
				Game.part(head, Game.m_sphere, fur, Vector3(sx, 0.85, -0.02), Vector3(0.15, 0.5, 0.1), Vector3(0, 0, -sx * 60), true)
				Game.part(head, Game.m_sphere_lo, pink, Vector3(sx, 0.85, 0.02), Vector3(0.08, 0.38, 0.04), Vector3(0, 0, -sx * 60))
			tail = Node3D.new()
			hips.add_child(tail)
			Game.part(tail, Game.m_sphere, Color("fffaf2"), Vector3(0, 0.1, -0.3), Vector3(0.17, 0.17, 0.17), Vector3.ZERO, true)
		4:
			for sx in [-0.24, 0.24]:
				Game.part(head, Game.m_cone, fur, Vector3(sx, 0.72, 0), Vector3(0.22, 0.34, 0.12), Vector3(0, 0, -sx * 50), true)
				Game.part(head, Game.m_cone, dark, Vector3(sx * 1.12, 0.84, 0), Vector3(0.09, 0.12, 0.08), Vector3(0, 0, -sx * 50))
			tail = Node3D.new()
			tail.position = Vector3(0, 0.12, -0.28)
			hips.add_child(tail)
			Game.part(tail, Game.m_sphere, fur, Vector3(0, 0.12, -0.22), Vector3(0.24, 0.24, 0.5), Vector3(-30, 0, 0), true)
			Game.part(tail, Game.m_sphere, Color("fffaf2"), Vector3(0, 0.27, -0.44), Vector3(0.16, 0.16, 0.2), Vector3(-30, 0, 0))
		5:
			Game.part(head, Game.m_cyl, Color("5a8f3e"), Vector3(0, 0.75, 0), Vector3(0.03, 0.18, 0.03))
			Game.part(head, Game.m_sphere, Color("7cc47f"), Vector3(0.1, 0.85, 0), Vector3(0.2, 0.05, 0.12), Vector3(0, 0, 25), true)
			Game.part(head, Game.m_sphere, Color("8fd18f"), Vector3(-0.1, 0.87, 0), Vector3(0.2, 0.05, 0.12), Vector3(0, 0, -25), true)
	# hat
	var hat := int(p.get("hat", 0)) % Game.HATS.size()
	if species == 2 and (hat == 1 or hat == 4 or hat == 7):
		pass
	match hat:
		1:
			Game.part(head, Game.m_sphere, hcol, Vector3(0, 0.5, -0.02), Vector3(0.86, 0.6, 0.82), Vector3(-8, 0, 0), true)
			Game.part(head, Game.m_torus, hcol.darkened(0.15), Vector3(0, 0.5, -0.02), Vector3(0.88, 0.5, 0.84), Vector3(-8, 0, 0))
			Game.part(head, Game.m_sphere, Color("fffaf2"), Vector3(0, 0.86, -0.08), Vector3(0.18, 0.18, 0.18), Vector3.ZERO, true)
		2:
			Game.part(head, Game.m_cyl, Color("e8c977"), Vector3(0, 0.62, 0), Vector3(1.3, 0.04, 1.3), Vector3(-6, 0, 0), true)
			Game.part(head, Game.m_cyl, Color("e8c977"), Vector3(0, 0.74, -0.02), Vector3(0.62, 0.26, 0.62), Vector3(-6, 0, 0), true)
			Game.part(head, Game.m_cyl, hcol, Vector3(0, 0.67, -0.01), Vector3(0.64, 0.07, 0.64), Vector3(-6, 0, 0))
		3:
			Game.part(head, Game.m_cyl, Color("5a8f3e"), Vector3(0, 0.75, 0), Vector3(0.03, 0.2, 0.03))
			Game.part(head, Game.m_sphere, Color("7cc47f"), Vector3(0.12, 0.86, 0), Vector3(0.26, 0.05, 0.14), Vector3(0, 0, 25), true)
		4:
			Game.part(head, Game.m_sphere, hcol, Vector3(0, 0.6, 0), Vector3(1.05, 0.55, 1.05), Vector3.ZERO, true)
			for d in [Vector3(0.2, 0.78, 0.25), Vector3(-0.28, 0.72, 0.1), Vector3(0.05, 0.86, -0.15), Vector3(0.33, 0.66, -0.2)]:
				Game.part(head, Game.m_sphere_lo, Color("fffaf2"), d, Vector3(0.12, 0.08, 0.12))
		5:
			for i in 8:
				var a := i * TAU / 8.0
				var fc: Color = hcol if i % 2 == 0 else Color("fff1a8")
				Game.part(head, Game.m_sphere, fc, Vector3(cos(a) * 0.36, 0.62, sin(a) * 0.36), Vector3(0.14, 0.12, 0.14), Vector3.ZERO, true)
		6:
			Game.part(head, Game.m_cyl, hcol, Vector3(0, 0.62, 0), Vector3(1.1, 0.04, 1.1), Vector3.ZERO, true)
			Game.part(head, Game.m_cone, hcol, Vector3(0.04, 1.0, -0.05), Vector3(0.62, 0.8, 0.62), Vector3(-10, 0, -10), true)
			Game.part(head, Game.m_sphere_lo, Color("ffe27a"), Vector3(0.0, 0.9, 0.22), Vector3(0.1, 0.1, 0.04), Vector3.ZERO, false, 1.5)
		7:
			Game.part(head, Game.m_pot, hcol, Vector3(0, 0.66, 0), Vector3(0.66, 0.3, 0.66), Vector3(180, 0, 0), true)
			Game.part(head, Game.m_cyl, hcol.darkened(0.1), Vector3(0, 0.55, 0), Vector3(1.0, 0.04, 1.0), Vector3.ZERO, true)
		8:
			for sx in [-0.14, 0.14]:
				Game.part(head, Game.m_sphere, hcol, Vector3(0.22 + sx, 0.66, 0.05), Vector3(0.2, 0.14, 0.08), Vector3(0, 0, sx * 200), true)
			Game.part(head, Game.m_sphere, hcol.darkened(0.15), Vector3(0.22, 0.66, 0.06), Vector3(0.09, 0.09, 0.09))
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
		tail.rotation.y = sin(_t * 3.0) * 0.3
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
