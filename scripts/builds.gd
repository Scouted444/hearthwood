extends RefCounted
## Builds the 3D model (and collision) for every buildable piece.

const WOOD := Color("b07a4a")
const WOOD_D := Color("7d5030")
const WOOD_L := Color("caa070")
const STRAW := Color("e3c27a")
const STONE := Color("a7a9ac")
const ROOF_RED := Color("c0614f")
const FLOWERS := [Color("ff8fab"), Color("ffd166"), Color("a0c4ff"), Color("cdb4db"), Color("ffffff")]

var ghost := false
var root: Node3D
var body: StaticBody3D

func make(type: String, is_ghost: bool, leg: float = 0.0, seed_val: int = 0) -> Node3D:
	ghost = is_ghost
	root = Node3D.new()
	body = null
	collecting = false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	match type:
		"floor": _floor(false, leg)
		"stone_floor": _floor(true, leg)
		"wall": _wall("wall", leg)
		"window": _wall("window", leg)
		"door": _wall("door", leg)
		"roof": _roof()
		"peak_roof": _peak_roof()
		"fence": _fence()
		"campfire": _campfire()
		"bed": _bed(rng)
		"garden": _garden()
		"chair": _chair()
		"stool": _stool()
		"bench": _bench()
		"table": _table()
		"bookshelf": _bookshelf(rng)
		"lantern": _lantern()
		"torch": _torch()
		"rug": _rug(rng)
		"picnic": _picnic()
		"flower_pot": _flower_pot(rng)
		"bird_house": _bird_house()
		"crystal_lamp": _crystal_lamp()
		"pumpkin_lamp": _pumpkin_lamp()
		"boot_planter": _boot_planter()
		"fish_trophy": _fish_trophy()
		_: box(WOOD, Vector3(0, 0.5, 0), Vector3(1, 1, 1))
	if ghost:
		_ghostify(root)
	return root

