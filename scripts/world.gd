extends Node3D
## The world: terrain, nature, sky, weather, critters, buildings, farming and host-side logic.

const BuildsF = preload("res://scripts/builds.gd")
const AvatarS = preload("res://scripts/avatar.gd")
const PlayerS = preload("res://scripts/player.gd")
const HudS = preload("res://scripts/hud.gd")

const HALF := 100
const LAKE := Vector2(30, -22)
const LAKE_R := 15.0
const POND := Vector2(-34, 30)
const POND_R := 8.0

var main
var factory
var seed_val := 1
var n1: FastNoiseLite
var n2: FastNoiseLite
var clock := 0.0
var weather := 0
var _weather_t := 220.0
var _state := {}
var res: Array = []
var res_grid := {}
var builds := {}
var next_build := 1
var keys := {}
var floor_y := {}
var roof_y := {}
var avatars := {}
var remote_state := {}
var player
var hud
var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var moon_mesh: MeshInstance3D
var star_mat: StandardMaterial3D
var water_mat: ShaderMaterial
var cloud_mat: StandardMaterial3D
var clouds: Array = []
var bunnies: Array = []
var ducks: Array = []
var butterflies: Array = []
var deer: Array = []
var flocks: Array = []
var _fish_jump_t := 5.0
var _chirp_t := 3.0
var push_mats: Array = []
var paths: Array = []
var pois: Array = []
var dock_a := Vector3.ZERO
var dock_dir := Vector3.FORWARD
const RUINS := Vector2(-50, -44)
const CAMP := Vector2(46, 48)
const WELL := Vector2(8, -7)
var rain: CPUParticles3D
var fireflies: CPUParticles3D
var leaves: CPUParticles3D
var day_factor := 1.0
var overcast := 0.0
var _t := 0.0
var _host_t := 0.0
var _sync_t := 0.0
var _autosave_t := 0.0
var _garden_t := 0.0
var _online_t := 0.0

func setup(state: Dictionary) -> void:
	_state = state
	seed_val = int(state.get("seed", 12345))
	clock = float(state.get("clock", Game.DAY_LEN * 0.28))
	weather = int(state.get("weather", 0))
	next_build = int(state.get("next_build", 1))

func _ready() -> void:
	Net.world = self
	factory = BuildsF.new()
	n1 = FastNoiseLite.new()
	n1.seed = seed_val
	n1.frequency = 0.012
	n1.fractal_octaves = 3
	n2 = FastNoiseLite.new()
	n2.seed = seed_val + 77
	n2.frequency = 0.05
	_build_environment()
	_compute_layout()
	_build_terrain()
	_build_water()
	_build_outer()
	_build_decor()
	var placed := _spawn_pois()
	_spawn_resources(placed)
	_build_sky_things()
	_spawn_critters()
	hud = HudS.new()
	hud.world = self
	add_child(hud)
	player = PlayerS.new()
	player.world = self
	player.hud = hud
	hud.player = player
	add_child(player)
	_apply_state(_state)
	if Net.is_host() and not _state.has("builds"):
		_starter_camp()
	player.load_data(Game.load_player(Game.player_key()))
	for id in Net.players.keys():
		if id != Net.my_id():
			ensure_avatar(id)
	_update_sky(0.0)
	if Game.mode == "host":
		system_msg("You're hosting! Friends can join on port %d (see Esc menu for your IP)." % Game.port)
	else:
		system_msg("You wake up in a quiet forest clearing... Press J to see your journal.")
	if Game.selftest != "":
		_run_selftest()

# ---------------------------------------------------------------- terrain math
func _bowl(x: float, z: float, c: Vector2, r: float, depth: float) -> float:
	var d := Vector2(x, z).distance_to(c) / r + n2.get_noise_2d(x * 1.5, z * 1.5) * 0.18
	if d >= 1.45:
		return 0.0
	return (1.0 - smoothstep(0.0, 1.45, d)) * depth

func height_at(x: float, z: float) -> float:
	var h := 1.7 + n1.get_noise_2d(x, z) * 2.6 + n2.get_noise_2d(x, z) * 0.5
	var d0 := Vector2(x, z).length()
	h = lerpf(1.3, h, smoothstep(5.0, 16.0, d0))
	h -= _bowl(x, z, LAKE, LAKE_R, 5.5)
	h -= _bowl(x, z, POND, POND_R, 3.4)
	var e := maxf(absf(x), absf(z))
	h += smoothstep(78.0, 100.0, e) * 16.0
	return h

func is_water(p: Vector3) -> bool:
	return height_at(p.x, p.z) < -0.35

func is_night() -> bool:
	var tod := fmod(clock, Game.DAY_LEN) / Game.DAY_LEN
	return tod > 0.79 or tod < 0.21

func time_of_day() -> float:
	return fmod(clock, Game.DAY_LEN) / Game.DAY_LEN

func _ground_color(x: float, z: float, h: float) -> Color:
	if h < -0.3:
		return Color("c4b98e")
	if h < 0.45:
		return Color("ead9a4")
	var g := n2.get_noise_2d(x * 1.7, z * 1.7) * 0.5 + 0.5
	var c := Color("93ca6e").lerp(Color("6aa955"), g)
	var m := n1.get_noise_2d(x * 3.0 + 500.0, z * 3.0)
	if m > 0.35:
		c = c.lerp(Color("b5d67a"), 0.5)
	if h > 5.0:
		c = c.lerp(Color("8f9b7a"), smoothstep(5.0, 12.0, h))
	var d0 := Vector2(x, z).length()
	if d0 < 5.5:
		c = c.lerp(Color("cfae7c"), 0.6 * (1.0 - d0 / 5.5))
	var pd := path_dist(x, z) + n2.get_noise_2d(x * 4.0, z * 4.0) * 0.5
	if pd < 1.6:
		c = c.lerp(Color("c9a873"), clampf((1.6 - pd) / 0.8, 0.0, 0.85))
	elif forest(x, z) > 0.1:
		c = c.lerp(Color("5c9a4c"), clampf((forest(x, z) - 0.1) * 2.0, 0.0, 0.5))
	return c

func forest(x: float, z: float) -> float:
	return n1.get_noise_2d(x * 0.7 + 99.0, z * 0.7)

