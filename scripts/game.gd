extends Node
## Global data, settings, save/load and shared visual helpers.

const PROFILE_PATH := "user://profile.json"
const WORLD_PATH := "user://world_save.json"
const PLAYERS_PATH := "user://players.json"
const DEFAULT_PORT := 24680
const DAY_LEN := 720.0

var selftest := ""
var mode := "solo"
var join_ip := "127.0.0.1"
var port := DEFAULT_PORT
var fresh_world := false

var profile := {"name": "Wanderer", "skin": 1, "hair": 0, "hair_color": 1, "hat": 0, "hat_color": 0, "outfit": 0, "outfit_color": 3, "pants": 9}
var settings := {"sens": 0.25, "music": 0.5, "sfx": 0.8, "last_ip": "127.0.0.1", "quality": 2}

const SKIN := [Color("ffe3c8"), Color("f7d0ab"), Color("ebb98f"), Color("d79f72"), Color("b8805a"),
	Color("94603f"), Color("70462b"), Color("4e301f")]
const HAIRS := ["Short", "Messy", "Long", "Ponytail", "Pigtails", "Bob", "Curly", "Buns", "Spiky", "Buzz"]
const HAIR_COLORS := [Color("2b1d16"), Color("5a3a24"), Color("8b5a2b"), Color("c98a4b"), Color("e8c37a"),
	Color("f4e6bd"), Color("b8452f"), Color("e8e4dc"), Color("7a5cc4"), Color("f29ac0"), Color("4fb3a9")]
const HATS := ["None", "Beanie", "Straw Hat", "Leaf Sprout", "Mushroom Cap", "Flower Crown", "Wizard Hat", "Bucket Hat", "Bow"]
const OUTFITS := ["Sweater", "Overalls", "Scarf", "Backpack", "Hoodie", "Dress", "Jacket"]
const COLORS := [Color("e86f6f"), Color("f2b84b"), Color("7cc47f"), Color("6fa8dc"), Color("b48ad9"),
	Color("f7f3e8"), Color("6b5244"), Color("f29ac0"), Color("4fb3a9"), Color("3d4f7a")]

const ITEMS := {
	"wood": {"name": "Wood", "color": Color("a0703f")},
	"stone": {"name": "Stone", "color": Color("9aa0a6")},
	"fiber": {"name": "Fiber", "color": Color("b5c95a")},
	"flower": {"name": "Flower", "color": Color("f5a3c7")},
	"crystal": {"name": "Crystal", "color": Color("9fe3ff")},
	"berries": {"name": "Berries", "color": Color("d94f6b"), "food": 10},
	"mushroom": {"name": "Mushroom", "color": Color("d9a066"), "food": 6},
	"raw_fish": {"name": "Raw Fish", "color": Color("8fb8d9"), "food": 4},
	"carrot": {"name": "Carrot", "color": Color("f08c2e"), "food": 10},
	"pumpkin": {"name": "Pumpkin", "color": Color("f0a030"), "food": 14},
	"strawberry": {"name": "Strawberry", "color": Color("ff5c6c"), "food": 10},
	"carrot_seeds": {"name": "Carrot Seeds", "color": Color("c9a26b")},
	"pumpkin_seeds": {"name": "Pumpkin Seeds", "color": Color("e8d9a0")},
	"strawberry_seeds": {"name": "Strawberry Seeds", "color": Color("e8b0b0")},
	"grilled_fish": {"name": "Grilled Fish", "color": Color("d99a5b"), "food": 35},
	"roast_mushroom": {"name": "Roast Mushroom", "color": Color("b5763f"), "food": 22},
	"berry_tart": {"name": "Berry Tart", "color": Color("c74a6a"), "food": 32},
	"veggie_stew": {"name": "Veggie Stew", "color": Color("d98b3a"), "food": 50, "warm": 25},
	"fish_soup": {"name": "Fish Soup", "color": Color("e8d3a8"), "food": 60, "warm": 30},
	"pumpkin_pie": {"name": "Pumpkin Pie", "color": Color("e39a3b"), "food": 55},
	"flower_tea": {"name": "Flower Tea", "color": Color("e6b5d0"), "food": 8, "warm": 45},
	"strawberry_jam_toast": {"name": "Jam Toast", "color": Color("e05a6a"), "food": 40},
	"old_boot": {"name": "Old Boot", "color": Color("6b4f3a")},
	"golden_fish": {"name": "Golden Carp", "color": Color("ffd34d")},
	"axe": {"name": "Axe", "color": Color("c0c4c8"), "tool": true},
	"pickaxe": {"name": "Pickaxe", "color": Color("a8acb0"), "tool": true},
	"rod": {"name": "Fishing Rod", "color": Color("c99a65"), "tool": true},
}

