extends Node3D
## Main menu: a cozy little campsite with your character, customizer and play buttons.

const AvatarS = preload("res://scripts/avatar.gd")
const BuildsF = preload("res://scripts/builds.gd")
const HudS = preload("res://scripts/hud.gd")

var main
var avatar
var factory
var status: Label
var name_edit: LineEdit
var ip_edit: LineEdit
var fresh_check: CheckBox
var cam: Camera3D
var _t := 0.0
var _wave_t := 3.0
var _value_labels := {}
var _swatches := {}

func _ready() -> void:
	factory = BuildsF.new()
	_stage()
	_ui()

func _stage() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("6a8fd8")
	sm.sky_horizon_color = Color("ffc49a")
	sm.ground_horizon_color = Color("ffc49a")
	sm.ground_bottom_color = Color("3d5a3a")
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe2c8")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color("ffc49a")
	env.fog_density = 0.02
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, 140, 0)
	sun.light_color = Color("ffcf9e")
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	Game.part(self, Game.m_cyl, Color("7fb86a"), Vector3(0, -0.2, 0), Vector3(40, 0.4, 40))
	Game.part(self, Game.m_cyl, Color("cfae7c"), Vector3(0, -0.19, 0), Vector3(6, 0.4, 6))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 16:
		var a := i * TAU / 16.0 + rng.randf() * 0.3
		var r := rng.randf_range(6.0, 13.0)
		var t: Node3D = factory.tree_model([0, 1, 2, 3, 0, 4][i % 6], rng)
		t.position = Vector3(cos(a) * r, -0.05, sin(a) * r - 2.0)
		t.scale = Vector3.ONE * rng.randf_range(0.9, 1.3)
		add_child(t)
	var fire: Node3D = factory.make("campfire", false, 0.0, 1)
	fire.position = Vector3(-1.6, 0, -0.6)
	add_child(fire)
	var log1: Node3D = factory.make("bench", false, 0.0, 2)
	log1.position = Vector3(-2.2, 0, -2.6)
	log1.rotation.y = 0.4
	add_child(log1)
	var tent := Node3D.new()
	add_child(tent)
	Game.part(tent, Game.m_prism, Color("e8a15b"), Vector3(0, 0.9, 0), Vector3(2.4, 1.8, 2.6))
	Game.part(tent, Game.m_prism, Color("6b4f3a"), Vector3(0, 0.55, 1.31), Vector3(0.9, 1.1, 0.02))
	tent.position = Vector3(2.8, 0, -3.2)
	tent.rotation.y = -0.5
	for i in 5:
		var f: Node3D = factory.flower_model(rng)
		f.position = Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(0.5, 3.0))
		add_child(f)
	var bf: Node3D = factory.bunny_model(Color("f7f2ea"))
	bf.position = Vector3(1.6, 0, 1.2)
	bf.rotation.y = -0.8
	add_child(bf)
	avatar = AvatarS.new()
	add_child(avatar)
	avatar.build(Game.profile, false)
	avatar.rotation.y = -0.35
	cam = Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	cam.position = Vector3(0.05, 1.2, 4.6)
	cam.look_at(Vector3(0.05, 0.8, 0))

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hs = HudS.new()
	var th: Theme = hs._make_theme()
	hs.free()
	var root := Control.new()
	root.theme = th
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title := Label.new()
	title.text = "Hearthwood"
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color("fff6e6"))
	title.add_theme_color_override("font_outline_color", Color("6b4532"))
	title.add_theme_constant_override("outline_size", 18)
	root.add_child(title)
	title.position = Vector2(40, 18)
	var sub := Label.new()
	sub.text = "a cozy survival adventure in the woods"
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color("fff6e6"))
	sub.add_theme_color_override("font_outline_color", Color("6b4532"))
	sub.add_theme_constant_override("outline_size", 8)
	root.add_child(sub)
	sub.position = Vector2(46, 108)
	var panel := PanelContainer.new()
	root.add_child(panel)
	panel.position = Vector2(36, 140)
	panel.custom_minimum_size = Vector2(470, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	v.add_child(_lbl("Your Character", 22, Color("8a6a4f")))
	var nrow := HBoxContainer.new()
	v.add_child(nrow)
	var nl := _lbl("Name", 18)
	nl.custom_minimum_size = Vector2(120, 0)
	nrow.add_child(nl)
	name_edit = LineEdit.new()
	name_edit.text = str(Game.profile.get("name", "Wanderer"))
	name_edit.max_length = 16
	name_edit.custom_minimum_size = Vector2(300, 36)
	name_edit.text_changed.connect(func(t: String) -> void:
		Game.profile["name"] = t if t.strip_edges() != "" else "Wanderer")
	nrow.add_child(name_edit)
	v.add_child(_selector("Skin", "skin", [], Game.SKIN))
	v.add_child(_selector("Hair", "hair", Game.HAIRS, []))
	v.add_child(_selector("Hair color", "hair_color", [], Game.HAIR_COLORS))
	v.add_child(_selector("Hat", "hat", Game.HATS, []))
	v.add_child(_selector("Hat color", "hat_color", [], Game.COLORS))
	v.add_child(_selector("Outfit", "outfit", Game.OUTFITS, []))
	v.add_child(_selector("Top color", "outfit_color", [], Game.COLORS))
	v.add_child(_selector("Pants", "pants", [], Game.COLORS))
	var rnd := _btn("Randomize!", _randomize)
	v.add_child(rnd)
	var panel2 := PanelContainer.new()
	root.add_child(panel2)
	panel2.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	panel2.offset_left = -470
	panel2.offset_top = -330
	panel2.offset_right = -30
	panel2.offset_bottom = -24
	v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	panel2.add_child(v)
	v.add_child(_lbl("Play", 22, Color("8a6a4f")))
	var b1 := _btn("Play Solo", func() -> void: _go("solo"))
	v.add_child(b1)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 8)
	v.add_child(hrow)
	var bh := _btn("Host for Friends", func() -> void: _go("host"))
	bh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(bh)
	var jrow := HBoxContainer.new()
	jrow.add_theme_constant_override("separation", 8)
	v.add_child(jrow)
	ip_edit = LineEdit.new()
	ip_edit.text = str(Game.settings.get("last_ip", "127.0.0.1"))
	ip_edit.placeholder_text = "Host IP (e.g. 192.168.1.20)"
	ip_edit.custom_minimum_size = Vector2(260, 40)
	jrow.add_child(ip_edit)
	var bj := _btn("Join Friend", func() -> void: _go("join"))
	bj.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jrow.add_child(bj)
	fresh_check = CheckBox.new()
	fresh_check.text = "Start a brand-new world (when playing solo / hosting)"
	fresh_check.button_pressed = not Game.has_world_save()
	v.add_child(fresh_check)
	status = _lbl("", 16, Color("c0614f"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(420, 0)
	v.add_child(status)
	var qrow := HBoxContainer.new()
	v.add_child(qrow)
	qrow.add_child(_btn("Quit", func() -> void: get_tree().quit()))
	var tip := _lbl("Friends on the same Wi-Fi join with your local IP (shown in the Esc menu while hosting).", 13, Color("8a6a4f"))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(420, 0)
	v.add_child(tip)

func _lbl(text: String, size: int, col: Color = Color("4a3426")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 20)
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		cb.call())
	return b

func _selector(text: String, key: String, names: Array, colors: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := _lbl(text, 16)
	l.custom_minimum_size = Vector2(110, 0)
	row.add_child(l)
	var n := names.size() if names.size() > 0 else colors.size()
	var prev := Button.new()
	prev.text = " < "
	prev.custom_minimum_size = Vector2(40, 30)
	row.add_child(prev)
	var val := _lbl("", 16)
	val.custom_minimum_size = Vector2(150, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(val)
	var sw := ColorRect.new()
	sw.custom_minimum_size = Vector2(28, 28)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.visible = colors.size() > 0
	row.add_child(sw)
	var nxt := Button.new()
	nxt.text = " > "
	nxt.custom_minimum_size = Vector2(40, 30)
	row.add_child(nxt)
	_value_labels[key] = [val, names, colors]
	_swatches[key] = sw
	prev.pressed.connect(func() -> void: _cycle(key, -1, n))
	nxt.pressed.connect(func() -> void: _cycle(key, 1, n))
	_refresh_value(key)
	return row

func _randomize() -> void:
	var sizes := {"skin": Game.SKIN.size(), "hair": Game.HAIRS.size(), "hair_color": Game.HAIR_COLORS.size(),
		"hat": Game.HATS.size(), "hat_color": Game.COLORS.size(), "outfit": Game.OUTFITS.size(),
		"outfit_color": Game.COLORS.size(), "pants": Game.COLORS.size()}
	for k in sizes.keys():
		Game.profile[k] = randi() % int(sizes[k])
		_refresh_value(k)
	avatar.build(Game.profile, false)
	avatar.emote = 5
	_wave_t = 1.2
	Game.save_profile()

func _cycle(key: String, d: int, n: int) -> void:
	Sfx.play("click")
	Game.profile[key] = posmod(int(Game.profile.get(key, 0)) + d, n)
	_refresh_value(key)
	avatar.build(Game.profile, false)
	avatar.emote = 5
	_wave_t = 1.2
	Game.save_profile()

func _refresh_value(key: String) -> void:
	var info: Array = _value_labels[key]
	var idx := int(Game.profile.get(key, 0))
	var names: Array = info[1]
	var colors: Array = info[2]
	if names.size() > 0:
		info[0].text = names[idx % names.size()]
	else:
		info[0].text = "Color %d" % (idx % colors.size() + 1)
		_swatches[key].color = colors[idx % colors.size()]

func set_status(msg: String) -> void:
	if status:
		status.text = msg

func _go(mode: String) -> void:
	Game.profile["name"] = name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else "Wanderer"
	Game.fresh_world = fresh_check.button_pressed
	if mode == "join":
		var ip := ip_edit.text.strip_edges()
		if ip == "":
			set_status("Type your friend's IP address first.")
			return
		Game.join_ip = ip
		Game.settings["last_ip"] = ip
	Game.save_profile()
	set_status("")
	main.start(mode)

func _process(delta: float) -> void:
	_t += delta
	if avatar:
		avatar.rotation.y = -0.35 + sin(_t * 0.4) * 0.35
		_wave_t -= delta
		if _wave_t <= 0.0:
			if avatar.emote == 0:
				avatar.emote = 1
				_wave_t = 2.0
			else:
				avatar.emote = 0
				_wave_t = randf_range(5.0, 9.0)
	if cam:
		cam.position.x = 0.05 + sin(_t * 0.15) * 0.15