func path_dist(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 999.0
	for seg in paths:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

func _near_poi(x: float, z: float, extra: float = 0.0) -> bool:
	for q in pois:
		if Vector2(x, z).distance_to(q[0]) < float(q[1]) + extra:
			return true
	return false

func _compute_layout() -> void:
	var dir := Vector3(LAKE.x, 0, LAKE.y).normalized()
	var p := Vector3.ZERO
	for i in 200:
		p += dir * 0.5
		if height_at(p.x, p.z) < 0.15:
			break
	dock_a = p - dir * 2.0
	dock_dir = dir
	var pond_dir := Vector2(POND.x, POND.y).normalized()
	var pond_shore := pond_dir * (POND.length() - POND_R * 1.25)
	var goals := [Vector2(dock_a.x, dock_a.z), pond_shore, RUINS * 0.88, CAMP * 0.9]
	for g in goals:
		var mid: Vector2 = g * 0.5 + Vector2(-g.y, g.x).normalized() * 3.5
		paths.append([Vector2.ZERO, mid])
		paths.append([mid, g])
	pois = [[Vector2.ZERO, 7.0], [RUINS, 8.0], [CAMP, 7.0], [WELL, 2.5], [Vector2(dock_a.x, dock_a.z), 3.0]]

func _build_terrain() -> void:
	var w := HALF * 2 + 1
	var hm := PackedFloat32Array()
	hm.resize(w * w)
	for zi in w:
		for xi in w:
			hm[zi * w + xi] = height_at(xi - HALF, zi - HALF)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(w * w)
	norms.resize(w * w)
	cols.resize(w * w)
	for zi in w:
		for xi in w:
			var i := zi * w + xi
			var h := hm[i]
			var x := float(xi - HALF)
			var z := float(zi - HALF)
			verts[i] = Vector3(x, h, z)
			var hl := hm[zi * w + maxi(xi - 1, 0)]
			var hr := hm[zi * w + mini(xi + 1, w - 1)]
			var hd := hm[maxi(zi - 1, 0) * w + xi]
			var hu := hm[mini(zi + 1, w - 1) * w + xi]
			norms[i] = Vector3(hl - hr, 2.0, hd - hu).normalized()
			cols[i] = _ground_color(x, z, h)
	var idx := PackedInt32Array()
	idx.resize((w - 1) * (w - 1) * 6)
	var k := 0
	for zi in w - 1:
		for xi in w - 1:
			var i := zi * w + xi
			idx[k] = i
			idx[k + 1] = i + 1
			idx[k + 2] = i + w
			idx[k + 3] = i + 1
			idx[k + 4] = i + w + 1
			idx[k + 5] = i + w
			k += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	mi.material_override = m
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = w
	shape.map_depth = w
	shape.map_data = hm
	cs.shape = shape
	body.add_child(cs)
	add_child(body)

func _build_water() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_toon, specular_toon;
uniform vec4 deep : source_color = vec4(0.18, 0.48, 0.66, 1.0);
uniform vec4 light_col : source_color = vec4(0.55, 0.85, 0.9, 1.0);
uniform float night = 0.0;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.1 + wp.x * 0.35) * 0.04 + cos(TIME * 0.8 + wp.z * 0.3) * 0.04;
}
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float ripple = sin(wp.x * 1.3 + TIME * 1.5) * sin(wp.z * 1.1 - TIME * 1.2);
	float spark = smoothstep(0.93, 1.0, ripple);
	vec3 c = mix(deep.rgb, light_col.rgb, f * 0.7);
	c += vec3(spark * 0.35);
	c = mix(c, c * vec3(0.35, 0.4, 0.7), night);
	ALBEDO = c;
	ALPHA = 0.8;
	ROUGHNESS = 0.15;
	SPECULAR = 0.7;
}
"""
	water_mat = ShaderMaterial.new()
	water_mat.shader = sh
	var pm := PlaneMesh.new()
	pm.size = Vector2(240, 240)
	pm.subdivide_width = 80
	pm.subdivide_depth = 80
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# lily pads
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 5
	for i in 26:
		var c := LAKE if i < 18 else POND
		var r := LAKE_R if i < 18 else POND_R
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.3, 0.85) * r
		var p := Vector3(c.x + cos(a) * d, 0.03, c.y + sin(a) * d)
		if not is_water(p):
			continue
		var pad := Game.part(self, Game.m_cyl, Color("5fae5a"), p, Vector3(0.8, 0.02, 0.8) * rng.randf_range(0.7, 1.3))
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if rng.randf() < 0.35:
			Game.part(self, Game.m_sphere_lo, Color("ffb3c8"), p + Vector3(0.1, 0.07, 0), Vector3(0.18, 0.12, 0.18))

func _blade_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var base := Color(0.32, 0.55, 0.25)
	var tip := Color(0.72, 0.9, 0.45)
	for b in 7:
		var a := b * TAU / 7.0 + 0.3
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * 0.045
		var off := dir * 0.06
		var h := 0.32 + (b % 3) * 0.1
		verts.append(off - side)
		verts.append(off + side)
		verts.append(off + dir * 0.12 + Vector3(0, h, 0))
		cols.append(base)
		cols.append(base)
		cols.append(tip)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _decor_ok(x: float, z: float, hmin: float, hmax: float) -> float:
	var h := height_at(x, z)
	if h < hmin or h > hmax:
		return -999.0
	if path_dist(x, z) < 1.3:
		return -999.0
	return h

func _wind_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled, world_vertex_coords;
uniform float strength = 1.0;
uniform float wind = 1.0;
uniform vec3 push_pos = vec3(0.0, -999.0, 0.0);
uniform vec3 push_pos2 = vec3(0.0, -999.0, 0.0);
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float h = max(VERTEX.y - base.y, 0.0);
	float gust = 0.6 + 0.4 * sin(TIME * 0.35 + base.x * 0.02);
	VERTEX.x += sin(TIME * 1.7 + VERTEX.x * 0.35 + VERTEX.z * 0.2) * 0.09 * h * strength * wind * gust;
	VERTEX.z += cos(TIME * 1.3 + VERTEX.z * 0.3) * 0.06 * h * strength * wind * gust;
	vec2 d = base.xz - push_pos.xz;
	float push = (1.0 - smoothstep(0.2, 1.3, length(d))) * step(abs(base.y - push_pos.y), 2.0);
	VERTEX.xz += normalize(d + vec2(0.0001)) * push * h * 0.9;
	VERTEX.y -= push * h * 0.35;
	vec2 d2 = base.xz - push_pos2.xz;
	float push2 = (1.0 - smoothstep(0.2, 1.3, length(d2))) * step(abs(base.y - push_pos2.y), 2.0);
	VERTEX.xz += normalize(d2 + vec2(0.0001)) * push2 * h * 0.9;
	VERTEX.y -= push2 * h * 0.35;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	push_mats.append(m)
	return m

func _multi(mesh: Mesh, xforms: Array, cols: Array, mat: Material, vis: float = 0.0, shadows: bool = false) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if not cols.is_empty():
			mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis > 0.0:
		mi.visibility_range_end = vis
	add_child(mi)

func _xf(p: Vector3, s: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(s), p)

func _build_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 11
	var wind := _wind_mat()
	# grass: dense everywhere, thicker in meadows
	var xf: Array = []
	var cols: Array = []
	var tries := 0
	var grass_n: int = Game.qv([10000, 24000, 40000])
	while xf.size() < grass_n and tries < grass_n * 2 + 5000:
		tries += 1
		var x := rng.randf_range(-97, 97)
		var z := rng.randf_range(-97, 97)
		var h := _decor_ok(x, z, 0.45, 14.0)
		if h < -900.0 or Vector2(x, z).length() < 2.5:
			continue
		var s := rng.randf_range(0.7, 1.5)
		xf.append(_xf(Vector3(x, h - 0.03, z), Vector3(s, s * rng.randf_range(0.8, 1.4), s), rng.randf() * TAU))
		cols.append(Color(1, 1, 1).lerp(Color(1.15, 1.05, 0.7), rng.randf() * 0.7))
	_multi(_blade_mesh(), xf, cols, wind, 70.0)
	# flower meadows (stems + coloured heads)
	var stems: Array = []
	var heads: Array = []
	var hcols: Array = []
	var fcols := [Color("ff8fab"), Color("ffd166"), Color("a0c4ff"), Color("ffffff"), Color("cdb4db"), Color("ff9f6e"), Color("f25f5c")]
	for m in int(Game.qv([22, 38, 55])):
		var cx := rng.randf_range(-85, 85)
		var cz := rng.randf_range(-85, 85)
		var mc: Color = fcols[rng.randi() % fcols.size()]
		var rad := rng.randf_range(3.0, 7.0)
		for k in 110:
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * rad
			var x2 := cx + cos(a) * d
			var z2 := cz + sin(a) * d
			var h2 := _decor_ok(x2, z2, 0.5, 9.0)
			if h2 < -900.0:
				continue
			var fh := rng.randf_range(0.18, 0.34)
			stems.append(_xf(Vector3(x2, h2 + fh * 0.5, z2), Vector3(0.025, fh, 0.025), 0.0))
			heads.append(_xf(Vector3(x2, h2 + fh, z2), Vector3(0.14, 0.08, 0.14), rng.randf() * TAU))
			hcols.append(mc if rng.randf() < 0.75 else fcols[rng.randi() % fcols.size()])
	for k in 1800:
		var x3 := rng.randf_range(-92, 92)
		var z3 := rng.randf_range(-92, 92)
		var h3 := _decor_ok(x3, z3, 0.5, 9.0)
		if h3 < -900.0:
			continue
		stems.append(_xf(Vector3(x3, h3 + 0.12, z3), Vector3(0.025, 0.24, 0.025), 0.0))
		heads.append(_xf(Vector3(x3, h3 + 0.24, z3), Vector3(0.13, 0.08, 0.13), 0.0))
		hcols.append(fcols[rng.randi() % fcols.size()])
	var stem_mat := Game.mat(Color("5a8f3e"))
	_multi(Game.m_cyl, stems, [], stem_mat, 55.0)
	var head_mat := StandardMaterial3D.new()
	head_mat.vertex_color_use_as_albedo = true
	head_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	_multi(Game.m_sphere_tiny, heads, hcols, head_mat, 60.0)
	# ferns + shrubs + small rocks in the forest
	var ferns: Array = []
	var shrubs: Array = []
	var shrub_c: Array = []
	var rocks: Array = []
	tries = 0
	var fern_n: int = Game.qv([1200, 2600, 4200])
	var shrub_n: int = Game.qv([700, 1300, 2000])
	while (ferns.size() < fern_n or shrubs.size() < shrub_n) and tries < 30000:
		tries += 1
		var x4 := rng.randf_range(-96, 96)
		var z4 := rng.randf_range(-96, 96)
		if Vector2(x4, z4).length() < 7.0 or _near_poi(x4, z4):
			continue
		var h4 := _decor_ok(x4, z4, 0.5, 16.0)
		if h4 < -900.0:
			continue
		var f := forest(x4, z4)
		if f > -0.15 and ferns.size() < fern_n and rng.randf() < 0.5 + f:
			var s4 := rng.randf_range(0.7, 1.4)
			ferns.append(_xf(Vector3(x4, h4 - 0.05, z4), Vector3(s4, s4, s4), rng.randf() * TAU))
		elif shrubs.size() < shrub_n and rng.randf() < 0.45:
			var s5 := rng.randf_range(0.6, 1.3)
			shrubs.append(_xf(Vector3(x4, h4 - 0.08, z4), Vector3(s5, s5 * rng.randf_range(0.8, 1.2), s5), rng.randf() * TAU))
			shrub_c.append(Color(1, 1, 1).lerp(Color(1.1, 1.05, 0.8), rng.randf() * 0.5))
	for k in int(Game.qv([400, 800, 1100])):
		var x5 := rng.randf_range(-96, 96)
		var z5 := rng.randf_range(-96, 96)
		var h5 := _decor_ok(x5, z5, -3.0, 30.0)
		if h5 < -900.0 or _near_poi(x5, z5):
			continue
		var s6 := rng.randf_range(0.12, 0.45) * (2.0 if h5 > 8.0 else 1.0)
		rocks.append(Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())) * Basis.from_scale(Vector3(s6, s6 * 0.7, s6)), Vector3(x5, h5, z5)))
	var fern_mat := _wind_mat()
	fern_mat.set_shader_parameter("strength", 0.4)
	_multi(factory.nature_mesh("fern_0"), ferns, [], fern_mat, 65.0)
	_multi(factory.nature_mesh("shrub_0"), shrubs, shrub_c, Game.get_vc_wind(), 85.0, Game.q() == 2)
	_multi(factory.nature_mesh("rock_0"), rocks, [], Game.get_vc_mat(), 70.0)
	# reeds & cattails around the water
	var reeds: Array = []
	tries = 0
	while reeds.size() < 900 and tries < 20000:
		tries += 1
		var c: Vector2 = LAKE if rng.randf() < 0.7 else POND
		var r: float = LAKE_R if c == LAKE else POND_R
		var a2 := rng.randf() * TAU
		var d2 := rng.randf_range(0.7, 1.4) * r
		var x6 := c.x + cos(a2) * d2
		var z6 := c.y + sin(a2) * d2
		var h6 := height_at(x6, z6)
		if h6 < -0.45 or h6 > 0.35:
			continue
		if Vector2(x6, z6).distance_to(Vector2(dock_a.x, dock_a.z) + Vector2(dock_dir.x, dock_dir.z) * 4.0) < 4.5:
			continue
		var s7 := rng.randf_range(0.8, 1.3)
		reeds.append(_xf(Vector3(x6, maxf(h6, -0.45), z6), Vector3(s7, s7, s7), rng.randf() * TAU))
	var reed_mat := _wind_mat()
	reed_mat.set_shader_parameter("strength", 0.6)
	_multi(factory.nature_mesh("cattail_0"), reeds, [], reed_mat, 80.0)

func _build_outer() -> void:
	# ring of forested land outside the play area, then mountains
	var inner := 96.0
	var outer := 340.0
	var seg := 96
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in seg + 1:
		var a := i * TAU / seg
		var d := Vector3(cos(a), 0, sin(a))
		verts.append(d * inner + Vector3(0, 15.0, 0))
		verts.append(d * outer + Vector3(0, 15.0, 0))
		norms.append(Vector3.UP)
		norms.append(Vector3.UP)
		cols.append(Color("6aa955"))
		cols.append(Color("587f55"))
	for i in seg:
		var b := i * 2
		idx.append_array(PackedInt32Array([b, b + 2, b + 1, b + 1, b + 2, b + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 404
	var kinds := [0, 6, 0, 6, 0, 6, 1, 2, 0, 4]
	var sets := {}
	for k in kinds:
		sets[k] = []
	for i in int(Game.qv([700, 1400, 2300])):
		var a2 := rng.randf() * TAU
		var r := rng.randf_range(91.0, 230.0)
		var x := cos(a2) * r
		var z := sin(a2) * r
		var inside := absf(x) < 99.0 and absf(z) < 99.0
		if inside and maxf(absf(x), absf(z)) < 90.0:
			continue
		var y := height_at(x, z) if inside else 15.0
		var k2: int = kinds[rng.randi() % kinds.size()]
		var s := rng.randf_range(1.0, 1.9) * (1.0 + (r - 90.0) / 180.0)
		sets[k2].append(_xf(Vector3(x, y - 0.2, z), Vector3(s, s, s), rng.randf() * TAU))
	for k3 in sets.keys():
		_multi(factory.nature_mesh("tree_%d" % k3), sets[k3], [], Game.get_vc_wind())
	# mountains
	for i in 26:
		var a3 := i * TAU / 26.0 + rng.randf() * 0.1
		var r2 := rng.randf_range(270.0, 330.0)
		var h := rng.randf_range(70.0, 130.0)
		var w := rng.randf_range(90.0, 140.0)
		var base := Vector3(cos(a3) * r2, 15.0, sin(a3) * r2)
		var mcol := Color("6f8a7a").lerp(Color("8a8fa3"), rng.randf())
		var mt := Game.part(self, Game.m_cone, mcol, base + Vector3(0, h * 0.5, 0), Vector3(w, h, w), Vector3(0, rng.randf() * 360, 0))
		mt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cap := Game.part(self, Game.m_cone, Color("f4f6fb"), base + Vector3(0, h * 0.86, 0), Vector3(w * 0.28, h * 0.28, w * 0.28))
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _poi_body(parent: Node3D, pos: Vector3, size: Vector3, rot_y: float = 0.0) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	cs.rotation.y = rot_y
	b.add_child(cs)
	parent.add_child(b)

func _spawn_pois() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 909
	var placed: Array = []
	var wood := Color("a8784a")
	var wood_d := Color("7d5232")
	var stone := Color("a7a9ac")
	# --- dock
	var dock := Node3D.new()
	add_child(dock)
	dock.position = dock_a
	dock.rotation.y = atan2(dock_dir.x, dock_dir.z)
	var deck_y := maxf(height_at(dock_a.x, dock_a.z), 0.2) + 0.25
	var length := 12.0
	for i in int(length / 0.5):
		var z := i * 0.5 + 0.25
		Game.part(dock, Game.m_box, wood.darkened(0.06 * (i % 3)), Vector3(0, deck_y - dock_a.y, z), Vector3(2.2, 0.12, 0.46))
	for i in 7:
		for sx in [-1.0, 1.0]:
			var lz := i * 2.0
			var wp := dock_a + dock_dir * lz
			var gy := height_at(wp.x, wp.z)
			var ph := deck_y - gy + 0.6
			Game.part(dock, Game.m_cyl, wood_d, Vector3(sx, deck_y - dock_a.y - ph * 0.5 + 0.3, lz), Vector3(0.22, ph, 0.22))
	for sx in [-1.05, 1.05]:
		Game.part(dock, Game.m_box, wood_d, Vector3(sx, deck_y - dock_a.y + 0.45, length - 2.0), Vector3(0.08, 0.08, 4.0))
	var lamp: Node3D = factory.make("lantern", false, 0.0, 3)
	lamp.position = Vector3(0.9, deck_y - dock_a.y, length - 0.4)
	lamp.rotation.y = PI
	dock.add_child(lamp)
	var bench: Node3D = factory.make("bench", false, 0.0, 4)
	bench.position = Vector3(-0.2, deck_y - dock_a.y, length - 3.0)
	bench.rotation.y = PI * 0.5
	dock.add_child(bench)
	var b := StaticBody3D.new()
	b.collision_layer = 4
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.2, 0.12, length)
	cs.shape = bs
	cs.position = Vector3(0, deck_y - dock_a.y - 0.06, length * 0.5)
	b.add_child(cs)
	dock.add_child(b)
	_set_vis_range(dock, 160.0)
	# --- signpost
	var signpost := Node3D.new()
	add_child(signpost)
	signpost.position = Vector3(3.4, height_at(3.4, -2.6), -2.6)
	Game.part(signpost, Game.m_cyl, wood_d, Vector3(0, 1.0, 0), Vector3(0.14, 2.0, 0.14))
	var labels := [["Lake & Dock", Vector2(dock_a.x, dock_a.z)], ["Lily Pond", POND], ["Old Ruins", RUINS], ["Old Camp", CAMP]]
	for i in labels.size():
		var tgt: Vector2 = labels[i][1]
		var dir2 := (tgt - Vector2(signpost.position.x, signpost.position.z)).normalized()
		var arm := Node3D.new()
		arm.position = Vector3(0, 1.75 - i * 0.32, 0)
		arm.rotation.y = atan2(-dir2.y, dir2.x)
		signpost.add_child(arm)
		Game.part(arm, Game.m_box, Color("c99a65").darkened(0.05 * i), Vector3(0.55, 0, 0), Vector3(1.0, 0.24, 0.06))
		Game.part(arm, Game.m_prism, Color("c99a65").darkened(0.05 * i), Vector3(1.12, 0, 0), Vector3(0.24, 0.16, 0.06), Vector3(0, 0, -90))
		for side in [1.0, -1.0]:
			var l := Label3D.new()
			l.text = labels[i][0]
			l.font_size = 40
			l.pixel_size = 0.004
			l.modulate = Color("4a3426")
			l.outline_size = 0
			l.double_sided = false
			l.position = Vector3(0.55, 0, 0.035 * side)
			l.rotation.y = 0.0 if side > 0 else PI
			arm.add_child(l)
	_poi_body(signpost, Vector3(0, 1.0, 0), Vector3(0.2, 2.0, 0.2))
	# --- well
	var well := Node3D.new()
	add_child(well)
	well.position = Vector3(WELL.x, height_at(WELL.x, WELL.y), WELL.y)
	for i in 10:
		var a := i * TAU / 10.0
		Game.part(well, Game.m_box, stone.darkened(0.06 * (i % 3)), Vector3(cos(a) * 0.75, 0.4, sin(a) * 0.75), Vector3(0.5, 0.8, 0.3), Vector3(0, -rad_to_deg(a) + 90, 0))
	Game.part(well, Game.m_cyl, Color("2f5f7a"), Vector3(0, 0.55, 0), Vector3(1.2, 0.05, 1.2))
	for sx in [-0.85, 0.85]:
		Game.part(well, Game.m_box, wood_d, Vector3(sx, 1.2, 0), Vector3(0.12, 1.6, 0.12))
	Game.part(well, Game.m_prism, Color("c0614f"), Vector3(0, 2.25, 0), Vector3(2.2, 0.7, 1.4), Vector3(0, 90, 0))
	Game.part(well, Game.m_cyl, wood, Vector3(0, 1.6, 0), Vector3(0.12, 1.7, 0.12), Vector3(0, 0, 90))
	Game.part(well, Game.m_pot, Color("8a5a35"), Vector3(0.2, 1.15, 0), Vector3(0.3, 0.3, 0.3), Vector3(180, 0, 0))
	_poi_body(well, Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 1.8))
	# --- ruins: ring of mossy standing stones
	var ruins := Node3D.new()
	add_child(ruins)
	ruins.position = Vector3(RUINS.x, height_at(RUINS.x, RUINS.y), RUINS.y)
	for i in 9:
		var a2 := i * TAU / 9.0
		var p2 := Vector3(cos(a2) * 6.0, 0, sin(a2) * 6.0)
		var gy2 := height_at(ruins.position.x + p2.x, ruins.position.z + p2.z) - ruins.position.y
		if i == 4:
			Game.part(ruins, Game.m_box, stone.darkened(0.12), p2 + Vector3(0, gy2 + 0.3, 0), Vector3(2.4, 0.6, 0.8), Vector3(0, -rad_to_deg(a2), 10))
			continue
		var hh := rng.randf_range(2.0, 3.2)
		Game.part(ruins, Game.m_box, stone.darkened(rng.randf() * 0.15), p2 + Vector3(0, gy2 + hh * 0.5 - 0.2, 0), Vector3(0.9, hh, 0.6), Vector3(rng.randf_range(-6, 6), -rad_to_deg(a2), rng.randf_range(-6, 6)))
		Game.part(ruins, Game.m_sphere_lo, Color("7fb069"), p2 + Vector3(0, gy2 + hh - 0.15, 0), Vector3(0.95, 0.25, 0.7))
		_poi_body(ruins, p2 + Vector3(0, gy2 + hh * 0.5, 0), Vector3(0.9, hh, 0.6), -a2)
	Game.part(ruins, Game.m_box, stone.lightened(0.05), Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 1.0))
	Game.part(ruins, Game.m_box, Color("8fe6ff"), Vector3(0, 1.1, 0), Vector3(0.25, 0.6, 0.25), Vector3(0, 45, 0), false, 2.2)
	var rl := OmniLight3D.new()
	rl.light_color = Color("9fe3ff")
	rl.light_energy = 1.2
	rl.omni_range = 6.0
	rl.position = Vector3(0, 1.4, 0)
	ruins.add_child(rl)
	_poi_body(ruins, Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 1.0))
	# --- abandoned camp
	var camp := Node3D.new()
	add_child(camp)
	camp.position = Vector3(CAMP.x, height_at(CAMP.x, CAMP.y), CAMP.y)
	Game.part(camp, Game.m_prism, Color("7aa36b"), Vector3(-2.5, 1.0, -1.5), Vector3(2.6, 2.0, 3.0), Vector3(0, 30, 0))
	Game.part(camp, Game.m_prism, Color("4a3426"), Vector3(-1.75, 0.6, -0.2), Vector3(1.0, 1.2, 0.05), Vector3(0, 30, 0))
	_poi_body(camp, Vector3(-2.5, 0.8, -1.5), Vector3(2.4, 1.6, 2.8), deg_to_rad(30))
	for i in 8:
		var a3 := i * TAU / 8.0
		Game.part(camp, Game.m_sphere, stone, Vector3(cos(a3) * 0.6, 0.08, sin(a3) * 0.6), Vector3(0.3, 0.2, 0.26))
	Game.part(camp, Game.m_sphere, Color("3d3330"), Vector3(0, 0.05, 0), Vector3(0.8, 0.08, 0.8))
	for i in 3:
		var a4 := i * TAU / 3.0 + 0.5
		var lg: Mesh = factory.nature_mesh("log_0")
		var lmi := MeshInstance3D.new()
		lmi.mesh = lg
		lmi.material_override = Game.get_vc_mat()
		lmi.position = Vector3(cos(a4) * 2.0, 0.3, sin(a4) * 2.0)
		lmi.rotation.y = -a4 + PI * 0.5
		lmi.scale = Vector3(0.55, 0.8, 0.8)
		camp.add_child(lmi)
	Game.part(camp, Game.m_box, Color("8a5a35"), Vector3(1.8, 0.3, -2.2), Vector3(0.9, 0.6, 0.6), Vector3(0, 20, 0))
	Game.part(camp, Game.m_box, Color("6b4532"), Vector3(1.8, 0.62, -2.2), Vector3(0.92, 0.06, 0.62), Vector3(0, 20, 0))
	_set_vis_range(camp, 140.0)
	_set_vis_range(ruins, 160.0)
	# --- fallen logs & boulders (with collision)
	var logs := 0
	var tries := 0
	while logs < 34 and tries < 600:
		tries += 1
		var x := rng.randf_range(-86, 86)
		var z2 := rng.randf_range(-86, 86)
		var h := _decor_ok(x, z2, 0.6, 12.0)
		if h < -900.0 or _near_poi(x, z2, 3.0) or forest(x, z2) < -0.2 or path_dist(x, z2) < 3.0:
			continue
		var yaw := rng.randf() * TAU
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3(x, h + 0.2, z2)
		n.rotation.y = yaw
		var mi := MeshInstance3D.new()
		mi.mesh = factory.nature_mesh("log_%d" % (logs % 3))
		mi.material_override = Game.get_vc_mat()
		n.add_child(mi)
		_poi_body(n, Vector3(0, 0, 0), Vector3(3.2, 0.6, 0.6))
		_set_vis_range(n, 110.0)
		placed.append(Vector3(x, h, z2))
		placed.append(Vector3(x, h, z2) + Basis(Vector3.UP, yaw) * Vector3(1.3, 0, 0))
		placed.append(Vector3(x, h, z2) - Basis(Vector3.UP, yaw) * Vector3(1.3, 0, 0))
		logs += 1
	var bould := 0
	tries = 0
	while bould < 50 and tries < 800:
		tries += 1
		var x2 := rng.randf_range(-92, 92)
		var z3 := rng.randf_range(-92, 92)
		var h2 := _decor_ok(x2, z3, 0.6, 30.0)
		if h2 < -900.0 or _near_poi(x2, z3, 3.0) or Vector2(x2, z3).length() < 12.0 or path_dist(x2, z3) < 3.0:
			continue
		if h2 < 4.0 and rng.randf() < 0.6:
			continue
		var s := rng.randf_range(0.8, 2.0)
		var n2d := Node3D.new()
		add_child(n2d)
		n2d.position = Vector3(x2, h2 - 0.3 * s, z3)
		n2d.rotation.y = rng.randf() * TAU
		n2d.scale = Vector3.ONE * s
		var bm := MeshInstance3D.new()
		bm.mesh = factory.nature_mesh("boulder_%d" % (bould % 4))
		bm.material_override = Game.get_vc_mat()
		n2d.add_child(bm)
		_poi_body(n2d, Vector3(0, 0.6, 0), Vector3(2.2, 1.4, 1.8))
		_set_vis_range(n2d, 140.0)
		placed.append(Vector3(x2, h2, z3))
		bould += 1
	return placed

func _starter_camp() -> void:
	var p := Vector3(-3.0, 0, -2.0)
	p.y = height_at(p.x, p.z)
	Net.broadcast("do_place", [next_build, "campfire", p, 0.0, 0])
	var p2 := Vector3(-3.4, 0, -4.3)
	p2.y = height_at(p2.x, p2.z)
	Net.broadcast("do_place", [next_build, "bench", p2, 0.15, 0])

# ---------------------------------------------------------------- resources
func _grid_key(x: float, z: float) -> String:
	return "%d:%d" % [floori(x / 8.0), floori(z / 8.0)]

func res_near(p: Vector3) -> Array:
	var out: Array = []
	var cx := floori(p.x / 8.0)
	var cz := floori(p.z / 8.0)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var k := "%d:%d" % [cx + dx, cz + dz]
			if res_grid.has(k):
				out.append_array(res_grid[k])
	return out

func _free_spot(pts: Array, x: float, z: float, min_d: float) -> bool:
	for q in pts:
		if absf(q.x - x) < min_d and absf(q.z - z) < min_d:
			if Vector2(q.x - x, q.z - z).length() < min_d:
				return false
	return true

func _spawn_resources(placed: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var plan := [["tree", 950, 2.3, 9.0], ["rock", 140, 2.4, 6.0], ["bush", 170, 1.6, 4.0], ["mushroom", 150, 1.0, 4.0],
		["flower", 180, 1.0, 3.0], ["stick", 180, 0.8, 2.5], ["pebble", 130, 0.8, 2.5]]
	# guaranteed starter goodies near spawn
	for i in 10:
		var a := i * TAU / 10.0 + 0.3
		var r := 5.0 + (i % 3) * 1.6
		var typ := "stick" if i % 2 == 0 else "pebble"
		if i == 3:
			typ = "bush"
		if i == 7:
			typ = "flower"
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = height_at(p.x, p.z)
		placed.append(p)
		_add_res(typ, p, rng)
	for pl in plan:
		var typ: String = pl[0]
		var want: int = pl[1]
		var min_d: float = pl[2]
		var avoid: float = pl[3]
		var count := 0
		var tries := 0
		while count < want and tries < want * 12:
			tries += 1
			var x := rng.randf_range(-88, 88)
			var z := rng.randf_range(-88, 88)
			if Vector2(x, z).length() < avoid or _near_poi(x, z, 1.0):
				continue
			var h := height_at(x, z)
			if h < 0.6 or h > 12.0:
				continue
			if path_dist(x, z) < (2.2 if typ == "tree" or typ == "rock" else 1.0):
				continue
			var fo := forest(x, z)
			if typ == "tree" and rng.randf() > 0.25 + (fo + 0.3) * 1.4:
				continue
			if typ == "mushroom" and fo < -0.1 and rng.randf() < 0.7:
				continue
			if typ == "flower" and fo > 0.1 and rng.randf() < 0.7:
				continue
			if not _free_spot(placed, x, z, min_d):
				continue
			var p := Vector3(x, h, z)
			placed.append(p)
			_add_res(typ, p, rng)
			count += 1

func _add_res(typ: String, p: Vector3, rng: RandomNumberGenerator) -> void:
	var rid := res.size()
	var node := Node3D.new()
	node.position = p
	add_child(node)
	var full: Node3D
	var stump: Node3D = null
	var body: StaticBody3D = null
	var kind := 0
	var vis := 60.0
	match typ:
		"tree":
			var roll := rng.randf()
			var kinds := [0, 0, 0, 0, 0, 0, 0, 6, 6, 6, 1, 1, 1, 1, 5, 2, 2, 3, 4, 4]
			kind = kinds[int(roll * kinds.size()) % kinds.size()]
			full = factory.tree_model(kind, rng)
			full.scale = Vector3.ONE * rng.randf_range(0.85, 1.45)
			full.rotation.y = rng.randf() * TAU
			stump = factory.stump_model()
			stump.visible = false
			node.add_child(stump)
			body = _res_body(node, Vector3(0, 1.5, 0), 0.35 * full.scale.x, 3.0)
			vis = 150.0
		"rock":
			kind = 1 if rng.randf() < 0.12 else 0
			full = factory.rock_model(kind == 1, rng)
			full.scale = Vector3.ONE * rng.randf_range(0.8, 1.3)
			body = _res_body(node, Vector3(0, 0.4, 0), 0.6 * full.scale.x, 0.8)
			vis = 110.0
		"bush":
			full = factory.bush_model(rng)
			full.scale = Vector3.ONE * rng.randf_range(0.85, 1.2)
			vis = 90.0
		"mushroom":
			full = factory.mushroom_model(rng)
		"flower":
			full = factory.flower_model(rng)
		"stick":
			full = factory.stick_model(rng)
		"pebble":
			full = factory.pebble_model(rng)
	node.add_child(full)
	_set_vis_range(node, vis)
	if body:
		body.set_meta("res_id", rid)
	var r := {"id": rid, "type": typ, "pos": p, "node": node, "full": full, "stump": stump, "body": body,
		"depleted": false, "regrow": 0.0, "kind": kind}
	res.append(r)
	var k := _grid_key(p.x, p.z)
	if not res_grid.has(k):
		res_grid[k] = []
	res_grid[k].append(rid)

func _res_body(parent: Node3D, pos: Vector3, radius: float, h: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = h
	cs.shape = c
	cs.position = pos
	b.add_child(cs)
	parent.add_child(b)
	return b

func _set_vis_range(n: Node, d: float) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			c.visibility_range_end = d
			c.visibility_range_end_margin = 6.0
		_set_vis_range(c, d)

func shake_res(rid: int) -> void:
	if rid < 0 or rid >= res.size():
		return
	var full: Node3D = res[rid]["full"]
	var tw := full.create_tween()
	tw.tween_property(full, "rotation:z", 0.06, 0.06)
	tw.tween_property(full, "rotation:z", -0.04, 0.08)
	tw.tween_property(full, "rotation:z", 0.0, 0.08)

func _deplete_visual(r: Dictionary, instant: bool) -> void:
	var full: Node3D = r["full"]
	if r["body"]:
		r["body"].collision_layer = 0
	match r["type"]:
		"tree":
			r["stump"].visible = true
			if instant:
				full.visible = false
			else:
				var dir := 1.0 if randf() < 0.5 else -1.0
				var tw := full.create_tween()
				tw.tween_property(full, "rotation:z", 1.45 * dir, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_property(full, "scale", Vector3.ONE * 0.01, 0.4)
				tw.tween_callback(func() -> void: full.visible = false)
		"bush":
			full.get_node("Berries").visible = false
		_:
			if instant:
				full.visible = false
			else:
				var s := full.scale
				var tw2 := full.create_tween()
				tw2.tween_property(full, "scale", s * 1.25, 0.08)
				tw2.tween_property(full, "scale", Vector3.ONE * 0.01, 0.15)
				tw2.tween_callback(func() -> void:
					full.visible = false
					full.scale = s)

func _regrow_visual(r: Dictionary) -> void:
	var full: Node3D = r["full"]
	if r["body"]:
		r["body"].collision_layer = 2
	if r["type"] == "bush":
		full.get_node("Berries").visible = true
		return
	if r["stump"]:
		r["stump"].visible = false
	var target := full.scale
	if r["type"] == "tree":
		target = Vector3.ONE * (0.85 + float(r["id"] % 7) * 0.07)
	full.rotation.z = 0.0
	full.visible = true
	full.scale = target * 0.05
	var tw := full.create_tween()
	tw.tween_property(full, "scale", target, 1.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# ---------------------------------------------------------------- sky & environment
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.1
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_density = 0.006
	env.fog_sky_affect = 0.25
	env.fog_height = 1.2
	env.fog_height_density = 0.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.5
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	we.environment = env
	add_child(we)
	call_deferred("apply_quality")
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.light_color = Color("fff1d6")
	sun.rotation.y = deg_to_rad(35.0)
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color("9fb4ff")
	moon.light_energy = 0.0
	moon.rotation.y = deg_to_rad(-60.0)
	add_child(moon)

func apply_quality() -> void:
	var qq := Game.q()
	env.ssao_enabled = qq == 2
	env.glow_enabled = qq > 0
	sun.shadow_enabled = qq > 0
	sun.directional_shadow_max_distance = 90.0 if qq == 2 else 55.0
	get_viewport().msaa_3d = Viewport.MSAA_2X if qq > 0 else Viewport.MSAA_DISABLED

func _build_sky_things() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 3
	cloud_mat = StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(1, 1, 1)
	cloud_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	cloud_mat.emission_enabled = true
	cloud_mat.emission = Color(1, 1, 1)
	cloud_mat.emission_energy_multiplier = 0.25
	for i in 20:
		var c := Node3D.new()
		c.position = Vector3(rng.randf_range(-200, 200), rng.randf_range(55, 80), rng.randf_range(-200, 200))
		for k in rng.randi_range(3, 6):
			var mi := MeshInstance3D.new()
			mi.mesh = Game.m_sphere_lo
			mi.material_override = cloud_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var s := rng.randf_range(8, 16)
			mi.scale = Vector3(s, s * 0.6, s)
			mi.position = Vector3(k * 6.0 - 12.0 + rng.randf_range(-3, 3), rng.randf_range(-2, 3), rng.randf_range(-4, 4))
			c.add_child(mi)
		add_child(c)
		clouds.append(c)
	# stars
	star_mat = StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.albedo_color = Color(1, 1, 0.9, 0)
	star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	star_mat.set("disable_fog", true)
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.mesh = Game.m_sphere_lo
	sm.instance_count = 400
	for i in 400:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.12, 1), rng.randf_range(-1, 1)).normalized() * 380.0
		var s2 := rng.randf_range(0.6, 1.6)
		sm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s2, s2, s2)), d))
	var smi := MultiMeshInstance3D.new()
	smi.multimesh = sm
	smi.material_override = star_mat
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smi)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color("fff8dc")
	mm.set("disable_fog", true)
	moon_mesh = MeshInstance3D.new()
	moon_mesh.mesh = Game.m_sphere
	moon_mesh.material_override = mm
	moon_mesh.scale = Vector3.ONE * 18.0
	moon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(moon_mesh)
	# rain, fireflies, leaves
	rain = CPUParticles3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.025, 0.55, 0.025)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.8, 0.88, 1.0, 0.5)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.material = rmat
	rain.mesh = rm
	rain.amount = 900
	rain.lifetime = 1.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(22, 1, 22)
	rain.direction = Vector3.DOWN
	rain.spread = 3.0
	rain.initial_velocity_min = 16.0
	rain.initial_velocity_max = 19.0
	rain.gravity = Vector3(0, -6, 0)
	rain.emitting = false
	add_child(rain)
	fireflies = Game.particles("sparks")
	fireflies.amount = 60
	fireflies.lifetime = 5.0
	fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fireflies.emission_box_extents = Vector3(18, 1.5, 18)
	fireflies.direction = Vector3.UP
	fireflies.spread = 180.0
	fireflies.initial_velocity_min = 0.1
	fireflies.initial_velocity_max = 0.4
	fireflies.gravity = Vector3(0, 0.05, 0)
	fireflies.color = Color(0.85, 1.0, 0.45)
	fireflies.local_coords = false
	fireflies.emitting = false
	add_child(fireflies)
	leaves = Game.particles("chips")
	leaves.one_shot = false
	leaves.explosiveness = 0.0
	leaves.amount = 24
	leaves.lifetime = 6.0
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(18, 1, 18)
	leaves.direction = Vector3(1, -0.3, 0.4)
	leaves.spread = 30.0
	leaves.initial_velocity_min = 0.4
	leaves.initial_velocity_max = 1.0
	leaves.gravity = Vector3(0.2, -0.5, 0)
	leaves.color = Color("e8a341")
	leaves.local_coords = false
	add_child(leaves)

func _update_sky(delta: float) -> void:
	var tod := time_of_day()
	var a := (tod - 0.25) * TAU
	var elev := sin(a)
	day_factor = smoothstep(-0.18, 0.22, elev)
	var target_oc := 0.0
	if weather == 1:
		target_oc = 0.45
	elif weather == 2:
		target_oc = 0.85
	overcast = move_toward(overcast, target_oc, delta * 0.1) if delta > 0.0 else target_oc
	var dusk := clampf(1.0 - absf(elev) / 0.32, 0.0, 1.0)
	var top := Color("161a3d").lerp(Color("5fa8e8"), day_factor)
	var hor := Color("38305e").lerp(Color("cfe8f5"), day_factor).lerp(Color("ffab8a"), dusk * 0.75)
	var grey := Color("8d97a5").lerp(Color("2a2d3a"), 1.0 - day_factor)
	top = top.lerp(grey, overcast * 0.7)
	hor = hor.lerp(grey.lightened(0.15), overcast * 0.6)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor
	sky_mat.ground_bottom_color = Color("3d5a3a").lerp(Color("141a24"), 1.0 - day_factor)
	sun.rotation.x = -a
	sun.light_energy = maxf(0.0, day_factor * 1.2 * (1.0 - overcast * 0.55))
	sun.light_color = Color("fff1d6").lerp(Color("ffb27a"), dusk * 0.8)
	sun.visible = elev > -0.1
	moon.rotation.x = -(a - PI)
	moon.light_energy = (1.0 - day_factor) * 0.35
	moon.visible = elev < 0.1
	var cam_pos := Vector3.ZERO
	if player and player.cam:
		cam_pos = player.cam.global_position
	var mdir := moon.global_transform.basis.z
	moon_mesh.global_position = cam_pos + mdir * 360.0
	moon_mesh.visible = elev < 0.15
	star_mat.albedo_color.a = clampf((1.0 - day_factor) * 1.3 - overcast, 0.0, 1.0)
	env.ambient_light_color = Color("5560a0").lerp(Color("d9e6ee"), day_factor).lerp(Color("ffc9a8"), dusk * 0.35)
	env.ambient_light_energy = 0.5 + day_factor * 0.25
	env.fog_light_color = hor
	env.fog_density = 0.005 + overcast * 0.012
	var mist := clampf(1.0 - absf(tod - 0.27) / 0.07, 0.0, 1.0)
	env.fog_height_density = mist * 0.35 + overcast * 0.05
	water_mat.set_shader_parameter("night", 1.0 - day_factor)
	cloud_mat.albedo_color = Color(1, 1, 1).lerp(Color("6f7585"), overcast).lerp(Color("2c3048"), (1.0 - day_factor) * 0.8)
	cloud_mat.emission = Color(1, 0.75, 0.65) if dusk > 0.3 else Color(1, 1, 1)
	cloud_mat.emission_energy_multiplier = 0.15 + dusk * 0.3

# ---------------------------------------------------------------- critters
func _spawn_critters() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 21
	for i in 14:
		var c: Color = [Color("f7f2ea"), Color("c99b6d"), Color("8a6a55"), Color("d9cbbb")][i % 4]
		var b: Node3D = factory.bunny_model(c)
		var p := Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-70, 70))
		if is_water(p) or p.length() < 8:
			p = Vector3(rng.randf_range(10, 20), 0, rng.randf_range(10, 20))
		p.y = height_at(p.x, p.z)
		b.position = p
		add_child(b)
		bunnies.append({"node": b, "target": p, "wait": rng.randf_range(0, 3), "phase": 0.0})
	for g in 2:
		var center := LAKE if g == 0 else POND
		var rad := LAKE_R * 0.55 if g == 0 else POND_R * 0.5
		var mom: Node3D = factory.duck_model(false)
		add_child(mom)
		var family: Array = [mom]
		for k in (3 if g == 0 else 2):
			var baby: Node3D = factory.duck_model(true)
			add_child(baby)
			family.append(baby)
		ducks.append({"family": family, "center": center, "rad": rad, "ang": rng.randf() * TAU, "speed": 0.12 + g * 0.05})
	for i in 9:
		var dn := _deer_model(rng.randf() < 0.4, rng.randf() < 0.25)
		var dp := Vector3(rng.randf_range(-75, 75), 0, rng.randf_range(-75, 75))
		if is_water(dp) or dp.length() < 15.0:
			dp = Vector3(rng.randf_range(-70, -30), 0, rng.randf_range(-20, 20))
		dp.y = height_at(dp.x, dp.z)
		dn.position = dp
		add_child(dn)
		deer.append({"node": dn, "target": dp, "wait": rng.randf_range(0, 4), "phase": 0.0, "flee": 0.0, "graze": 0.0})
	for g2 in 3:
		var fl := {"center": Vector3(rng.randf_range(-50, 50), rng.randf_range(16, 26), rng.randf_range(-50, 50)),
			"rad": rng.randf_range(14, 30), "ang": rng.randf() * TAU, "speed": rng.randf_range(0.15, 0.25), "birds": []}
		for k in 5:
			var bird := _bird_model(Color("5a6f8f") if g2 == 0 else (Color("8a5a3c") if g2 == 1 else Color("f2f2f2")))
			add_child(bird)
			fl["birds"].append(bird)
		flocks.append(fl)
	for i in 18:
		var bf: Node3D = factory.butterfly_model([Color("ffd166"), Color("ff8fab"), Color("a0c4ff"), Color("ffffff"), Color("cdb4db")][i % 5])
		add_child(bf)
		var anchor := Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 40))
		bf.position = anchor
		butterflies.append({"node": bf, "anchor": anchor, "ph": rng.randf() * 10.0})

func _deer_model(buck: bool, fawn: bool) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var c := Color("b07a4a") if not fawn else Color("c98f5a")
	var s := 0.7 if fawn else 1.0
	body.scale = Vector3.ONE * s
	Game.part(body, Game.m_sphere, c, Vector3(0, 1.05, 0), Vector3(0.55, 0.55, 1.15), Vector3.ZERO, true)
	Game.part(body, Game.m_sphere, Color("f2e6d0"), Vector3(0, 0.92, 0.05), Vector3(0.42, 0.3, 0.8))
	Game.part(body, Game.m_sphere, Color("fffaf2"), Vector3(0, 1.18, -0.56), Vector3(0.16, 0.2, 0.12))
	if fawn:
		for sp in [Vector3(0.18, 1.22, 0.1), Vector3(-0.16, 1.25, -0.15), Vector3(0.1, 1.3, -0.3), Vector3(-0.12, 1.2, 0.3)]:
			Game.part(body, Game.m_sphere_lo, Color("fff4e0"), sp, Vector3(0.07, 0.05, 0.07))
	var neck := Node3D.new()
	neck.name = "Neck"
	neck.position = Vector3(0, 1.2, 0.42)
	body.add_child(neck)
	Game.part(neck, Game.m_cyl, c, Vector3(0, 0.25, 0.08), Vector3(0.2, 0.55, 0.2), Vector3(25, 0, 0), true)
	Game.part(neck, Game.m_sphere, c, Vector3(0, 0.55, 0.2), Vector3(0.3, 0.3, 0.42), Vector3.ZERO, true)
	Game.part(neck, Game.m_sphere, Color("3d2a22"), Vector3(0, 0.52, 0.42), Vector3(0.08, 0.07, 0.06))
	for sx in [-0.1, 0.1]:
		Game.part(neck, Game.m_sphere_lo, Color("2b2024"), Vector3(sx, 0.6, 0.32), Vector3(0.06, 0.07, 0.04))
		Game.part(neck, Game.m_sphere, c, Vector3(sx * 2.2, 0.72, 0.12), Vector3(0.1, 0.22, 0.06), Vector3(0, 0, -sx * 400), true)
		if buck and not fawn:
			Game.part(neck, Game.m_cyl, Color("e3cfa8"), Vector3(sx * 1.4, 0.88, 0.15), Vector3(0.04, 0.4, 0.04), Vector3(0, 0, -sx * 250))
			Game.part(neck, Game.m_cyl, Color("e3cfa8"), Vector3(sx * 2.3, 1.0, 0.22), Vector3(0.03, 0.22, 0.03), Vector3(30, 0, -sx * 400))
	for lp in [Vector3(0.17, 0.85, 0.38), Vector3(-0.17, 0.85, 0.38), Vector3(0.17, 0.85, -0.38), Vector3(-0.17, 0.85, -0.38)]:
		var leg := Node3D.new()
		leg.position = lp
		body.add_child(leg)
		Game.part(leg, Game.m_cyl, c.darkened(0.1), Vector3(0, -0.42, 0), Vector3(0.09, 0.85, 0.09))
		Game.part(leg, Game.m_cyl, Color("3d2a22"), Vector3(0, -0.82, 0), Vector3(0.1, 0.08, 0.1))
	_set_vis_range(root, 120.0)
	return root

func _update_deer(dd: Dictionary, pp: Vector3, delta: float) -> void:
	var n: Node3D = dd["node"]
	if n.position.distance_to(pp) > 90.0:
		return
	var body: Node3D = n.get_node("Body")
	var neck: Node3D = body.get_node("Neck")
	var to_p := n.position - pp
	to_p.y = 0.0
	if to_p.length() < 9.0 and dd["flee"] <= 0.0:
		dd["flee"] = 3.0
		var away := n.position + to_p.normalized() * 18.0
		away.x = clampf(away.x, -88, 88)
		away.z = clampf(away.z, -88, 88)
		dd["target"] = away
	dd["flee"] = maxf(0.0, float(dd["flee"]) - delta)
	var t: Vector3 = dd["target"]
	var d := Vector3(t.x - n.position.x, 0, t.z - n.position.z)
	var moving: bool = d.length() > 0.5 and (dd["wait"] <= 0.0 or dd["flee"] > 0.0)
	var legs: Array = []
	for ch in body.get_children():
		if ch is Node3D and ch.name != "Neck" and ch.get_child_count() == 2:
			legs.append(ch)
	if moving:
		var spd := 7.5 if dd["flee"] > 0.0 else 1.6
		var step := d.normalized() * spd * delta
		var np := n.position + step
		if is_water(np):
			dd["target"] = n.position
		else:
			n.position = np
		dd["phase"] += delta * spd * 2.4
		n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.z), minf(1.0, 6.0 * delta))
		var ph: float = dd["phase"]
		for i in legs.size():
			legs[i].rotation.x = sin(ph + (PI if i % 3 == 0 else 0.0)) * (0.7 if spd > 3.0 else 0.4)
		body.position.y = absf(sin(ph)) * (0.25 if spd > 3.0 else 0.03)
		neck.rotation.x = lerpf(neck.rotation.x, 0.0, minf(1.0, 5.0 * delta))
	else:
		if dd["wait"] <= 0.0:
			dd["wait"] = randf_range(4.0, 10.0)
		dd["wait"] -= delta
		for l in legs:
			l.rotation.x = lerpf(l.rotation.x, 0.0, minf(1.0, 6.0 * delta))
		body.position.y = 0.0
		dd["graze"] += delta
		var graze_down := fmod(float(dd["graze"]), 6.0) < 4.0
		neck.rotation.x = lerpf(neck.rotation.x, 1.7 if graze_down else 0.0, minf(1.0, 2.0 * delta))
		if dd["wait"] <= 0.0:
			var np2 := n.position + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))
			np2.x = clampf(np2.x, -85, 85)
			np2.z = clampf(np2.z, -85, 85)
			if not is_water(np2):
				dd["target"] = np2
	n.position.y = height_at(n.position.x, n.position.z)

func _bird_model(c: Color) -> Node3D:
	var root := Node3D.new()
	Game.part(root, Game.m_sphere_lo, c, Vector3.ZERO, Vector3(0.18, 0.16, 0.36))
	Game.part(root, Game.m_sphere_lo, c, Vector3(0, 0.06, 0.18), Vector3(0.13, 0.13, 0.13))
	Game.part(root, Game.m_cone, Color("f2b84b"), Vector3(0, 0.05, 0.28), Vector3(0.05, 0.1, 0.05), Vector3(90, 0, 0))
	for sx in [-1, 1]:
		var w := Node3D.new()
		w.name = "WL" if sx < 0 else "WR"
		root.add_child(w)
		Game.part(w, Game.m_box, c.darkened(0.1), Vector3(sx * 0.22, 0, 0), Vector3(0.42, 0.02, 0.18))
	return root

func _fish_jump(p: Vector3, ang: float) -> void:
	var f := Node3D.new()
	add_child(f)
	var col: Color = [Color("ff8c3a"), Color("b9c7cf"), Color("9fae7c"), Color("f08a6a")][randi() % 4]
	Game.part(f, Game.m_sphere, col, Vector3.ZERO, Vector3(0.14, 0.18, 0.42), Vector3.ZERO, true)
	Game.part(f, Game.m_cone, col.darkened(0.1), Vector3(0, 0, -0.26), Vector3(0.18, 0.16, 0.04), Vector3(90, 0, 0))
	var dir := Vector3(cos(ang + 1.6), 0, sin(ang + 1.6))
	f.position = p
	f.rotation.y = atan2(dir.x, dir.z)
	var end := p + dir * 1.6
	var tw := f.create_tween()
	var arc := func(t: float) -> void:
		f.position = p.lerp(end, t) + Vector3(0, sin(t * PI) * 1.1, 0)
		f.rotation.x = lerpf(-0.9, 0.9, t)
	tw.tween_method(arc, 0.0, 1.0, 0.9)
	tw.tween_callback(f.queue_free)
	_splash_at(p)
	get_tree().create_timer(0.9).timeout.connect(func() -> void: _splash_at(end))

func _splash_at(p: Vector3) -> void:
	var s := Game.particles("splash")
	s.amount = 12
	add_child(s)
	s.global_position = p
	s.emitting = true
	get_tree().create_timer(1.2).timeout.connect(s.queue_free)
	if player and p.distance_to(player.global_position) < 18.0:
		Sfx.play("splash", 1.4)

func _update_critters(delta: float) -> void:
	var pp: Vector3 = player.global_position
	for b in bunnies:
		var n: Node3D = b["node"]
		if n.position.distance_to(pp) > 75.0:
			continue
		var to_p := n.position - pp
		to_p.y = 0
		if to_p.length() < 4.0 and b["wait"] > -1.0:
			b["target"] = n.position + to_p.normalized() * 6.0
			b["wait"] = -2.0
		var t: Vector3 = b["target"]
		var d := Vector3(t.x - n.position.x, 0, t.z - n.position.z)
		if d.length() > 0.3 and b["wait"] <= 0.0:
			var spd := 4.0 if b["wait"] < -1.0 else 2.0
			n.position += d.normalized() * spd * delta
			b["phase"] += delta * 9.0
			n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.z), 8.0 * delta)
			n.position.y = height_at(n.position.x, n.position.z) + absf(sin(b["phase"])) * 0.3
		else:
			if b["wait"] < 0.0:
				b["wait"] = randf_range(1.5, 5.0)
			b["wait"] -= delta
			n.position.y = height_at(n.position.x, n.position.z)
			var body_n: Node3D = n.get_node("B")
			body_n.scale.y = 1.0 + sin(_t * 3.0 + n.position.x) * 0.03
			var nib := sin(_t * 0.9 + n.position.z)
			body_n.rotation.x = (0.35 + sin(_t * 18.0) * 0.04) if nib > 0.6 else 0.0
			if b["wait"] <= 0.0:
				var np := n.position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
				np.x = clampf(np.x, -85, 85)
				np.z = clampf(np.z, -85, 85)
				if not is_water(np):
					b["target"] = np
	for f in ducks:
		f["ang"] += delta * f["speed"]
		var fam: Array = f["family"]
		for i in fam.size():
			var a: float = f["ang"] - i * 0.16
			var r: float = f["rad"] + sin(a * 2.0) * 1.5
			var c: Vector2 = f["center"]
			var dn: Node3D = fam[i]
			dn.position = Vector3(c.x + cos(a) * r, 0.02 + sin(_t * 2.0 + i) * 0.02, c.y + sin(a) * r)
			dn.rotation.y = atan2(-sin(a), cos(a))
			var dip := fmod(_t * 0.23 + i * 0.37 + f["speed"] * 10.0, 1.0)
			dn.rotation.x = sin(clampf((dip - 0.9) / 0.1, 0.0, 1.0) * PI) * 1.1
	for dd in deer:
		_update_deer(dd, pp, delta)
	for fl in flocks:
		fl["ang"] += delta * fl["speed"]
		var birds: Array = fl["birds"]
		for i in birds.size():
			var bn: Node3D = birds[i]
			bn.visible = day_factor > 0.3
			var a: float = fl["ang"] - i * 0.09
			var c: Vector3 = fl["center"]
			var r: float = fl["rad"] + (i % 2) * 2.0
			bn.position = c + Vector3(cos(a) * r, sin(_t * 0.7 + i) * 1.5 + (i % 3) * 0.8, sin(a) * r)
			bn.rotation.y = atan2(-sin(a), cos(a))
			bn.rotation.z = 0.25
			var flap := sin(_t * 14.0 + i * 1.7) * 0.8
			bn.get_node("WL").rotation.z = flap
			bn.get_node("WR").rotation.z = -flap
	_fish_jump_t -= delta
	if _fish_jump_t <= 0.0:
		_fish_jump_t = randf_range(2.5, 7.0)
		var lc: Vector2 = LAKE if randf() < 0.75 else POND
		var lr: float = LAKE_R if lc == LAKE else POND_R
		var ang := randf() * TAU
		var fp := Vector3(lc.x + cos(ang) * lr * randf() * 0.75, 0.0, lc.y + sin(ang) * lr * randf() * 0.75)
		if is_water(fp) and fp.distance_to(pp) < 60.0:
			_fish_jump(fp, ang)
	var show_bf := day_factor > 0.5 and weather != 2
	for bf in butterflies:
		var n2d: Node3D = bf["node"]
		n2d.visible = show_bf
		if not show_bf:
			continue
		var anc: Vector3 = bf["anchor"]
		if anc.distance_to(pp) > 35.0:
			anc = pp + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20))
			bf["anchor"] = anc
		bf["ph"] += delta
		var ph: float = bf["ph"]
		var pos := anc + Vector3(sin(ph * 0.5) * 3.0, 0, cos(ph * 0.37) * 3.0)
		pos.y = height_at(pos.x, pos.z) + 0.8 + sin(ph * 1.3) * 0.4
		var vel := pos - n2d.position
		n2d.position = pos
		if vel.length() > 0.001:
			n2d.rotation.y = atan2(vel.x, vel.z)
		var flap := sin(ph * 18.0) * 0.9
		n2d.get_node("WL").rotation.z = flap
		n2d.get_node("WR").rotation.z = -flap

# ---------------------------------------------------------------- main loop
func _process(delta: float) -> void:
	_t += delta
	clock += delta
	_update_sky(delta)
	if player:
		var pp: Vector3 = player.global_position
		rain.global_position = pp + Vector3(0, 14, 0)
		rain.emitting = weather == 2
		fireflies.global_position = pp + Vector3(0, 1.5, 0)
		fireflies.emitting = day_factor < 0.35 and weather != 2
		leaves.global_position = pp + Vector3(0, 9, 0)
		leaves.emitting = day_factor > 0.5
		_update_critters(delta)
	for c in clouds:
		c.position.x += delta * 1.6
		if c.position.x > 220.0:
			c.position.x = -220.0
	_animate_builds(delta)
	_alive(delta)
	_garden_t -= delta
	if _garden_t <= 0.0:
		_garden_t = 1.0
		_update_gardens()
	_online_t -= delta
	if _online_t <= 0.0:
		_online_t = 1.0
		_update_clock_ui()
	if Net.is_host():
		_host_tick(delta)

func _alive(delta: float) -> void:
	if player == null:
		return
	var pp: Vector3 = player.global_position
	var w := 1.0 + overcast * 0.8 + (0.6 if weather == 2 else 0.0)
	Game.get_vc_wind().set_shader_parameter("wind", w)
	var other := Vector3(0, -999, 0)
	var best := 12.0
	for id in avatars.keys():
		var ap: Vector3 = avatars[id].global_position
		var dd := ap.distance_to(pp)
		if dd < best:
			best = dd
			other = ap
	for m in push_mats:
		m.set_shader_parameter("push_pos", pp)
		m.set_shader_parameter("push_pos2", other)
		m.set_shader_parameter("wind", w)
	# ambience
	var day := day_factor > 0.45
	Sfx.set_ambient("crickets", (1.0 - day_factor) * (0.0 if weather == 2 else 0.55))
	Sfx.set_ambient("rain", 0.7 if weather == 2 else 0.0)
	Sfx.set_ambient("wind", 0.12 + overcast * 0.25 + clampf((pp.y - 4.0) / 10.0, 0.0, 0.3))
	var wd := minf(Vector2(pp.x, pp.z).distance_to(LAKE) - LAKE_R, Vector2(pp.x, pp.z).distance_to(POND) - POND_R)
	Sfx.set_ambient("water", clampf(1.0 - wd / 14.0, 0.0, 1.0) * 0.45)
	var fd := 99.0
	for b in builds.values():
		if b["type"] == "campfire":
			fd = minf(fd, b["pos"].distance_to(pp))
	Sfx.set_ambient("fire", clampf(1.0 - fd / 9.0, 0.0, 1.0) * 0.7)
	_chirp_t -= delta
	if _chirp_t <= 0.0:
		_chirp_t = randf_range(1.2, 5.0)
		if day and weather != 2:
			var f := forest(pp.x, pp.z)
			Sfx.play("chirp%d" % (randi() % 4), randf_range(0.85, 1.25), randf_range(0.12, 0.3) * (1.2 if f > 0.0 else 0.8))
	# remote players turn their heads toward you when close
	for id in avatars.keys():
		var a = avatars[id]
		var to: Vector3 = pp - a.global_position
		var rel := 0.0
		if to.length() < 7.0 and int(a.action) == 0:
			rel = clampf(wrapf(atan2(to.x, to.z) - a.rotation.y, -PI, PI), -1.1, 1.1)
			if absf(wrapf(atan2(to.x, to.z) - a.rotation.y, -PI, PI)) > 1.9:
				rel = 0.0
		a.look_yaw = lerpf(float(a.look_yaw), rel, minf(1.0, delta * 3.0))

func _update_clock_ui() -> void:
	var tod := time_of_day()
	var day := int(clock / Game.DAY_LEN) + 1
	var mins := int(tod * 24.0 * 60.0)
	var hr := mins / 60
	var mn := mins % 60
	var ampm := "AM" if hr < 12 else "PM"
	var h12 := hr % 12
	if h12 == 0:
		h12 = 12
	var w: String = ["Sunny", "Cloudy", "Rainy"][weather]
	if is_night() and weather == 0:
		w = "Starry"
	hud.set_clock("Day %d  -  %d:%02d %s  -  %s" % [day, h12, mn, ampm, w])
	if Net.online:
		var names: Array = []
		for id in Net.players.keys():
			names.append(Net.pname(id))
		hud.set_online("In the woods: " + ", ".join(names))
	else:
		hud.set_online("")

func _animate_builds(_delta: float) -> void:
	var lamp_mul := 1.0 - day_factor * 0.55
	for b in builds.values():
		var n: Node3D = b["node"]
		var t: String = b["type"]
		if t == "campfire" or t == "torch":
			var f1 = n.get_node_or_null("Flame1")
			if f1:
				var fl := 1.0 + sin(_t * 13.0 + b["id"]) * 0.12 + sin(_t * 7.3) * 0.08
				f1.scale = Vector3(f1.scale.x, (0.7 if t == "campfire" else 0.3) * fl, f1.scale.z)
			var f2 = n.get_node_or_null("Flame2")
			if f2:
				f2.scale.y = 0.5 * (1.0 + sin(_t * 17.0 + b["id"] * 2) * 0.15)
		var l = n.get_node_or_null("Light")
		if l:
			var base := 2.2 if t == "campfire" else 1.5
			l.light_energy = base * lamp_mul * (1.0 + sin(_t * 11.0 + b["id"]) * 0.06)

func _host_tick(delta: float) -> void:
	_host_t -= delta
	_sync_t -= delta
	_autosave_t += delta
	_weather_t -= delta
	if _weather_t <= 0.0:
		var roll := randf()
		var nw := 0 if roll < 0.55 else (1 if roll < 0.8 else 2)
		_weather_t = randf_range(150.0, 320.0)
		if nw != weather:
			Net.broadcast("sync_time", [clock, nw])
	if _sync_t <= 0.0:
		_sync_t = 2.5
		if Net.online:
			Net.broadcast("sync_time", [clock, weather])
	if _host_t <= 0.0:
		_host_t = 1.0
		for r in res:
			if r["depleted"] and clock >= r["regrow"]:
				r["depleted"] = false
				Net.broadcast("do_regrow", [r["id"]])
		_check_sleep()
	if _autosave_t > 120.0:
		_autosave_t = 0.0
		save_all()
		hud.toast("Autosaved", Color("8a6a4f"))

func _check_sleep() -> void:
	if not is_night():
		return
	if not player.is_sleeping():
		return
	for id in avatars.keys():
		var s: Array = remote_state.get(id, [])
		if s.size() < 7 or int(s[6]) != 3:
			return
	var day_start := clock - fmod(clock, Game.DAY_LEN)
	var morning := day_start + Game.DAY_LEN * 0.26
	if time_of_day() > 0.26:
		morning += Game.DAY_LEN
	Net.broadcast("do_wake", [morning])

# ---------------------------------------------------------------- avatars & chat
func ensure_avatar(id: int) -> void:
	if id == Net.my_id():
		return
	if avatars.has(id):
		var a0 = avatars[id]
		a0.build(Net.players.get(id, {}), true)
		return
	var a = AvatarS.new()
	add_child(a)
	a.build(Net.players.get(id, {"name": "Friend"}), true)
	a.position = Vector3(0, height_at(0, 0), 0)
	avatars[id] = a
	a.set_meta("target", a.position)
	a.set_meta("yaw", 0.0)
	a.set_meta("swing", 0)

func remove_avatar(id: int) -> void:
	if avatars.has(id):
		avatars[id].queue_free()
		avatars.erase(id)
	remote_state.erase(id)

func on_pstate(id: int, s: Array) -> void:
	if s.size() < 9:
		return
	if not avatars.has(id):
		if Net.players.has(id):
			ensure_avatar(id)
		else:
			return
	remote_state[id] = s
	var a = avatars[id]
	a.set_meta("target", s[0])
	a.set_meta("yaw", float(s[1]))
	a.speed = float(s[2])
	a.airborne = bool(s[3])
	a.emote = int(s[4])
	a.tool = int(s[5])
	a.action = int(s[6])
	a.bobber = s[7]
	if int(s[8]) != int(a.get_meta("swing")):
		a.set_meta("swing", int(s[8]))
		a.swing()

func _physics_process(delta: float) -> void:
	for id in avatars.keys():
		var a = avatars[id]
		var tgt: Vector3 = a.get_meta("target")
		if a.position.distance_to(tgt) > 8.0:
			a.position = tgt
		else:
			a.position = a.position.lerp(tgt, minf(1.0, delta * 12.0))
		a.rotation.y = lerp_angle(a.rotation.y, float(a.get_meta("yaw")), minf(1.0, delta * 12.0))

func chat_msg(id: int, text: String) -> void:
	var p: Dictionary = Net.players.get(id, {})
	var col: Color = Game.COLORS[int(p.get("outfit_color", 3)) % Game.COLORS.size()]
	hud.chat_add(Net.pname(id), text, col.lightened(0.3))
	Sfx.play("chat")
	if id != Net.my_id() and avatars.has(id):
		_bubble(avatars[id], text)
	elif id == Net.my_id() and player:
		_bubble(player.model, text)

func _bubble(n: Node3D, text: String) -> void:
	var l := Label3D.new()
	l.text = text if text.length() < 40 else text.substr(0, 38) + "..."
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 36
	l.outline_size = 10
	l.pixel_size = 0.005
	l.modulate = Color("4a3426")
	l.outline_modulate = Color("fff6e6")
	l.no_depth_test = true
	l.position = Vector3(0, 2.4, 0)
	n.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(4.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

func system_msg(text: String) -> void:
	if hud:
		hud.chat_add("", text, Color.WHITE)

# ---------------------------------------------------------------- host-side requests
func sv_harvest(sender: int, rid: int) -> void:
	if rid < 0 or rid >= res.size():
		return
	var r: Dictionary = res[rid]
	if r["depleted"]:
		return
	r["depleted"] = true
	r["regrow"] = clock + float(Game.RES_INFO[r["type"]]["regrow"]) * randf_range(0.8, 1.2)
	Net.broadcast("do_harvest", [rid, sender])

func sv_place(sender: int, type: String, pos: Vector3, rot: float) -> void:
	if not Game.BUILDS.has(type):
		return
	var k := key_for(type, pos)
	if k != "" and keys.has(k):
		return
	var bid := next_build
	next_build += 1
	Net.broadcast("do_place", [bid, type, pos, rot, sender])

func sv_remove(sender: int, bid: int) -> void:
	if builds.has(bid):
		Net.broadcast("do_remove", [bid, sender])

func sv_plant(sender: int, bid: int, crop: String) -> void:
	if not builds.has(bid) or not Game.CROPS.has(crop):
		return
	if builds[bid]["type"] != "garden" or builds[bid]["crop"] != "":
		return
	Net.broadcast("do_plot", [bid, crop, clock, sender, ""])

func sv_pick_plot(sender: int, bid: int) -> void:
	if not builds.has(bid):
		return
	var b: Dictionary = builds[bid]
	if b["crop"] == "" or plot_stage(b) < 3:
		return
	Net.broadcast("do_plot", [bid, "", 0.0, sender, b["crop"]])

# ---------------------------------------------------------------- events (everyone)
func cl_harvest(rid: int, by: int) -> void:
	if rid < 0 or rid >= res.size():
		return
	var r: Dictionary = res[rid]
	r["depleted"] = true
	_deplete_visual(r, false)
	if r["type"] == "tree" and player and r["pos"].distance_to(player.global_position) < 30.0:
		Sfx.play("chop", 0.6)
	if by == Net.my_id() and player:
		player.receive_loot(r)

func cl_regrow(rid: int) -> void:
	if rid < 0 or rid >= res.size():
		return
	var r: Dictionary = res[rid]
	r["depleted"] = false
	_regrow_visual(r)

func cl_place(bid: int, type: String, pos: Vector3, rot: float, by: int) -> void:
	if builds.has(bid) or not Game.BUILDS.has(type):
		return
	var snap: String = Game.BUILDS[type]["snap"]
	var leg := 0.0
	if snap == "floor":
		leg = pos.y - _min_ground(pos, 0.95) + 0.3
	elif snap == "wall":
		var along := Vector3(cos(rot), 0, -sin(rot))
		leg = pos.y - minf(minf(height_at(pos.x + along.x, pos.z + along.z), height_at(pos.x - along.x, pos.z - along.z)), height_at(pos.x, pos.z)) + 0.15
	var node: Node3D = factory.make(type, false, leg, bid)
	node.position = pos
	node.rotation.y = rot
	add_child(node)
	var body := node.get_node_or_null("Body")
	if body:
		body.set_meta("build_id", bid)
	var k := key_for(type, pos)
	builds[bid] = {"id": bid, "type": type, "pos": pos, "rot": rot, "crop": "", "t": 0.0, "node": node, "key": k, "stage": -1}
	if k != "":
		keys[k] = bid
	var cell := "%d:%d" % [floori(pos.x / 2.0), floori(pos.z / 2.0)]
	if snap == "floor":
		floor_y[cell] = pos.y
	elif snap == "roof":
		roof_y[cell] = pos.y
	if bid >= next_build:
		next_build = bid + 1
	if by >= 0:
		var pop := node.create_tween()
		node.scale = Vector3.ONE * 0.6
		pop.tween_property(node, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if player and pos.distance_to(player.global_position) < 25.0:
			Sfx.play("place")
	if by == Net.my_id() and player:
		player.on_placed(type)
	if Game.selftest == "host" and by > 1:
		print("HOST GOT BUILD ", type)

func cl_remove(bid: int, by: int) -> void:
	if not builds.has(bid):
		return
	var b: Dictionary = builds[bid]
	b["node"].queue_free()
	if b["key"] != "":
		keys.erase(b["key"])
	var cell := "%d:%d" % [floori(b["pos"].x / 2.0), floori(b["pos"].z / 2.0)]
	var snap: String = Game.BUILDS[b["type"]]["snap"]
	if snap == "floor":
		floor_y.erase(cell)
	elif snap == "roof":
		roof_y.erase(cell)
	builds.erase(bid)
	if player and b["pos"].distance_to(player.global_position) < 25.0:
		Sfx.play("pop", 0.7)
	if by == Net.my_id() and player:
		player.on_removed(b["type"], b["crop"])

func cl_plot(bid: int, crop: String, t: float, by: int, picked: String) -> void:
	if not builds.has(bid):
		return
	var b: Dictionary = builds[bid]
	b["crop"] = crop
	b["t"] = t
	b["stage"] = -2
	_update_gardens()
	if by == Net.my_id() and player:
		if picked != "":
			player.on_crop_picked(picked)
		else:
			player.on_planted(crop)

func cl_sync_time(c: float, w: int) -> void:
	if absf(c - clock) > 1.5:
		clock = c
	if w != weather:
		weather = w
		if w == 2:
			system_msg("Rain begins to patter on the leaves... fish love the rain!")
		elif w == 0:
			system_msg("The sky clears up.")

func cl_wake(c: float) -> void:
	clock = c
	if player:
		player.wake_up()

# ---------------------------------------------------------------- building helpers
func key_for(type: String, pos: Vector3) -> String:
	var snap: String = Game.BUILDS[type]["snap"]
	match snap:
		"floor":
			return "f:%d:%d" % [floori(pos.x / 2.0), floori(pos.z / 2.0)]
		"roof":
			return "r:%d:%d" % [floori(pos.x / 2.0), floori(pos.z / 2.0)]
		"wall":
			return "w:%d:%d" % [roundi(pos.x * 2.0), roundi(pos.z * 2.0)]
	return ""

func _min_ground(p: Vector3, r: float) -> float:
	var m := height_at(p.x, p.z)
	for o in [Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r)]:
		m = minf(m, height_at(p.x + o.x, p.z + o.y))
	return m

func _max_ground(p: Vector3, r: float) -> float:
	var m := height_at(p.x, p.z)
	for o in [Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r)]:
		m = maxf(m, height_at(p.x + o.x, p.z + o.y))
	return m

func _floor_height(cx: int, cz: int) -> float:
	for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var k := "%d:%d" % [cx + o.x, cz + o.y]
		if floor_y.has(k):
			return floor_y[k]
	var c := Vector3(cx * 2 + 1, 0, cz * 2 + 1)
	return maxf(_max_ground(c, 1.0) + 0.15, 0.35)

func _roof_height(cx: int, cz: int) -> float:
	var k := "%d:%d" % [cx, cz]
	if floor_y.has(k):
		return float(floor_y[k]) + 2.6
	for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var k2 := "%d:%d" % [cx + o.x, cz + o.y]
		if roof_y.has(k2):
			return roof_y[k2]
		if floor_y.has(k2):
			return float(floor_y[k2]) + 2.6
	return _max_ground(Vector3(cx * 2 + 1, 0, cz * 2 + 1), 1.0) + 2.6

func snap(type: String, hit: Vector3, rot_idx: int) -> Dictionary:
	var s: String = Game.BUILDS[type]["snap"]
	var cx := floori(hit.x / 2.0)
	var cz := floori(hit.z / 2.0)
	var out := {"pos": hit, "rot": 0.0}
	match s:
		"floor":
			out["pos"] = Vector3(cx * 2 + 1, _floor_height(cx, cz), cz * 2 + 1)
		"roof":
			out["pos"] = Vector3(cx * 2 + 1, _roof_height(cx, cz), cz * 2 + 1)
			out["rot"] = rot_idx * PI * 0.5
		"wall":
			var fx := hit.x - cx * 2
			var fz := hit.z - cz * 2
			var opts := [fz, 2.0 - fz, fx, 2.0 - fx]
			var best := 0
			for i in 4:
				if opts[i] < opts[best]:
					best = i
			var p := Vector3.ZERO
			var rot := 0.0
			var cells: Array = []
			match best:
				0:
					p = Vector3(cx * 2 + 1, 0, cz * 2)
					cells = ["%d:%d" % [cx, cz], "%d:%d" % [cx, cz - 1]]
				1:
					p = Vector3(cx * 2 + 1, 0, cz * 2 + 2)
					cells = ["%d:%d" % [cx, cz], "%d:%d" % [cx, cz + 1]]
				2:
					p = Vector3(cx * 2, 0, cz * 2 + 1)
					rot = PI * 0.5
					cells = ["%d:%d" % [cx, cz], "%d:%d" % [cx - 1, cz]]
				3:
					p = Vector3(cx * 2 + 2, 0, cz * 2 + 1)
					rot = PI * 0.5
					cells = ["%d:%d" % [cx, cz], "%d:%d" % [cx + 1, cz]]
			if rot_idx % 2 == 1:
				rot += PI
			var y := -999.0
			for c in cells:
				if floor_y.has(c):
					y = maxf(y, float(floor_y[c]))
			if y < -900.0:
				var along := Vector3(cos(rot), 0, -sin(rot))
				y = maxf(maxf(height_at(p.x + along.x, p.z + along.z), height_at(p.x - along.x, p.z - along.z)), height_at(p.x, p.z)) + 0.02
			p.y = y
			out["pos"] = p
			out["rot"] = rot
		_:
			out["pos"] = Vector3(snappedf(hit.x, 0.25), hit.y, snappedf(hit.z, 0.25))
			out["rot"] = rot_idx * PI * 0.25
	out["key"] = key_for(type, out["pos"])
	return out

func is_under_roof(p: Vector3) -> bool:
	var k := "%d:%d" % [floori(p.x / 2.0), floori(p.z / 2.0)]
	return roof_y.has(k) and float(roof_y[k]) > p.y + 0.5

func warmth_near(p: Vector3) -> bool:
	for b in builds.values():
		var t: String = b["type"]
		if t == "campfire" and b["pos"].distance_to(p) < 4.8:
			return true
		if (t == "torch" or t == "pumpkin_lamp" or t == "crystal_lamp") and b["pos"].distance_to(p) < 2.6:
			return true
	return false

func near_build(p: Vector3, type: String, dist: float) -> bool:
	for b in builds.values():
		if b["type"] == type and b["pos"].distance_to(p) < dist:
			return true
	return false

func plot_stage(b: Dictionary) -> int:
	if b["crop"] == "":
		return -1
	var grow: float = Game.CROPS[b["crop"]]["time"]
	var f := (clock - float(b["t"])) / grow
	if f >= 1.0:
		return 3
	return clampi(int(f * 3.0), 0, 2)

func plot_progress(b: Dictionary) -> float:
	if b["crop"] == "":
		return 0.0
	return clampf((clock - float(b["t"])) / float(Game.CROPS[b["crop"]]["time"]), 0.0, 1.0)

func _update_gardens() -> void:
	for b in builds.values():
		if b["type"] != "garden":
			continue
		var st := plot_stage(b)
		if st == b["stage"]:
			continue
		b["stage"] = st
		var holder: Node3D = b["node"].get_node("Crop")
		for c in holder.get_children():
			c.queue_free()
		if st >= 0:
			var rng := RandomNumberGenerator.new()
			rng.seed = b["id"]
			holder.add_child(factory.crop_model(b["crop"], st, rng))
			if st == 3:
				var sp := Game.particles("sparkle")
				sp.one_shot = false
				sp.amount = 4
				sp.lifetime = 1.5
				sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
				sp.emission_box_extents = Vector3(0.8, 0.1, 0.8)
				sp.emitting = true
				holder.add_child(sp)

# ---------------------------------------------------------------- state & saving
func get_state() -> Dictionary:
	var dep: Array = []
	for r in res:
		if r["depleted"]:
			dep.append(r["id"])
	var bl: Array = []
	for b in builds.values():
		bl.append([b["id"], b["type"], Game.arr3(b["pos"]), snappedf(b["rot"], 0.001), b["crop"], b["t"]])
	return {"seed": seed_val, "clock": clock, "weather": weather, "next_build": next_build, "depleted": dep, "builds": bl}

func _apply_state(state: Dictionary) -> void:
	for b in state.get("builds", []):
		if b is Array and b.size() >= 6:
			cl_place(int(b[0]), str(b[1]), Game.v3(b[2]), float(b[3]), -1)
			if str(b[4]) != "" and builds.has(int(b[0])):
				builds[int(b[0])]["crop"] = str(b[4])
				builds[int(b[0])]["t"] = float(b[5])
	for rid in state.get("depleted", []):
		var i := int(rid)
		if i >= 0 and i < res.size():
			res[i]["depleted"] = true
			res[i]["regrow"] = clock + 60.0
			_deplete_visual(res[i], true)
	_update_gardens()

func save_all() -> void:
	if Net.is_host():
		var st := get_state()
		st.erase("depleted")
		Game.save_world(st)
	if player:
		Game.save_player(Game.player_key(), player.get_data())

func quit_to_menu() -> void:
	save_all()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Net.leave()
	main.show_menu("")

# ---------------------------------------------------------------- self-test (CI)
func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _run_selftest() -> void:
	await _wait(1.5)
	match Game.selftest:
		"solo":
			await _selftest_solo()
		"shots":
			await _shots()
		"host":
			await _wait(40.0)
			print("HOST DONE builds=", builds.size())
			get_tree().quit()
		"join":
			print("JOIN OK players=", Net.players.size())
			await _wait(1.0)
			player.inv = {"wood": 50, "stone": 50, "fiber": 20, "flower": 10}
			player.start_build("campfire")
			Net.to_server("req_place", ["campfire", player.global_position + Vector3(3, 0, 0), 0.0])
			Net.send_chat("hello from the selftest!")
			var near: Array = res_near(player.global_position)
			for rid in near:
				if not res[rid]["depleted"] and res[rid]["type"] in ["stick", "pebble", "flower", "bush"]:
					Net.to_server("req_harvest", [rid])
					break
			await _wait(4.0)
			print("JOIN DONE builds=", builds.size(), " inv=", player.inv)
			get_tree().quit()

func _shots() -> void:
	print("T+ world ready ", Time.get_ticks_msec())
	var p = player
	p.inv = {"wood": 50, "stone": 50, "fiber": 20, "flower": 10, "axe": 1, "rod": 1}
	await _wait(3.0)
	# walking, camera behind
	Input.action_press("forward")
	await _wait(1.6)
	main._shot("03_walk_behind")
	Input.action_release("forward")
	# face close-up: camera in front of the character
	p.yaw = p.model.rotation.y
	p.pitch = -0.15
	p.zoom = 2.6
	await _wait(1.5)
	main._shot("04_face")
	# running, side view
	p.yaw = p.model.rotation.y + PI * 0.5
	Input.action_press("run")
	Input.action_press("left")
	await _wait(0.9)
	main._shot("05_run_side")
	Input.action_release("left")
	Input.action_release("run")
	await _wait(0.8)
	p.zoom = 3.2
	p.set_emote(2)
	await _wait(1.2)
	main._shot("06_dance")
	p.set_emote(1)
	await _wait(1.0)
	main._shot("07_wave")
	p.set_emote(0)
	p.select_tool(1)
	p.model.swing()
	await _wait(0.2)
	main._shot("08_chop_windup")
	await _wait(1.0)
	# landscape
	p.zoom = 10.0
	p.pitch = -0.45
	p.yaw = 0.8
	await _wait(1.5)
	main._shot("09_landscape")
	p.yaw = -2.2
	await _wait(1.0)
	main._shot("10_landscape2")
	# dock
	p.global_position = dock_a + dock_dir * 6.0 + Vector3(0, 1.0, 0)
	p.yaw = atan2(dock_dir.x, dock_dir.z)
	p.zoom = 6.0
	p.pitch = -0.3
	await _wait(1.5)
	main._shot("11_dock")
	# evening at the starter campfire
	clock = Game.DAY_LEN * 0.77
	p.global_position = Vector3(-1.0, height_at(-1.0, 0.5) + 0.5, 0.5)
	p.yaw = -0.6
	p.zoom = 5.0
	await _wait(1.5)
	main._shot("12_sunset_camp")
	clock = Game.DAY_LEN * 0.95
	await _wait(1.5)
	main._shot("13_night")
	print("SHOTS DONE")
	get_tree().quit()

func _selftest_solo() -> void:
	var p = player
	p.inv = {"wood": 200, "stone": 200, "fiber": 100, "flower": 50, "berries": 20, "mushroom": 10, "raw_fish": 5,
		"carrot": 5, "pumpkin": 4, "strawberry": 4, "carrot_seeds": 3, "crystal": 2, "old_boot": 1, "golden_fish": 1}
	for r in Game.RECIPES:
		if r["station"] == "":
			p.craft(r)
	print("ST crafted tools: ", p.inv.get("axe", 0), p.inv.get("pickaxe", 0), p.inv.get("rod", 0))
	for i in 4:
		p.select_tool(i)
		await _wait(0.1)
	# place every build in a row
	var base: Vector3 = p.global_position + Vector3(6, 0, 6)
	var i := 0
	for type in Game.BUILD_ORDER:
		var hit := Vector3(base.x + (i % 6) * 3.0, 0, base.z + (i / 6) * 3.0)
		hit.y = height_at(hit.x, hit.z)
		var sn := snap(type, hit, i % 4)
		Net.to_server("req_place", [type, sn["pos"], sn["rot"]])
		i += 1
	await _wait(0.5)
	print("ST builds placed: ", builds.size())
	# ghost previews for every type
	for type in Game.BUILD_ORDER:
		p.start_build(type)
		await _wait(0.05)
	p.end_build()
	# house: floor, walls, roof
	var hc := Vector3(-14, 0, -10)
	hc.y = height_at(hc.x, hc.z)
	var f := snap("floor", hc, 0)
	Net.to_server("req_place", ["floor", f["pos"], 0.0])
	await _wait(0.1)
	for off in [Vector3(0.05, 0, 0.9), Vector3(0.9, 0, 0.0), Vector3(1.95, 0, 0.9), Vector3(0.9, 0, 1.95)]:
		var w := snap("wall", f["pos"] - Vector3(1, 0, 1) + off, 0)
		Net.to_server("req_place", ["door" if off.x > 1.5 else "wall", w["pos"], w["rot"]])
	var rf := snap("roof", f["pos"], 0)
	Net.to_server("req_place", ["peak_roof", rf["pos"], rf["rot"]])
	await _wait(0.3)
	print("ST under roof check: ", is_under_roof(f["pos"] + Vector3(0, 0.1, 0)))
	# harvest some resources
	var got := 0
	for r in res:
		if r["type"] in ["tree", "rock", "bush", "stick"] and not r["depleted"] and got < 6:
			Net.to_server("req_harvest", [r["id"]])
			got += 1
	await _wait(1.2)
	# cooking at a campfire
	for b in builds.values():
		if b["type"] == "campfire":
			p.global_position = b["pos"] + Vector3(1.5, 0.5, 0)
	await _wait(0.3)
	for r in Game.RECIPES:
		if r["station"] == "campfire":
			p.craft(r)
	print("ST cooked: ", p.stats.get("cooked", 0))
	p.eat("grilled_fish")
	p.eat_best()
	# garden
	for b in builds.values():
		if b["type"] == "garden":
			Net.to_server("req_plant", [b["id"], "carrot"])
			await _wait(0.2)
			clock += 500.0
			_update_gardens()
			Net.to_server("req_pick_plot", [b["id"]])
	await _wait(0.3)
	print("ST crops: ", p.stats.get("crops", 0))
	# fishing
	p.select_tool(3)
	p.debug_catch()
	p.debug_catch()
	print("ST fish: ", p.stats.get("fish", 0))
	# hud panels
	for pn in ["bag", "cook", "build", "journal", "emote", "pause"]:
		hud.open_panel(pn)
		await _wait(0.1)
		hud.close_panel()
	hud.toast("selftest toast")
	hud.chat_add("Tester", "hi [b]there[/b]", Color.RED)
	Net.send_chat("chat test")
	for e in 6:
		p.set_emote(e)
		await _wait(0.2)
	# weather + night + sleep
	weather = 2
	clock = Game.DAY_LEN * 2.9
	await _wait(0.5)
	for b in builds.values():
		if b["type"] == "bed":
			p.try_interact_build(b)
	await _wait(1.5)
	print("ST slept: ", p.stats.get("slept", 0), " clock=", clock)
	p.select_tool(1)
	for k in 3:
		p.use_tool()
		await _wait(0.6)
	# remove a build
	var first_id: int = builds.keys()[0]
	Net.to_server("req_remove", [first_id])
	await _wait(0.3)
	save_all()
	p.check_journal()
	print("ST journal: ", p.journal.keys())
	print("SELFTEST OK")
	await _wait(0.5)
	quit_to_menu()