func _ghostify(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if c is MeshInstance3D:
			c.material_override = Game.ghost_mat()
		_ghostify(c)

# ---------------------------------------------------------------- primitives
func _p(mesh: Mesh, c: Color, pos: Vector3, scl: Vector3, rot: Vector3, emis: float) -> MeshInstance3D:
	if collecting and emis == 0.0:
		var m := mesh
		if m == Game.m_sphere or m == Game.m_sphere_lo:
			m = Game.m_sphere_tiny if _tiny else Game.m_sphere_lo
		_parts.append([m, Game.tf(pos, scl, rot), c])
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Game.mat(c, emis)
	mi.position = pos
	mi.scale = scl
	mi.rotation_degrees = rot
	root.add_child(mi)
	return mi

func box(c: Color, pos: Vector3, size: Vector3, rot: Vector3 = Vector3.ZERO, emis: float = 0.0) -> MeshInstance3D:
	return _p(Game.m_box, c, pos, size, rot, emis)

func ball(c: Color, pos: Vector3, size: Vector3, rot: Vector3 = Vector3.ZERO, emis: float = 0.0) -> MeshInstance3D:
	return _p(Game.m_sphere, c, pos, size, rot, emis)

func cyl(c: Color, pos: Vector3, r: float, h: float, rot: Vector3 = Vector3.ZERO, emis: float = 0.0) -> MeshInstance3D:
	return _p(Game.m_cyl, c, pos, Vector3(r * 2.0, h, r * 2.0), rot, emis)

func cone(c: Color, pos: Vector3, r: float, h: float, rot: Vector3 = Vector3.ZERO, emis: float = 0.0) -> MeshInstance3D:
	return _p(Game.m_cone, c, pos, Vector3(r * 2.0, h, r * 2.0), rot, emis)

func col(pos: Vector3, size: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	if ghost:
		return
	if body == null:
		body = StaticBody3D.new()
		body.name = "Body"
		body.collision_layer = 4
		body.collision_mask = 0
		root.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	cs.rotation_degrees = rot
	body.add_child(cs)

func light(pos: Vector3, c: Color, energy: float, rng_m: float) -> void:
	if ghost:
		return
	var l := OmniLight3D.new()
	l.name = "Light"
	l.position = pos
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng_m
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	root.add_child(l)

func _flower(pos: Vector3, c: Color, s: float = 1.0) -> void:
	cyl(Color("5a8f3e"), pos + Vector3(0, 0.12 * s, 0), 0.015 * s, 0.24 * s)
	ball(c, pos + Vector3(0, 0.26 * s, 0), Vector3(0.14, 0.09, 0.14) * s)
	ball(Color("ffe27a"), pos + Vector3(0, 0.29 * s, 0), Vector3(0.05, 0.04, 0.05) * s)

# ---------------------------------------------------------------- structures
func _floor(stone: bool, leg: float) -> void:
	if stone:
		for i in 4:
			var sx := -0.5 + (i % 2) * 1.0
			var sz := -0.5 + (i / 2) * 1.0
			box(STONE.darkened(0.04 * ((i * 3) % 4)), Vector3(sx, -0.1, sz), Vector3(0.97, 0.2, 0.97))
	else:
		for i in 4:
			box(WOOD.darkened(0.07 * (i % 2)), Vector3(-0.75 + i * 0.5, -0.1, 0), Vector3(0.48, 0.2, 2.0))
	if leg > 0.25:
		for sx in [-0.85, 0.85]:
			for sz in [-0.85, 0.85]:
				var c: Color = STONE.darkened(0.15) if stone else WOOD_D
				cyl(c, Vector3(sx, -leg * 0.5 - 0.1, sz), 0.09, leg)
	col(Vector3(0, -0.1, 0), Vector3(2.0, 0.2, 2.0))

func _wall(kind: String, leg: float) -> void:
	if leg > 0.05:
		box(STONE.darkened(0.1), Vector3(0, -leg * 0.5 + 0.02, 0), Vector3(2.04, leg + 0.04, 0.44))
		col(Vector3(0, -leg * 0.5, 0), Vector3(2.0, leg, 0.44))
	for i in 5:
		var y := 0.26 + i * 0.5
		var c := WOOD.darkened(0.05 * (i % 2))
		if kind == "window" and (i == 2 or i == 3):
			for sx in [-0.74, 0.74]:
				cyl(c, Vector3(sx, y, 0), 0.25, 0.6, Vector3(0, 0, 90))
			continue
		if kind == "door" and i < 4:
			for sx in [-0.79, 0.79]:
				cyl(c, Vector3(sx, y, 0), 0.25, 0.5, Vector3(0, 0, 90))
			continue
		cyl(c, Vector3(0, y, 0), 0.25, 2.12, Vector3(0, 0, 90))
	match kind:
		"window":
			var gl := box(Color.WHITE, Vector3(0, 1.26, 0), Vector3(0.9, 1.0, 0.05))
			if not ghost:
				gl.material_override = Game.glass
			box(WOOD_L, Vector3(0, 1.26, 0), Vector3(0.06, 1.0, 0.08))
			box(WOOD_L, Vector3(0, 1.26, 0), Vector3(0.9, 0.06, 0.08))
			box(WOOD_D, Vector3(0, 0.78, 0.32), Vector3(1.0, 0.18, 0.24))
			for i in 4:
				_flower(Vector3(-0.36 + i * 0.24, 0.84, 0.32), FLOWERS[i % FLOWERS.size()], 0.9)
			col(Vector3(0, 1.3, 0), Vector3(2.0, 2.6, 0.44))
		"door":
			box(WOOD_L, Vector3(-0.56, 1.0, 0.04), Vector3(0.08, 2.0, 0.5))
			box(WOOD_L, Vector3(0.56, 1.0, 0.04), Vector3(0.08, 2.0, 0.5))
			box(Color("9c6b44"), Vector3(-0.52, 0.98, 0.56), Vector3(0.07, 1.9, 1.0))
			ball(Color("f2d35c"), Vector3(-0.47, 1.0, 0.95), Vector3(0.07, 0.07, 0.07))
			col(Vector3(-0.79, 1.0, 0), Vector3(0.46, 2.0, 0.44))
			col(Vector3(0.79, 1.0, 0), Vector3(0.46, 2.0, 0.44))
			col(Vector3(0, 2.3, 0), Vector3(2.0, 0.6, 0.44))
		_:
			col(Vector3(0, 1.3, 0), Vector3(2.0, 2.6, 0.44))

func _roof() -> void:
	box(STRAW, Vector3(0, 0.1, 0), Vector3(2.3, 0.2, 2.3))
	box(STRAW.darkened(0.08), Vector3(0, 0.26, 0), Vector3(2.0, 0.14, 2.0))
	box(STRAW.lightened(0.1), Vector3(0, 0.36, 0), Vector3(1.5, 0.08, 1.5))
	col(Vector3(0, 0.15, 0), Vector3(2.2, 0.3, 2.2))

func _peak_roof() -> void:
	_p(Game.m_prism, ROOF_RED, Vector3(0, 0.6, 0), Vector3(2.5, 1.2, 2.2), Vector3.ZERO, 0.0)
	cyl(WOOD_D, Vector3(0, 1.2, 0), 0.08, 2.3, Vector3(90, 0, 0))
	box(WOOD_L, Vector3(0, 0.04, 0), Vector3(2.2, 0.08, 2.1))
	col(Vector3(0, 0.3, 0), Vector3(2.2, 0.6, 2.2))

func _fence() -> void:
	for sx in [-0.95, 0.0, 0.95]:
		box(WOOD_L, Vector3(sx, 0.45, 0), Vector3(0.14, 0.9, 0.14))
		cone(WOOD_L, Vector3(sx, 0.96, 0), 0.1, 0.14)
	for y in [0.35, 0.7]:
		box(WOOD, Vector3(0, y, 0.06), Vector3(2.0, 0.1, 0.05))
	col(Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 0.18))

# ---------------------------------------------------------------- furniture
func _campfire() -> void:
	for i in 9:
		var a := i * TAU / 9.0
		ball(STONE.darkened(0.08 * (i % 3)), Vector3(cos(a) * 0.55, 0.08, sin(a) * 0.55), Vector3(0.3, 0.2, 0.26), Vector3(0, -rad_to_deg(a), 0))
	for i in 3:
		cyl(WOOD_D, Vector3(0, 0.16, 0), 0.07, 0.9, Vector3(0, i * 60, 72))
	var f1 := cone(Color("ff8a3c"), Vector3(0, 0.45, 0), 0.26, 0.7, Vector3.ZERO, 2.5)
	f1.name = "Flame1"
	var f2 := cone(Color("ffd35c"), Vector3(0, 0.38, 0), 0.15, 0.5, Vector3.ZERO, 3.5)
	f2.name = "Flame2"
	light(Vector3(0, 1.0, 0), Color("ffb066"), 2.2, 10.0)
	if not ghost:
		var sp := Game.particles("sparks")
		sp.position = Vector3(0, 0.5, 0)
		root.add_child(sp)
		var sm := Game.particles("smoke")
		sm.position = Vector3(0, 1.0, 0)
		root.add_child(sm)
	col(Vector3(0, 0.2, 0), Vector3(1.3, 0.4, 1.3))

func _bed(rng: RandomNumberGenerator) -> void:
	var q: Color = Game.COLORS[rng.randi() % 5]
	box(WOOD, Vector3(0, 0.2, 0), Vector3(1.25, 0.25, 2.2))
	for sx in [-0.55, 0.55]:
		for sz in [-1.0, 1.0]:
			box(WOOD_D, Vector3(sx, 0.08, sz), Vector3(0.12, 0.16, 0.12))
	box(Color("fffaf0"), Vector3(0, 0.4, 0), Vector3(1.12, 0.18, 2.1))
	box(q, Vector3(0, 0.5, 0.28), Vector3(1.18, 0.1, 1.5))
	for i in 3:
		box(q.lightened(0.35), Vector3(0, 0.555, -0.25 + i * 0.5), Vector3(1.19, 0.02, 0.14))
	ball(Color("fffaf0"), Vector3(0, 0.56, -0.72), Vector3(0.85, 0.22, 0.42))
	box(WOOD_D, Vector3(0, 0.62, -1.08), Vector3(1.3, 0.95, 0.12))
	ball(Color("ff8fab"), Vector3(0, 0.95, -1.02), Vector3(0.22, 0.2, 0.05))
	col(Vector3(0, 0.35, 0), Vector3(1.25, 0.7, 2.2))

func _garden() -> void:
	box(Color("5b3a26"), Vector3(0, 0.1, 0), Vector3(1.8, 0.2, 1.8))
	for i in 3:
		box(Color("4a2f1f"), Vector3(-0.55 + i * 0.55, 0.21, 0), Vector3(0.3, 0.06, 1.6))
	for s in [[0, 0.9], [0, -0.9]]:
		box(WOOD, Vector3(s[0], 0.14, s[1]), Vector3(2.0, 0.28, 0.14))
	for s in [0.93, -0.93]:
		box(WOOD, Vector3(s, 0.14, 0), Vector3(0.14, 0.28, 1.7))
	var crop := Node3D.new()
	crop.name = "Crop"
	crop.position = Vector3(0, 0.24, 0)
	root.add_child(crop)
	col(Vector3(0, 0.12, 0), Vector3(2.0, 0.24, 2.0))

func _chair() -> void:
	box(WOOD, Vector3(0, 0.46, 0), Vector3(0.56, 0.08, 0.56))
	box(Color("e86f6f"), Vector3(0, 0.52, 0.02), Vector3(0.48, 0.06, 0.46))
	for sx in [-0.23, 0.23]:
		for sz in [-0.23, 0.23]:
			cyl(WOOD_D, Vector3(sx, 0.22, sz), 0.035, 0.46)
	box(WOOD, Vector3(0, 0.82, -0.25), Vector3(0.56, 0.62, 0.07))
	ball(Color("ff8fab"), Vector3(0, 0.9, -0.21), Vector3(0.14, 0.12, 0.04))
	col(Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.6))

