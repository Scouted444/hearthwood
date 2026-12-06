extends Node
## Switches between the main menu and the world, and handles connecting.

const MenuS = preload("res://scripts/menu.gd")
const WorldS = preload("res://scripts/world.gd")

var current: Node
var _waiting_join := false

func _ready() -> void:
	Net.welcome_received.connect(_on_welcome)
	Net.connect_failed.connect(func(reason: String) -> void:
		_waiting_join = false
		show_menu(reason))
	Net.kicked.connect(func(reason: String) -> void:
		show_menu(reason))
	var args := OS.get_cmdline_user_args()
	if "--selftest" in args:
		Game.selftest = "solo"
		Game.fresh_world = true
		start("solo")
	elif "--selftest-host" in args:
		Game.selftest = "host"
		Game.fresh_world = true
		Game.profile["name"] = "HostBear"
		start("host")
	elif "--shots" in args:
		Game.selftest = "shots"
		Game.fresh_world = true
		Game.settings["quality"] = 0
		Game.profile = {"name": "Maple", "skin": 2, "hair": 3, "hair_color": 3, "hat": 0, "hat_color": 1, "outfit": 0, "outfit_color": 2, "pants": 9}
		show_menu("")
		await get_tree().create_timer(4.0).timeout
		_shot("01_menu")
		Game.profile = {"name": "Maple", "skin": 2, "hair": 3, "hair_color": 3, "hat": 2, "hat_color": 0, "outfit": 1, "outfit_color": 3, "pants": 9}
		current.avatar.build(Game.profile, false)
		await get_tree().create_timer(1.0).timeout
		_shot("02_menu_overalls")
		start("solo")
	elif "--selftest-join" in args:
		Game.selftest = "join"
		Game.profile["name"] = "JoinBunny"
		Game.profile["hair"] = 3
		Game.profile["skin"] = 4
		Game.join_ip = "127.0.0.1"
		start("join")
	else:
		show_menu("")

func _shot(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + name + ".png")
	print("SHOT ", name, " T+", Time.get_ticks_msec())

func _clear() -> void:
	if current:
		current.queue_free()
		current = null

func show_menu(msg: String) -> void:
	_clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var m = MenuS.new()
	m.main = self
	add_child(m)
	current = m
	if msg != "":
		m.set_status(msg)
	if Game.selftest == "shots":
		return
	if Game.selftest == "solo":
		print("MENU OK")
		await get_tree().create_timer(1.0).timeout
		get_tree().quit()
	elif Game.selftest != "":
		print("SELFTEST MENU: ", msg)
		get_tree().quit()

func _local_state() -> Dictionary:
	if not Game.fresh_world and Game.has_world_save():
		var s := Game.load_world()
		if s.has("seed"):
			return s
	return {"seed": randi() % 900000 + 1000}

func start(mode: String) -> void:
	Game.mode = mode
	match mode:
		"solo":
			Net.solo()
			_launch(_local_state())
		"host":
			var err := Net.host(Game.port)
			if err != OK:
				show_menu("Couldn't start hosting - is port %d already in use?" % Game.port)
				return
			_launch(_local_state())
		"join":
			var err2 := Net.join(Game.join_ip, Game.port)
			if err2 != OK:
				show_menu("Couldn't connect to %s." % Game.join_ip)
				return
			_show_loading("Walking over to %s's campsite..." % Game.join_ip)
			_waiting_join = true
			await get_tree().create_timer(12.0).timeout
			if _waiting_join:
				_waiting_join = false
				Net.leave()
				show_menu("No answer from %s. Check the IP, and that the host's firewall allows Hearthwood." % Game.join_ip)
	Game.fresh_world = false

func _on_welcome(state: Dictionary) -> void:
	if not _waiting_join:
		return
	_waiting_join = false
	_launch(state)

func _launch(state: Dictionary) -> void:
	_show_loading("Growing the forest...")
	await get_tree().process_frame
	await get_tree().process_frame
	_clear()
	var w = WorldS.new()
	w.main = self
	w.setup(state)
	add_child(w)
	current = w

func _show_loading(text: String) -> void:
	_clear()
	var layer := CanvasLayer.new()
	var bg := ColorRect.new()
	bg.color = Color("2c3a2e")
	layer.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", Color("fff6e6"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layer.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	current = layer