const RECIPES := [
	{"out": "axe", "n": 1, "cost": {"wood": 3, "stone": 2}, "station": ""},
	{"out": "pickaxe", "n": 1, "cost": {"wood": 3, "stone": 3}, "station": ""},
	{"out": "rod", "n": 1, "cost": {"wood": 4, "fiber": 3}, "station": ""},
	{"out": "grilled_fish", "n": 1, "cost": {"raw_fish": 1}, "station": "campfire"},
	{"out": "roast_mushroom", "n": 1, "cost": {"mushroom": 2}, "station": "campfire"},
	{"out": "berry_tart", "n": 1, "cost": {"berries": 4}, "station": "campfire"},
	{"out": "flower_tea", "n": 1, "cost": {"flower": 2}, "station": "campfire"},
	{"out": "veggie_stew", "n": 1, "cost": {"carrot": 2, "mushroom": 1}, "station": "campfire"},
	{"out": "fish_soup", "n": 1, "cost": {"raw_fish": 2, "carrot": 1}, "station": "campfire"},
	{"out": "pumpkin_pie", "n": 1, "cost": {"pumpkin": 1, "berries": 2}, "station": "campfire"},
	{"out": "strawberry_jam_toast", "n": 1, "cost": {"strawberry": 2, "wood": 1}, "station": "campfire"},
]