func _stool() -> void:
	cyl(WOOD, Vector3(0, 0.44, 0), 0.24, 0.08)
	for i in 3:
		var a := i * TAU / 3.0
		cyl(WOOD_D, Vector3(cos(a) * 0.15, 0.2, sin(a) * 0.15), 0.03, 0.42)
	col(Vector3(0, 0.24, 0), Vector3(0.5, 0.48, 0.5))

func _bench() -> void:
	box(WOOD, Vector3(0, 0.44, 0), Vector3(1.8, 0.08, 0.5))
	for sx in [-0.75, 0.75]:
		box(WOOD_D, Vector3(sx, 0.2, 0), Vector3(0.1, 0.4, 0.44))
	box(WOOD, Vector3(0, 0.75, -0.24), Vector3(1.8, 0.1, 0.06))
	box(WOOD, Vector3(0, 0.95, -0.24), Vector3(1.8, 0.1, 0.06))
	for sx in [-0.75, 0.75]:
		box(WOOD_D, Vector3(sx, 0.7, -0.24), Vector3(0.08, 0.55, 0.06))
	col(Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 0.5))

func _table() -> void:
	box(WOOD, Vector3(0, 0.8, 0), Vector3(1.4, 0.1, 1.0))
	box(Color("f7f3e8"), Vector3(0, 0.86, 0), Vector3(0.9, 0.02, 1.04))
	for sx in [-0.6, 0.6]:
		for sz in [-0.4, 0.4]:
			cyl(WOOD_D, Vector3(sx, 0.38, sz), 0.05, 0.76)
	cyl(Color("6fa8dc"), Vector3(0.35, 0.95, 0.15), 0.07, 0.16)
	cyl(Color("f2b84b"), Vector3(-0.3, 0.97, -0.1), 0.06, 0.2)
	_flower(Vector3(-0.3, 1.0, -0.1), FLOWERS[0], 0.8)
	col(Vector3(0, 0.45, 0), Vector3(1.4, 0.9, 1.0))

func _bookshelf(rng: RandomNumberGenerator) -> void:
	box(WOOD_D, Vector3(0, 0.9, -0.17), Vector3(1.2, 1.8, 0.06))
	for sx in [-0.57, 0.57]:
		box(WOOD, Vector3(sx, 0.9, 0), Vector3(0.06, 1.8, 0.4))
	for y in [0.04, 0.6, 1.18, 1.77]:
		box(WOOD, Vector3(0, y, 0), Vector3(1.2, 0.06, 0.4))
	for shelf in 3:
		var x := -0.5
		while x < 0.45:
			var w := rng.randf_range(0.06, 0.12)
			var h := rng.randf_range(0.3, 0.46)
			box(Game.COLORS[rng.randi() % Game.COLORS.size()], Vector3(x + w * 0.5, 0.07 + shelf * 0.58 + h * 0.5, 0), Vector3(w, h, 0.3), Vector3(0, 0, rng.randf_range(-4, 4)))
			x += w + 0.01
	col(Vector3(0, 0.9, 0), Vector3(1.2, 1.8, 0.4))

# ---------------------------------------------------------------- decor
func _lantern() -> void:
	cyl(WOOD_D, Vector3(0, 0.9, 0), 0.06, 1.8)
	box(WOOD_D, Vector3(0, 1.76, 0.2), Vector3(0.06, 0.06, 0.46))
	box(Color("3d3330"), Vector3(0, 1.5, 0.4), Vector3(0.26, 0.04, 0.26))
	box(Color("ffd36b"), Vector3(0, 1.5 - 0.0, 0.4), Vector3(0.2, 0.26, 0.2), Vector3.ZERO, 3.0)
	cone(Color("3d3330"), Vector3(0, 1.69, 0.4), 0.18, 0.14)
	light(Vector3(0, 1.4, 0.4), Color("ffcf7a"), 1.6, 8.0)
	col(Vector3(0, 0.9, 0), Vector3(0.2, 1.8, 0.2))

func _torch() -> void:
	cyl(WOOD_L, Vector3(0, 0.7, 0), 0.05, 1.4)
	cone(STRAW, Vector3(0, 1.45, 0), 0.14, 0.2, Vector3(180, 0, 0))
	var f := cone(Color("ff8a3c"), Vector3(0, 1.66, 0), 0.1, 0.3, Vector3.ZERO, 3.0)
	f.name = "Flame1"
	light(Vector3(0, 1.8, 0), Color("ffa860"), 1.4, 7.0)
	col(Vector3(0, 0.7, 0), Vector3(0.2, 1.4, 0.2))

func _rug(rng: RandomNumberGenerator) -> void:
	var a: Color = Game.COLORS[rng.randi() % Game.COLORS.size()]
	var b: Color = Game.COLORS[rng.randi() % Game.COLORS.size()]
	cyl(a, Vector3(0, 0.012, 0), 1.0, 0.02)
	cyl(a.lightened(0.4), Vector3(0, 0.016, 0), 0.75, 0.02)
	cyl(b, Vector3(0, 0.02, 0), 0.5, 0.02)
	cyl(a.lightened(0.4), Vector3(0, 0.024, 0), 0.22, 0.02)
	col(Vector3(0, 0.01, 0), Vector3(1.5, 0.02, 1.5))

func _picnic() -> void:
	for i in 16:
		var x := -0.75 + (i % 4) * 0.5
		var z := -0.75 + (i / 4) * 0.5
		var c := Color("e86f6f") if (i % 4 + i / 4) % 2 == 0 else Color("fffaf0")
		box(c, Vector3(x, 0.01, z), Vector3(0.5, 0.02, 0.5))
	box(Color("b5895a"), Vector3(0.4, 0.15, 0.3), Vector3(0.4, 0.25, 0.3))
	_p(Game.m_torus, Color("8a5a35"), Vector3(0.4, 0.3, 0.3), Vector3(0.36, 0.4, 0.36), Vector3(90, 0, 0), 0.0)
	ball(Color("d94f6b"), Vector3(-0.3, 0.06, -0.2), Vector3(0.12, 0.1, 0.12))
	ball(Color("d94f6b"), Vector3(-0.2, 0.06, -0.3), Vector3(0.12, 0.1, 0.12))
	col(Vector3(0, 0.01, 0), Vector3(2.0, 0.02, 2.0))

func _flower_pot(rng: RandomNumberGenerator) -> void:
	_p(Game.m_pot, Color("d0764f"), Vector3(0, 0.22, 0), Vector3(0.5, 0.44, 0.5), Vector3.ZERO, 0.0)
	cyl(Color("4a2f1f"), Vector3(0, 0.43, 0), 0.23, 0.03)
	for i in 5:
		var a := i * TAU / 5.0 + rng.randf()
		_flower(Vector3(cos(a) * 0.12, 0.42, sin(a) * 0.12), FLOWERS[rng.randi() % FLOWERS.size()], 1.2 + rng.randf() * 0.4)
	col(Vector3(0, 0.25, 0), Vector3(0.5, 0.5, 0.5))

func _bird_house() -> void:
	cyl(WOOD_D, Vector3(0, 0.7, 0), 0.05, 1.4)
	box(Color("6fa8dc"), Vector3(0, 1.55, 0), Vector3(0.36, 0.36, 0.36))
	_p(Game.m_prism, ROOF_RED, Vector3(0, 1.85, 0), Vector3(0.5, 0.26, 0.44), Vector3.ZERO, 0.0)
	cyl(Color("2b2024"), Vector3(0, 1.58, 0.18), 0.06, 0.02, Vector3(90, 0, 0))
	cyl(WOOD_L, Vector3(0, 1.46, 0.24), 0.015, 0.14, Vector3(90, 0, 0))
	col(Vector3(0, 0.8, 0), Vector3(0.4, 1.6, 0.4))

func _crystal_lamp() -> void:
	cyl(STONE, Vector3(0, 0.12, 0), 0.3, 0.24)
	box(Color("8fe6ff"), Vector3(0, 0.62, 0), Vector3(0.22, 0.6, 0.22), Vector3(0, 45, 8), 2.5)
	box(Color("c7b5ff"), Vector3(0.16, 0.45, 0.05), Vector3(0.12, 0.34, 0.12), Vector3(0, 20, -25), 2.0)
	box(Color("8fe6ff"), Vector3(-0.14, 0.42, -0.04), Vector3(0.1, 0.28, 0.1), Vector3(0, 30, 22), 2.0)
	light(Vector3(0, 0.8, 0), Color("9fe3ff"), 1.4, 7.0)
	col(Vector3(0, 0.4, 0), Vector3(0.6, 0.8, 0.6))