## snap: floor / wall / roof / free.  cat: structure / furniture / decor
const BUILDS := {
	"floor": {"name": "Wood Floor", "cost": {"wood": 4}, "snap": "floor", "cat": "structure"},
	"stone_floor": {"name": "Stone Floor", "cost": {"stone": 4}, "snap": "floor", "cat": "structure"},
	"wall": {"name": "Log Wall", "cost": {"wood": 4}, "snap": "wall", "cat": "structure"},
	"window": {"name": "Window Wall", "cost": {"wood": 4, "flower": 1}, "snap": "wall", "cat": "structure"},
	"door": {"name": "Doorway", "cost": {"wood": 3}, "snap": "wall", "cat": "structure"},
	"roof": {"name": "Thatch Roof", "cost": {"wood": 2, "fiber": 2}, "snap": "roof", "cat": "structure"},
	"peak_roof": {"name": "Peaked Roof", "cost": {"wood": 3, "stone": 1}, "snap": "roof", "cat": "structure"},
	"fence": {"name": "Fence", "cost": {"wood": 2}, "snap": "free", "cat": "structure"},
	"campfire": {"name": "Campfire", "cost": {"wood": 3, "stone": 3}, "snap": "free", "cat": "furniture"},
	"bed": {"name": "Cozy Bed", "cost": {"wood": 6, "fiber": 4, "flower": 2}, "snap": "free", "cat": "furniture"},
	"garden": {"name": "Garden Plot", "cost": {"wood": 3, "stone": 1}, "snap": "free", "cat": "furniture"},
	"chair": {"name": "Chair", "cost": {"wood": 3}, "snap": "free", "cat": "furniture"},
	"stool": {"name": "Stool", "cost": {"wood": 2}, "snap": "free", "cat": "furniture"},
	"bench": {"name": "Bench", "cost": {"wood": 4}, "snap": "free", "cat": "furniture"},
	"table": {"name": "Table", "cost": {"wood": 4}, "snap": "free", "cat": "furniture"},
	"bookshelf": {"name": "Bookshelf", "cost": {"wood": 6, "fiber": 2}, "snap": "free", "cat": "furniture"},
	"lantern": {"name": "Lantern Post", "cost": {"wood": 2, "stone": 2}, "snap": "free", "cat": "decor"},
	"torch": {"name": "Tiki Torch", "cost": {"wood": 2, "fiber": 1}, "snap": "free", "cat": "decor"},
	"rug": {"name": "Round Rug", "cost": {"fiber": 4, "flower": 2}, "snap": "free", "cat": "decor"},
	"picnic": {"name": "Picnic Blanket", "cost": {"fiber": 4, "berries": 2}, "snap": "free", "cat": "decor"},
	"flower_pot": {"name": "Flower Pot", "cost": {"stone": 2, "flower": 3}, "snap": "free", "cat": "decor"},
	"bird_house": {"name": "Bird House", "cost": {"wood": 3}, "snap": "free", "cat": "decor"},
	"crystal_lamp": {"name": "Crystal Lamp", "cost": {"crystal": 1, "stone": 2}, "snap": "free", "cat": "decor"},
	"pumpkin_lamp": {"name": "Pumpkin Lantern", "cost": {"pumpkin": 1}, "snap": "free", "cat": "decor"},
	"boot_planter": {"name": "Boot Planter", "cost": {"old_boot": 1, "flower": 2}, "snap": "free", "cat": "decor"},
	"fish_trophy": {"name": "Golden Trophy", "cost": {"golden_fish": 1, "wood": 2}, "snap": "free", "cat": "decor"},
}
const BUILD_ORDER := ["floor", "stone_floor", "wall", "window", "door", "roof", "peak_roof", "fence",
	"campfire", "bed", "garden", "chair", "stool", "bench", "table", "bookshelf",
	"lantern", "torch", "rug", "picnic", "flower_pot", "bird_house", "crystal_lamp", "pumpkin_lamp", "boot_planter", "fish_trophy"]

const RES_INFO := {
	"tree": {"hits": 4, "regrow": 300.0, "reach": 2.6},
	"rock": {"hits": 3, "regrow": 360.0, "reach": 2.3},
	"bush": {"hits": 0, "regrow": 150.0, "reach": 1.9},
	"mushroom": {"hits": 0, "regrow": 200.0, "reach": 1.6},
	"flower": {"hits": 0, "regrow": 160.0, "reach": 1.6},
	"stick": {"hits": 0, "regrow": 110.0, "reach": 1.6},
	"pebble": {"hits": 0, "regrow": 110.0, "reach": 1.6},
}
const SEATS := ["chair", "stool", "bench"]

const CROPS := {
	"carrot": {"seed": "carrot_seeds", "time": 120.0, "color": Color("f08c2e")},
	"strawberry": {"seed": "strawberry_seeds", "time": 150.0, "color": Color("ff5c6c")},
	"pumpkin": {"seed": "pumpkin_seeds", "time": 200.0, "color": Color("f0a030")},
}