func _pumpkin_lamp() -> void:
	for i in 6:
		var a := i * TAU / 6.0
		ball(Color("f0a030"), Vector3(cos(a) * 0.1, 0.25, sin(a) * 0.1), Vector3(0.3, 0.42, 0.3), Vector3(0, -rad_to_deg(a), 0))
	cyl(Color("5a8f3e"), Vector3(0, 0.5, 0), 0.04, 0.12)
	for sx in [-0.1, 0.1]:
		cone(Color("ffe08a"), Vector3(sx, 0.3, 0.26), 0.05, 0.08, Vector3(90, 0, 0), 4.0)
	box(Color("ffe08a"), Vector3(0, 0.17, 0.27), Vector3(0.2, 0.04, 0.02), Vector3.ZERO, 4.0)
	light(Vector3(0, 0.3, 0.3), Color("ffb347"), 1.2, 6.0)
	col(Vector3(0, 0.25, 0), Vector3(0.6, 0.5, 0.6))

func _boot_planter() -> void:
	box(Color("6b4f3a"), Vector3(0, 0.24, -0.05), Vector3(0.32, 0.48, 0.3))
	ball(Color("6b4f3a"), Vector3(0, 0.1, 0.17), Vector3(0.34, 0.22, 0.5))
	cyl(Color("4a2f1f"), Vector3(0, 0.49, -0.05), 0.14, 0.02)
	for i in 3:
		_flower(Vector3(-0.08 + i * 0.08, 0.48, -0.05), FLOWERS[i], 1.3)
	col(Vector3(0, 0.25, 0), Vector3(0.4, 0.5, 0.6))

func _fish_trophy() -> void:
	cyl(WOOD_D, Vector3(0, 0.5, 0), 0.06, 1.0)
	box(WOOD, Vector3(0, 0.03, 0), Vector3(0.5, 0.06, 0.5))
	box(WOOD_L, Vector3(0, 1.15, 0), Vector3(0.9, 0.55, 0.08))
	ball(Color("ffd34d"), Vector3(0, 1.15, 0.07), Vector3(0.55, 0.24, 0.08), Vector3.ZERO, 0.8)
	cone(Color("ffd34d"), Vector3(0.36, 1.15, 0.07), 0.12, 0.2, Vector3(0, 0, 90), 0.8)
	ball(Color("2b2024"), Vector3(-0.18, 1.18, 0.11), Vector3(0.04, 0.04, 0.02))
	col(Vector3(0, 0.7, 0), Vector3(0.9, 1.4, 0.5))

# ---------------------------------------------------------------- nature models (merged into single meshes)
var collecting := false
var _tiny := false
var _parts: Array = []

func _begin() -> void:
	ghost = false
	root = Node3D.new()
	body = null
	collecting = false
	_parts = []

func _merge_start() -> void:
	collecting = true
	_parts = []

func _merge_end(key: String) -> MeshInstance3D:
	collecting = false
	var mi := MeshInstance3D.new()
	mi.mesh = Game.merged(key, _parts)
	mi.material_override = Game.get_vc_mat()
	root.add_child(mi)
	_parts = []
	return mi

## Returns a merged ArrayMesh for a nature piece (used by MultiMesh decor too).
func nature_mesh(key: String) -> ArrayMesh:
	if Game._merged.has(key):
		return Game._merged[key]
	var saved := root
	root = Node3D.new()
	_merge_start()
	var bits := key.split("_")
	var kind := bits[0]
	_tiny = kind in ["fern", "shrub", "cattail", "flower", "pebble", "mush", "berries"] or key == "rock_0"
	var v := int(bits[1]) if bits.size() > 1 else 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	match kind:
		"tree": _tree_parts(v, rng)
		"rock": _rock_parts(rng)
		"bush": _bush_body(rng)
		"berries": _berry_parts(rng)
		"mush": _mush_parts(rng)
		"flower": _flower_parts(rng)
		"stick": _stick_parts(rng)
		"pebble": _pebble_parts()
		"fern": _fern_parts(rng)
		"shrub": _shrub_parts(rng)
		"cattail": _cattail_parts(rng)
		"log": _log_parts(rng)
		"boulder": _boulder_parts(rng)
		"stump": _stump_parts()
	var mi := _merge_end(key)
	_tiny = false
	var m: ArrayMesh = mi.mesh
	root.free()
	root = saved
	return m

func _inst(key: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = nature_mesh(key)
	mi.material_override = mat_for(key)
	return mi

func mat_for(key: String) -> Material:
	for pre in ["tree", "bush", "berries", "flower", "shrub", "fern", "cattail"]:
		if key.begins_with(pre):
			return Game.get_vc_wind()
	return Game.get_vc_mat()

func tree_model(kind: int, _rng: RandomNumberGenerator) -> Node3D:
	_begin()
	root.add_child(_inst("tree_%d" % kind))
	return root

func stump_model() -> Node3D:
	_begin()
	root.add_child(_inst("stump"))
	return root

func rock_model(crystal: bool, rng: RandomNumberGenerator) -> Node3D:
	_begin()
	root.add_child(_inst("rock_%d" % (rng.randi() % 4)))
	if crystal:
		box(Color("8fe6ff"), Vector3(0.2, 0.85, 0.0), Vector3(0.2, 0.55, 0.2), Vector3(0, 45, 15), 1.8)
		box(Color("c7b5ff"), Vector3(-0.15, 0.75, 0.15), Vector3(0.14, 0.4, 0.14), Vector3(0, 20, -20), 1.6)
	return root

func bush_model(rng: RandomNumberGenerator) -> Node3D:
	_begin()
	var v := rng.randi() % 4
	root.add_child(_inst("bush_%d" % v))
	var berries := Node3D.new()
	berries.name = "Berries"
	root.add_child(berries)
	berries.add_child(_inst("berries_%d" % v))
	return root

func mushroom_model(rng: RandomNumberGenerator) -> Node3D:
	_begin()
	root.add_child(_inst("mush_%d" % (rng.randi() % 6)))
	return root

func flower_model(rng: RandomNumberGenerator) -> Node3D:
	_begin()
	root.add_child(_inst("flower_%d" % (rng.randi() % 8)))
	return root

func stick_model(rng: RandomNumberGenerator) -> Node3D:
	_begin()
	var mi := _inst("stick_%d" % (rng.randi() % 3))
	mi.rotation.y = rng.randf() * TAU
	root.add_child(mi)
	return root

func pebble_model(_rng: RandomNumberGenerator) -> Node3D:
	_begin()
	root.add_child(_inst("pebble"))
	return root

# ---- part recipes (collected into merged meshes)
func _tree_parts(kind: int, rng: RandomNumberGenerator) -> void:
	var bark := Color("7d5232")
	match kind:
		0, 6:
			var g: Array = [Color("2f6b45"), Color("3a7d50"), Color("4a9160")] if kind == 0 else [Color("2a5e48"), Color("33705a"), Color("3f8566")]
			cyl(bark, Vector3(0, 0.9, 0), 0.2, 1.8)
			cone(g[0], Vector3(0, 1.9, 0), 1.65, 1.9)
			cone(g[1], Vector3(0, 2.75, 0), 1.35, 1.7)
			cone(g[2], Vector3(0, 3.55, 0), 1.0, 1.5)
			cone(g[2].lightened(0.06), Vector3(0, 4.3, 0), 0.6, 1.2)
		4:
			cyl(Color("efeae0"), Vector3(0, 1.5, 0), 0.15, 3.0)
			for i in 5:
				box(Color("3d3330"), Vector3(0, 0.4 + i * 0.55, 0), Vector3(0.31, 0.04, 0.31), Vector3(0, i * 50, 0))
			ball(Color("b9d65a"), Vector3(0, 3.5, 0), Vector3(1.7, 2.6, 1.7))
			ball(Color("cbe06a"), Vector3(0.55, 2.9, 0.2), Vector3(1.2, 1.6, 1.2))
			ball(Color("a8c94f"), Vector3(-0.45, 3.1, -0.3), Vector3(1.1, 1.5, 1.1))
		_:
			cyl(bark, Vector3(0, 1.0, 0), 0.24, 2.0)
			cyl(bark, Vector3(0.35, 2.0, 0), 0.09, 0.9, Vector3(0, 0, -40))
			cyl(bark, Vector3(-0.3, 2.1, 0.1), 0.08, 0.8, Vector3(0, 30, 40))
			var p: Array = [Color("5fae5a"), Color("74c06a"), Color("4f9a4d")]
			if kind == 2:
				p = [Color("e8823a"), Color("f2a541"), Color("d9603b")]
			elif kind == 3:
				p = [Color("f7b6cf"), Color("fbd0df"), Color("ee9dbd")]
			ball(p[0], Vector3(0, 3.0, 0), Vector3(2.7, 2.2, 2.7))
			ball(p[1], Vector3(0.85, 2.6, 0.3), Vector3(1.9, 1.6, 1.9))
			ball(p[2], Vector3(-0.75, 2.7, -0.45), Vector3(1.9, 1.6, 1.9))
			ball(p[1], Vector3(0.1, 3.75, -0.2), Vector3(1.6, 1.3, 1.6))
			ball(p[2], Vector3(-0.3, 2.5, 0.8), Vector3(1.4, 1.2, 1.4))
			if kind == 5:
				for i in 7:
					var a := i * TAU / 7.0 + rng.randf() * 0.4
					ball(Color("e04848"), Vector3(cos(a) * 1.3, 2.3 + rng.randf() * 1.0, sin(a) * 1.3), Vector3(0.22, 0.22, 0.22))

func _stump_parts() -> void:
	cyl(Color("7d5232"), Vector3(0, 0.2, 0), 0.26, 0.4)
	cyl(Color("e3c08a"), Vector3(0, 0.405, 0), 0.22, 0.01)
	ball(Color("7fb069"), Vector3(0.2, 0.08, 0.1), Vector3(0.3, 0.12, 0.25))

func _rock_parts(rng: RandomNumberGenerator) -> void:
	var g := Color("9ea3a8").lerp(Color("b3aa9c"), rng.randf())
	ball(g, Vector3(0, 0.35, 0), Vector3(1.3, 0.9, 1.1), Vector3(0, rng.randf() * 360, 0))
	ball(g.darkened(0.1), Vector3(0.45, 0.25, 0.3), Vector3(0.8, 0.6, 0.7))
	ball(g.lightened(0.08), Vector3(-0.35, 0.22, -0.3), Vector3(0.7, 0.5, 0.7))
	ball(Color("7fb069"), Vector3(-0.1, 0.72, 0.1), Vector3(0.75, 0.18, 0.6))

func _bush_body(rng: RandomNumberGenerator) -> void:
	var g := Color("4f9a4d").lerp(Color("6db35f"), rng.randf())
	ball(g, Vector3(0, 0.45, 0), Vector3(1.3, 0.95, 1.2))
	ball(g.lightened(0.08), Vector3(0.45, 0.35, 0.2), Vector3(0.8, 0.7, 0.8))
	ball(g.darkened(0.08), Vector3(-0.4, 0.38, -0.15), Vector3(0.8, 0.7, 0.8))

func _berry_parts(rng: RandomNumberGenerator) -> void:
	for i in 10:
		var a := rng.randf() * TAU
		ball(Color("d94f6b"), Vector3(cos(a) * 0.62, rng.randf_range(0.3, 0.8), sin(a) * 0.56), Vector3(0.13, 0.13, 0.13))

func _mush_parts(rng: RandomNumberGenerator) -> void:
	var red := rng.randf() < 0.6
	for i in rng.randi_range(1, 3):
		var o := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		var s := rng.randf_range(0.8, 1.3)
		cyl(Color("f7efe0"), o + Vector3(0, 0.1 * s, 0), 0.05 * s, 0.2 * s)
		ball(Color("e0503f") if red else Color("c9945a"), o + Vector3(0, 0.22 * s, 0), Vector3(0.3, 0.16, 0.3) * s)
		if red:
			ball(Color.WHITE, o + Vector3(0.06, 0.29 * s, 0.05), Vector3(0.06, 0.03, 0.06) * s)
			ball(Color.WHITE, o + Vector3(-0.07, 0.28 * s, -0.03), Vector3(0.05, 0.03, 0.05) * s)

func _flower_parts(rng: RandomNumberGenerator) -> void:
	for i in 4:
		var o := Vector3(rng.randf_range(-0.22, 0.22), 0, rng.randf_range(-0.22, 0.22))
		_flower(o, FLOWERS[rng.randi() % FLOWERS.size()], rng.randf_range(1.2, 1.8))
	ball(Color("5fae5a"), Vector3(0, 0.05, 0), Vector3(0.45, 0.1, 0.45))

func _stick_parts(rng: RandomNumberGenerator) -> void:
	cyl(Color("8a5a35"), Vector3(0, 0.05, 0), 0.04, 0.85, Vector3(0, 0, 90))
	cyl(Color("9a6a3f"), Vector3(0.1, 0.05, 0.1), 0.03, 0.5, Vector3(0, rng.randf() * 180, 90))
	ball(Color("74c06a"), Vector3(0.35, 0.08, 0), Vector3(0.1, 0.04, 0.14))

func _pebble_parts() -> void:
	ball(Color("a7a9ac"), Vector3(0, 0.06, 0), Vector3(0.26, 0.14, 0.22))
	ball(Color("bfc1c4"), Vector3(0.15, 0.05, 0.08), Vector3(0.18, 0.1, 0.16))
	ball(Color("8f9296"), Vector3(-0.1, 0.04, 0.12), Vector3(0.14, 0.08, 0.14))

func _fern_parts(rng: RandomNumberGenerator) -> void:
	for i in 7:
		var a := i * 360.0 / 7.0 + rng.randf() * 20.0
		var g := Color("3f8a45").lerp(Color("6db35f"), rng.randf())
		var flen := rng.randf_range(0.5, 0.75)
		box(g, Vector3(sin(deg_to_rad(a)) * flen * 0.45, 0.2, cos(deg_to_rad(a)) * flen * 0.45), Vector3(0.14, 0.02, flen), Vector3(-25, a, 0))
		box(g.lightened(0.1), Vector3(sin(deg_to_rad(a)) * flen * 0.45, 0.205, cos(deg_to_rad(a)) * flen * 0.45), Vector3(0.02, 0.025, flen * 0.9), Vector3(-25, a, 0))

func _shrub_parts(rng: RandomNumberGenerator) -> void:
	var g := Color("4a8f48").lerp(Color("78b860"), rng.randf())
	ball(g, Vector3(0, 0.3, 0), Vector3(0.9, 0.65, 0.85))
	ball(g.lightened(0.1), Vector3(0.3, 0.25, 0.15), Vector3(0.55, 0.45, 0.55))
	ball(g.darkened(0.1), Vector3(-0.28, 0.22, -0.1), Vector3(0.55, 0.45, 0.55))

func _cattail_parts(rng: RandomNumberGenerator) -> void:
	for i in 5:
		var o := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
		var h := rng.randf_range(0.8, 1.4)
		var tilt := Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8))
		cyl(Color("6a9a4a"), o + Vector3(0, h * 0.5, 0), 0.015, h, tilt)
		if i % 2 == 0:
			cyl(Color("7a4f2e"), o + Vector3(0, h * 0.85, 0), 0.04, 0.2, tilt)
		else:
			ball(Color("7cb85a"), o + Vector3(0, h * 0.45, 0), Vector3(0.06, h * 0.9, 0.02), Vector3(0, rng.randf() * 180, 6))