const FISH := [
	{"id": "minnow", "name": "Minnow", "w": 30.0, "diff": 0.12, "size": [4, 9], "when": "any", "color": Color("b9c7cf")},
	{"id": "bluegill", "name": "Bluegill", "w": 22.0, "diff": 0.22, "size": [8, 18], "when": "any", "color": Color("6f9fd8")},
	{"id": "perch", "name": "Perch", "w": 16.0, "diff": 0.32, "size": [12, 30], "when": "day", "color": Color("c9c25a")},
	{"id": "trout", "name": "Trout", "w": 14.0, "diff": 0.42, "size": [20, 50], "when": "any", "color": Color("9fae7c")},
	{"id": "catfish", "name": "Catfish", "w": 12.0, "diff": 0.48, "size": [30, 80], "when": "night", "color": Color("7a6a5a")},
	{"id": "rainbow", "name": "Rainbow Trout", "w": 12.0, "diff": 0.52, "size": [25, 60], "when": "rain", "color": Color("e99ab8")},
	{"id": "salmon", "name": "Salmon", "w": 7.0, "diff": 0.62, "size": [40, 90], "when": "any", "color": Color("f08a6a")},
	{"id": "koi", "name": "Koi", "w": 5.0, "diff": 0.58, "size": [30, 70], "when": "day", "color": Color("ff8c3a")},
	{"id": "moonfish", "name": "Moonfish", "w": 4.0, "diff": 0.72, "size": [20, 45], "when": "night", "color": Color("c8d8ff")},
	{"id": "golden", "name": "Golden Carp", "w": 1.2, "diff": 0.88, "size": [50, 100], "when": "any", "color": Color("ffd34d")},
	{"id": "boot", "name": "Old Boot", "w": 8.0, "diff": 0.05, "size": [25, 30], "when": "any", "color": Color("6b4f3a")},
]

const TASKS := [
	{"id": "wood", "text": "Gather 5 wood (pick up sticks!)", "stat": "wood", "need": 5},
	{"id": "axe", "text": "Craft an axe", "stat": "craft_axe", "need": 1},
	{"id": "fire", "text": "Build a campfire", "stat": "build_campfire", "need": 1},
	{"id": "cook", "text": "Cook a meal at a campfire", "stat": "cooked", "need": 1},
	{"id": "rod", "text": "Craft a fishing rod", "stat": "craft_rod", "need": 1},
	{"id": "fish1", "text": "Catch your first fish", "stat": "fish", "need": 1},
	{"id": "floor", "text": "Lay down 4 floors", "stat": "floors", "need": 4},
	{"id": "walls", "text": "Put up 6 walls", "stat": "walls", "need": 6},
	{"id": "roof", "text": "Put a roof over your head", "stat": "roofs", "need": 1},
	{"id": "bed", "text": "Build a bed and sleep through a night", "stat": "slept", "need": 1},
	{"id": "garden", "text": "Plant seeds in a garden plot", "stat": "planted", "need": 1},
	{"id": "crop", "text": "Harvest 5 crops", "stat": "crops", "need": 5},
	{"id": "decor", "text": "Place 8 cozy decorations", "stat": "decor", "need": 8},
	{"id": "species", "text": "Catch 6 kinds of fish", "stat": "species", "need": 6},
	{"id": "golden", "text": "Catch the legendary Golden Carp", "stat": "golden", "need": 1},
]

# ---------------------------------------------------------------- meshes / materials
var m_box: BoxMesh
var m_sphere: SphereMesh
var m_sphere_lo: SphereMesh
var m_sphere_tiny: SphereMesh
var m_cyl: CylinderMesh
var m_cone: CylinderMesh
var m_pot: CylinderMesh
var m_prism: PrismMesh
var m_torus: TorusMesh
var m_capsule: CapsuleMesh
var _mats := {}
var _outline: StandardMaterial3D
var _ghost_ok: StandardMaterial3D
var _ghost_bad: StandardMaterial3D
var ghost_valid := true
var glass: StandardMaterial3D