func _log_parts(rng: RandomNumberGenerator) -> void:
	cyl(Color("7d5232"), Vector3.ZERO, 0.32, 3.2, Vector3(0, 0, 90))
	cyl(Color("e3c08a"), Vector3(1.61, 0, 0), 0.27, 0.02, Vector3(0, 0, 90))
	cyl(Color("e3c08a"), Vector3(-1.61, 0, 0), 0.27, 0.02, Vector3(0, 0, 90))
	ball(Color("7fb069"), Vector3(0.2, 0.25, 0), Vector3(2.0, 0.18, 0.45))
	cyl(Color("7d5232"), Vector3(0.6, 0.3, 0.2), 0.07, 0.5, Vector3(30, 0, 0))
	for i in 3:
		var x := rng.randf_range(-1.2, 1.2)
		cyl(Color("f7efe0"), Vector3(x, 0.32, 0.22), 0.025, 0.1)
		ball(Color("e0503f"), Vector3(x, 0.38, 0.22), Vector3(0.16, 0.08, 0.16))

func _boulder_parts(rng: RandomNumberGenerator) -> void:
	var g := Color("8f949a").lerp(Color("a39a8c"), rng.randf())
	ball(g, Vector3(0, 0.6, 0), Vector3(2.4, 1.6, 2.0), Vector3(0, rng.randf() * 360, 8))
	ball(g.darkened(0.08), Vector3(0.9, 0.4, 0.5), Vector3(1.3, 1.0, 1.2))
	ball(g.lightened(0.06), Vector3(-0.8, 0.35, -0.4), Vector3(1.2, 0.9, 1.1))
	ball(Color("78a862"), Vector3(-0.1, 1.3, 0.1), Vector3(1.6, 0.35, 1.3))
	ball(Color("8cba6a"), Vector3(0.5, 1.15, -0.3), Vector3(0.8, 0.25, 0.7))