func _ready() -> void:
	m_box = BoxMesh.new()
	m_sphere = SphereMesh.new()
	m_sphere.radial_segments = 20
	m_sphere.rings = 10
	m_sphere_lo = SphereMesh.new()
	m_sphere_lo.radial_segments = 10
	m_sphere_lo.rings = 6
	m_sphere_tiny = SphereMesh.new()
	m_sphere_tiny.radial_segments = 7
	m_sphere_tiny.rings = 4
	m_cyl = CylinderMesh.new()
	m_cyl.height = 1.0
	m_cyl.radial_segments = 14
	m_cone = CylinderMesh.new()
	m_cone.height = 1.0
	m_cone.top_radius = 0.0
	m_cone.radial_segments = 14
	m_pot = CylinderMesh.new()
	m_pot.height = 1.0
	m_pot.top_radius = 0.5
	m_pot.bottom_radius = 0.36
	m_prism = PrismMesh.new()
	m_capsule = CapsuleMesh.new()
	m_capsule.radius = 0.5
	m_capsule.height = 2.0
	m_capsule.radial_segments = 14
	m_capsule.rings = 4
	m_torus = TorusMesh.new()
	m_torus.inner_radius = 0.38
	m_torus.outer_radius = 0.5
	_outline = StandardMaterial3D.new()
	_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outline.albedo_color = Color(0.2, 0.13, 0.1)
	_outline.cull_mode = BaseMaterial3D.CULL_FRONT
	_outline.grow = true
	_outline.grow_amount = 0.022
	_ghost_ok = _make_ghost(Color(0.5, 1.0, 0.6, 0.45))
	_ghost_bad = _make_ghost(Color(1.0, 0.4, 0.4, 0.45))
	glass = StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.92, 1.0, 0.45)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	_setup_input()
	load_profile()

func _make_ghost(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = false
	return m

func ghost_mat() -> StandardMaterial3D:
	return _ghost_ok if ghost_valid else _ghost_bad

func mat(c: Color, emissive: float = 0.0) -> StandardMaterial3D:
	var key := c.to_html() + "_" + str(emissive)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.8
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	_mats[key] = m
	return m

func outlined(c: Color) -> StandardMaterial3D:
	var key := "o_" + c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.6
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	m.next_pass = _outline
	_mats[key] = m
	return m

func part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, scl: Vector3, rot: Vector3 = Vector3.ZERO, outline: bool = false, emis: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if outline:
		mi.material_override = outlined(c)
	else:
		mi.material_override = mat(c, emis)
	mi.position = pos
	mi.scale = scl
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

func particles(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.1, 0.1)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.vertex_color_use_as_albedo = true
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = pm
	p.mesh = qm
	match kind:
		"sparks":
			p.amount = 14
			p.lifetime = 1.2
			p.direction = Vector3.UP
			p.spread = 25.0
			p.initial_velocity_min = 0.6
			p.initial_velocity_max = 1.4
			p.gravity = Vector3(0, 0.4, 0)
			p.scale_amount_min = 0.4
			p.scale_amount_max = 0.9
			p.color = Color(1.0, 0.7, 0.3)
			pm.emission_enabled = true
			pm.emission = Color(1.0, 0.6, 0.2)
			pm.emission_energy_multiplier = 3.0
		"smoke":
			p.amount = 10
			p.lifetime = 3.0
			p.direction = Vector3.UP
			p.spread = 12.0
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 0.9
			p.gravity = Vector3(0.15, 0.1, 0)
			p.scale_amount_min = 2.0
			p.scale_amount_max = 4.0
			p.color = Color(0.85, 0.85, 0.85, 0.25)
		"chips":
			p.amount = 12
			p.lifetime = 0.7
			p.one_shot = true
			p.explosiveness = 0.95
			p.direction = Vector3.UP
			p.spread = 70.0
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 4.0
			p.gravity = Vector3(0, -9.8, 0)
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.2
			p.color = Color("c99a65")
		"splash":
			p.amount = 20
			p.lifetime = 0.8
			p.one_shot = true
			p.explosiveness = 0.95
			p.direction = Vector3.UP
			p.spread = 40.0
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 3.5
			p.gravity = Vector3(0, -9.8, 0)
			p.color = Color(0.8, 0.93, 1.0, 0.9)
		"dust":
			p.amount = 8
			p.lifetime = 0.7
			p.one_shot = true
			p.explosiveness = 0.9
			p.direction = Vector3.UP
			p.spread = 80.0
			p.initial_velocity_min = 0.6
			p.initial_velocity_max = 1.4
			p.gravity = Vector3(0, -0.5, 0)
			p.scale_amount_min = 1.2
			p.scale_amount_max = 2.4
			p.color = Color(0.86, 0.8, 0.68, 0.55)
		"sparkle":
			p.amount = 16
			p.lifetime = 1.0
			p.one_shot = true
			p.explosiveness = 0.8
			p.direction = Vector3.UP
			p.spread = 180.0
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 2.0
			p.gravity = Vector3(0, 0.5, 0)
			p.color = Color(1.0, 0.95, 0.6)
			pm.emission_enabled = true
			pm.emission = Color(1.0, 0.9, 0.5)
			pm.emission_energy_multiplier = 2.0
	return p

# ---------------------------------------------------------------- merged vertex-colored meshes
var _merged := {}
var vc_mat: StandardMaterial3D

func tf(pos: Vector3, scl: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	var r := Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))
	return Transform3D(Basis.from_euler(r) * Basis.from_scale(scl), pos)