func bunny_model(c: Color) -> Node3D:
	_begin()
	var body_n := Node3D.new()
	body_n.name = "B"
	root.add_child(body_n)
	var prev := root
	root = body_n
	ball(c, Vector3(0, 0.2, 0), Vector3(0.34, 0.3, 0.42))
	ball(c, Vector3(0, 0.36, 0.17), Vector3(0.24, 0.22, 0.22))
	for sx in [-0.05, 0.05]:
		ball(c, Vector3(sx, 0.55, 0.13), Vector3(0.06, 0.22, 0.05), Vector3(-15, 0, sx * 120))
		ball(Color("2b2024"), Vector3(sx * 1.6, 0.39, 0.27), Vector3(0.035, 0.04, 0.02))
	ball(Color("ff9fb2"), Vector3(0, 0.34, 0.28), Vector3(0.03, 0.02, 0.02))
	ball(Color("fffaf2"), Vector3(0, 0.22, -0.22), Vector3(0.12, 0.12, 0.12))
	root = prev
	return root

func duck_model(baby: bool) -> Node3D:
	_begin()
	var s := 0.5 if baby else 1.0
	var c := Color("ffe066") if baby else Color("f7f3e8")
	ball(c, Vector3(0, 0.12 * s, 0), Vector3(0.36, 0.26, 0.5) * s)
	ball(c if baby else Color("3f8f5a"), Vector3(0, 0.32 * s, 0.18 * s), Vector3(0.2, 0.2, 0.2) * s)
	ball(Color("f29a3a"), Vector3(0, 0.3 * s, 0.3 * s), Vector3(0.1, 0.04, 0.12) * s)
	for sx in [-0.06, 0.06]:
		ball(Color("2b2024"), Vector3(sx * s, 0.35 * s, 0.26 * s), Vector3(0.03, 0.035, 0.02) * s)
	ball(c.darkened(0.05), Vector3(0, 0.18 * s, -0.24 * s), Vector3(0.14, 0.1, 0.14) * s, Vector3(30, 0, 0))
	return root

func butterfly_model(c: Color) -> Node3D:
	_begin()
	ball(Color("3d3330"), Vector3.ZERO, Vector3(0.03, 0.03, 0.12))
	for sx in [-1, 1]:
		var w := Node3D.new()
		w.name = "WL" if sx < 0 else "WR"
		root.add_child(w)
		var prev := root
		root = w
		ball(c, Vector3(sx * 0.09, 0, 0.02), Vector3(0.17, 0.01, 0.13), Vector3.ZERO, 0.4)
		ball(c.lightened(0.3), Vector3(sx * 0.07, 0, -0.07), Vector3(0.11, 0.01, 0.09), Vector3.ZERO, 0.4)
		root = prev
	return root

func crop_model(crop: String, stage: int, rng: RandomNumberGenerator) -> Node3D:
	_begin()
	var c: Color = Game.CROPS[crop]["color"]
	for i in 6:
		var p := Vector3(-0.55 + (i % 3) * 0.55, 0, -0.4 + (i / 3) * 0.8)
		match stage:
			0:
				ball(Color("7cc47f"), p + Vector3(0, 0.05, 0), Vector3(0.1, 0.08, 0.1))
			1:
				for k in 3:
					ball(Color("6db35f"), p + Vector3(0, 0.12, 0), Vector3(0.08, 0.22, 0.14), Vector3(0, k * 60, 25))
			_:
				match crop:
					"carrot":
						for k in 4:
							ball(Color("5fae5a"), p + Vector3(0, 0.22, 0), Vector3(0.08, 0.36, 0.14), Vector3(0, k * 45, 20))
						cone(c, p + Vector3(0, 0.03, 0), 0.08, 0.16, Vector3(180, 0, 0))
					"strawberry":
						ball(Color("4f9a4d"), p + Vector3(0, 0.12, 0), Vector3(0.36, 0.22, 0.36))
						for k in 4:
							var a := k * TAU / 4.0 + rng.randf()
							ball(c, p + Vector3(cos(a) * 0.15, 0.12, sin(a) * 0.15), Vector3(0.08, 0.1, 0.08))
					_:
						for k in 5:
							var a2 := k * TAU / 5.0
							ball(c, p + Vector3(cos(a2) * 0.05, 0.13, sin(a2) * 0.05), Vector3(0.16, 0.24, 0.16), Vector3(0, -rad_to_deg(a2), 0))
						cyl(Color("5a8f3e"), p + Vector3(0, 0.27, 0), 0.025, 0.08)
						ball(Color("5fae5a"), p + Vector3(0.15, 0.05, 0.1), Vector3(0.2, 0.04, 0.16))
	return root