func get_vc_mat() -> StandardMaterial3D:
	if vc_mat == null:
		vc_mat = StandardMaterial3D.new()
		vc_mat.vertex_color_use_as_albedo = true
		vc_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		vc_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
		vc_mat.roughness = 0.85
		vc_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		vc_mat.distance_fade_min_distance = 0.9
		vc_mat.distance_fade_max_distance = 2.4
	return vc_mat

var vc_wind: ShaderMaterial

## Vertex-coloured toon material whose upper parts sway in the wind (trees, bushes, shrubs, flowers).
func get_vc_wind() -> ShaderMaterial:
	if vc_wind == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode diffuse_toon, specular_toon;
uniform float wind = 1.0;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y - 0.25, 0.0);
	float ph = wp.x * 0.13 + wp.z * 0.11;
	float s = sin(TIME * 1.1 + ph) * 0.6 + sin(TIME * 2.3 + ph * 1.7) * 0.25 + sin(TIME * 5.1 + ph * 3.0 + VERTEX.y) * 0.08;
	VERTEX.x += s * h * 0.03 * wind;
	VERTEX.z += cos(TIME * 0.9 + ph) * h * 0.018 * wind;
}
void fragment() {
	float d = length(VERTEX);
	if (d < 3.4) {
		float keep = smoothstep(1.1, 3.4, d);
		float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (keep < n) {
			discard;
		}
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
}
"""
		vc_wind = ShaderMaterial.new()
		vc_wind.shader = sh
	return vc_wind

## parts: Array of [Mesh, Transform3D, Color]. Cached by key.
func merged(key: String, parts: Array) -> ArrayMesh:
	if key != "" and _merged.has(key):
		return _merged[key]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for p in parts:
		var m: Mesh = p[0]
		var t: Transform3D = p[1]
		var c: Color = p[2]
		var arr := m.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ix = arr[Mesh.ARRAY_INDEX]
		var base := verts.size()
		var nb := t.basis.inverse().transposed()
		for i in v.size():
			verts.append(t * v[i])
			if i < n.size():
				norms.append((nb * n[i]).normalized())
			else:
				norms.append(Vector3.UP)
			cols.append(c)
		if ix is PackedInt32Array and ix.size() > 0:
			for i in ix:
				idx.append(base + i)
		else:
			for i in v.size():
				idx.append(base + i)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	if key != "":
		_merged[key] = am
	return am

# ---------------------------------------------------------------- inventory helpers
func item_name(id: String) -> String:
	if ITEMS.has(id):
		return ITEMS[id]["name"]
	return id.capitalize()

func item_color(id: String) -> Color:
	if ITEMS.has(id):
		return ITEMS[id]["color"]
	return Color.WHITE

func cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost.keys():
		parts.append("%d %s" % [int(cost[k]), item_name(k)])
	return ", ".join(parts)

func fish_by_id(id: String) -> Dictionary:
	for f in FISH:
		if f["id"] == id:
			return f
	return FISH[0]

# ---------------------------------------------------------------- input map
func _setup_input() -> void:
	_act("forward", [KEY_W, KEY_UP])
	_act("back", [KEY_S, KEY_DOWN])
	_act("left", [KEY_A, KEY_LEFT])
	_act("right", [KEY_D, KEY_RIGHT])
	_act("jump", [KEY_SPACE])
	_act("run", [KEY_SHIFT])
	_act("interact", [KEY_E])
	_act("use", [], MOUSE_BUTTON_LEFT)
	_act("cancel", [], MOUSE_BUTTON_RIGHT)
	_act("inventory", [KEY_TAB, KEY_I])
	_act("build", [KEY_B])
	_act("journal", [KEY_J])
	_act("chat", [KEY_T, KEY_ENTER])
	_act("emote", [KEY_G])
	_act("eat", [KEY_Q])
	_act("rotate", [KEY_R])
	_act("remove", [KEY_X])
	_act("pause", [KEY_ESCAPE])
	_act("quicksave", [KEY_F5])
	_act("tool1", [KEY_1])
	_act("tool2", [KEY_2])
	_act("tool3", [KEY_3])
	_act("tool4", [KEY_4])
	_act("zoom_in", [], MOUSE_BUTTON_WHEEL_UP)
	_act("zoom_out", [], MOUSE_BUTTON_WHEEL_DOWN)

func _act(action: String, keys: Array, mouse: int = -1) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	if mouse >= 0:
		var m := InputEventMouseButton.new()
		m.button_index = mouse
		InputMap.action_add_event(action, m)

# ---------------------------------------------------------------- persistence
func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())

func _write_json(path: String, data: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func load_profile() -> void:
	var d = _read_json(PROFILE_PATH)
	if d is Dictionary:
		if d.has("profile") and d["profile"] is Dictionary:
			for k in d["profile"].keys():
				profile[k] = d["profile"][k]
		if d.has("settings") and d["settings"] is Dictionary:
			for k in d["settings"].keys():
				settings[k] = d["settings"][k]
	profile.erase("species")
	profile.erase("fur")
	for k in ["skin", "hair", "hair_color", "hat", "hat_color", "outfit", "outfit_color", "pants"]:
		profile[k] = int(profile.get(k, 0))

func save_profile() -> void:
	_write_json(PROFILE_PATH, {"profile": profile, "settings": settings})

func has_world_save() -> bool:
	return FileAccess.file_exists(WORLD_PATH)

func load_world() -> Dictionary:
	var d = _read_json(WORLD_PATH)
	if d is Dictionary:
		return d
	return {}

func save_world(d: Dictionary) -> void:
	_write_json(WORLD_PATH, d)

func load_player(key: String) -> Dictionary:
	var d = _read_json(PLAYERS_PATH)
	if d is Dictionary and d.has(key) and d[key] is Dictionary:
		return d[key]
	return {}

func save_player(key: String, pdata: Dictionary) -> void:
	var d = _read_json(PLAYERS_PATH)
	if not (d is Dictionary):
		d = {}
	d[key] = pdata
	_write_json(PLAYERS_PATH, d)

const QUALITY_NAMES := ["Low (fastest)", "Medium", "High (prettiest)"]

func q() -> int:
	return clampi(int(settings.get("quality", 2)), 0, 2)

## Picks a value by graphics quality: [low, medium, high].
func qv(vals: Array) -> Variant:
	return vals[q()]

func player_key() -> String:
	if mode == "join":
		return "join:" + join_ip
	return "local"

static func v3(a: Variant) -> Vector3:
	if a is Vector3:
		return a
	if a is Array and a.size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO

static func arr3(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]
