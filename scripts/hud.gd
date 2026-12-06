extends CanvasLayer
## All in-game UI: stats, hotbar, prompts, toasts, chat, menus, fishing minigame.

const CREAM := Color("fff6e6")
const BROWN := Color("4a3426")
const BORDER := Color("8a6a4f")

var world
var player
var root: Control
var ui_theme: Theme
var prompt_panel: PanelContainer
var prompt_label: Label
var toast_box: VBoxContainer
var bars := {}
var hot_slots: Array = []
var clock_label: Label
var online_label: Label
var chat_box: VBoxContainer
var chat_input: LineEdit
var chat_open := false
var center: CenterContainer
var panel: PanelContainer
var panel_body: VBoxContainer
var panel_title: Label
var open_name := ""
var fish_root: Control
var fish_zone: ColorRect
var fish_marker: ColorRect
var fish_prog: ProgressBar
var fish_hint: Label
var fade: ColorRect
var crosshair: Control
var build_hint: Label
var _icons := {}
var _chat_lines: Array = []

func _ready() -> void:
	layer = 5
	ui_theme = _make_theme()
	root = Control.new()
	root.theme = ui_theme
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_hud()

# ---------------------------------------------------------------- theme
func _sb(bg: Color, radius: int = 14, border: int = 3, bcol: Color = BORDER) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = bcol
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.shadow_color = Color(0, 0, 0, 0.18)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 3)
	return s

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	t.set_stylebox("panel", "PanelContainer", _sb(Color(CREAM, 0.96)))
	t.set_stylebox("panel", "Panel", _sb(Color(CREAM, 0.96)))
	t.set_stylebox("normal", "Button", _sb(Color("f4d9a8"), 10, 2))
	t.set_stylebox("hover", "Button", _sb(Color("fbe7c0"), 10, 2, Color("c48a4a")))
	t.set_stylebox("pressed", "Button", _sb(Color("e3c08a"), 10, 2))
	t.set_stylebox("disabled", "Button", _sb(Color("e8e0d4"), 10, 2, Color("c9bfb3")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", BROWN)
	t.set_color("font_disabled_color", "Button", Color("a89c90"))
	t.set_color("font_color", "Label", BROWN)
	t.set_color("font_color", "CheckBox", BROWN)
	t.set_stylebox("normal", "LineEdit", _sb(Color("fffdf8"), 8, 2))
	t.set_stylebox("focus", "LineEdit", _sb(Color("ffffff"), 8, 2, Color("c48a4a")))
	t.set_color("font_color", "LineEdit", BROWN)
	t.set_stylebox("background", "ProgressBar", _sb(Color("e8dccb"), 8, 2))
	t.set_stylebox("fill", "ProgressBar", _sb(Color("7cc47f"), 8, 0))
	t.set_stylebox("slider", "HSlider", _sb(Color("e8dccb"), 6, 1))
	return t

func label(text: String, size: int = 18, col: Color = BROWN) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func button(text: String, cb: Callable, size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		cb.call())
	return b

func icon(c: Color) -> ImageTexture:
	var key := c.to_html()
	if _icons.has(key):
		return _icons[key]
	var img := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	for y in 22:
		for x in 22:
			var d := Vector2(x - 10.5, y - 10.5).length()
			if d < 9.5:
				var shade := c.lightened(0.25) if (x + y < 16 and d < 6) else c
				img.set_pixel(x, y, shade)
			elif d < 11.0:
				img.set_pixel(x, y, c.darkened(0.45))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	_icons[key] = tex
	return tex

# ---------------------------------------------------------------- HUD layout
func _build_hud() -> void:
	# crosshair
	crosshair = Control.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.85)
	dot.size = Vector2(6, 6)
	dot.position = Vector2(-3, -3)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.add_child(dot)
	# prompt
	prompt_panel = PanelContainer.new()
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_label = label("", 20)
	prompt_panel.add_child(prompt_label)
	var pc := CenterContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pc)
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pc.offset_top = -190
	pc.offset_bottom = -140
	pc.offset_left = -400
	pc.offset_right = 400
	pc.add_child(prompt_panel)
	prompt_panel.visible = false
	# build hint
	build_hint = label("", 18, CREAM)
	build_hint.add_theme_color_override("font_outline_color", BROWN)
	build_hint.add_theme_constant_override("outline_size", 6)
	build_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(build_hint)
	build_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	build_hint.offset_top = 70
	build_hint.offset_left = -400
	build_hint.offset_right = 400
	# toasts
	toast_box = VBoxContainer.new()
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(toast_box)
	toast_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_box.offset_top = 110
	toast_box.offset_left = -300
	toast_box.offset_right = 300
	# stats
	var stats := PanelContainer.new()
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stats)
	stats.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	stats.offset_left = 16
	stats.offset_top = -132
	stats.offset_bottom = -16
	stats.offset_right = 270
	var sv := VBoxContainer.new()
	stats.add_child(sv)
	for st in [["hunger", "Tummy", Color("f2a65a")], ["warmth", "Warmth", Color("f27b5a")], ["health", "Cozy", Color("ef6f8f")]]:
		var row := HBoxContainer.new()
		sv.add_child(row)
		var l := label(st[1], 16)
		l.custom_minimum_size = Vector2(70, 0)
		row.add_child(l)
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(150, 22)
		pb.show_percentage = false
		pb.max_value = 100
		pb.value = 100
		pb.add_theme_stylebox_override("fill", _sb(st[2], 8, 0))
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pb)
		bars[st[0]] = pb
	# hotbar
	var hb_c := CenterContainer.new()
	hb_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hb_c)
	hb_c.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hb_c.offset_top = -96
	hb_c.offset_bottom = -14
	hb_c.offset_left = -300
	hb_c.offset_right = 300
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb_c.add_child(hb)
	for i in 4:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(96, 68)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := label("", 16)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot.add_child(l)
		hb.add_child(slot)
		hot_slots.append(slot)
	# key hints
	var keys := label("[B] Build   [Tab] Bag & Craft   [J] Journal   [G] Emotes   [T] Chat   [Q] Snack   [Esc] Menu", 14, CREAM)
	keys.add_theme_color_override("font_outline_color", BROWN)
	keys.add_theme_constant_override("outline_size", 5)
	root.add_child(keys)
	keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	keys.offset_left = -700
	keys.offset_top = -30
	keys.offset_right = -14
	keys.offset_bottom = -8
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# clock
	var cp := PanelContainer.new()
	cp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cp)
	cp.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	cp.offset_left = -330
	cp.offset_right = -16
	cp.offset_top = 16
	cp.offset_bottom = 60
	clock_label = label("Day 1", 18)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cp.add_child(clock_label)
	online_label = label("", 15, CREAM)
	online_label.add_theme_color_override("font_outline_color", BROWN)
	online_label.add_theme_constant_override("outline_size", 5)
	root.add_child(online_label)
	online_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	online_label.offset_left = 18
	online_label.offset_top = 14
	online_label.offset_right = 600
	# chat
	chat_box = VBoxContainer.new()
	chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat_box.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(chat_box)
	chat_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	chat_box.offset_left = 18
	chat_box.offset_right = 520
	chat_box.offset_top = -420
	chat_box.offset_bottom = -180
	chat_input = LineEdit.new()
	chat_input.placeholder_text = "Say something nice... (Enter to send)"
	chat_input.max_length = 160
	root.add_child(chat_input)
	chat_input.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	chat_input.offset_left = 18
	chat_input.offset_right = 520
	chat_input.offset_top = -174
	chat_input.offset_bottom = -140
	chat_input.visible = false
	chat_input.text_submitted.connect(_on_chat_submit)
	# fishing minigame
	fish_root = PanelContainer.new()
	root.add_child(fish_root)
	fish_root.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	fish_root.offset_left = -300
	fish_root.offset_right = -150
	fish_root.offset_top = -200
	fish_root.offset_bottom = 200
	fish_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fv := VBoxContainer.new()
	fish_root.add_child(fv)
	fish_hint = label("Hold click!", 15)
	fish_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fv.add_child(fish_hint)
	var fh := HBoxContainer.new()
	fh.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fv.add_child(fh)
	var track := ColorRect.new()
	track.color = Color("8fc6e0")
	track.custom_minimum_size = Vector2(54, 320)
	fh.add_child(track)
	fish_zone = ColorRect.new()
	fish_zone.color = Color(0.55, 0.95, 0.55, 0.75)
	fish_zone.size = Vector2(54, 80)
	track.add_child(fish_zone)
	fish_marker = ColorRect.new()
	fish_marker.color = Color("ff8c3a")
	fish_marker.size = Vector2(34, 18)
	fish_marker.position = Vector2(10, 100)
	track.add_child(fish_marker)
	fish_prog = ProgressBar.new()
	fish_prog.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
	fish_prog.custom_minimum_size = Vector2(22, 320)
	fish_prog.show_percentage = false
	fish_prog.max_value = 1.0
	fish_prog.step = 0.001
	fish_prog.add_theme_stylebox_override("fill", _sb(Color("f2d35c"), 8, 0))
	fh.add_child(fish_prog)
	fish_root.visible = false
	# menu panel
	center = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 500)
	center.add_child(panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	panel.add_child(pv)
	var top := HBoxContainer.new()
	pv.add_child(top)
	panel_title = label("", 28)
	panel_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(panel_title)
	top.add_child(button("Close", close_panel))
	panel_body = VBoxContainer.new()
	panel_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_body.add_theme_constant_override("separation", 8)
	pv.add_child(panel_body)
	panel.visible = false
	# fade
	fade = ColorRect.new()
	fade.color = Color(0.05, 0.04, 0.1, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# ---------------------------------------------------------------- small updates
func set_prompt(text: String) -> void:
	prompt_panel.visible = text != ""
	prompt_label.text = text

func set_build_hint(text: String) -> void:
	build_hint.text = text

func toast(text: String, col: Color = BROWN) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, 18, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	toast_box.add_child(p)
	if toast_box.get_child_count() > 4:
		toast_box.get_child(0).queue_free()
	var tw := p.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)

func update_stats(h: float, w: float, hp: float) -> void:
	bars["hunger"].value = h
	bars["warmth"].value = w
	bars["health"].value = hp

func update_hotbar(sel: int, owned: Array) -> void:
	var names := ["Hands", "Axe", "Pickaxe", "Rod"]
	for i in hot_slots.size():
		var slot: PanelContainer = hot_slots[i]
		var l: Label = slot.get_child(0)
		l.text = "%d\n%s" % [i + 1, names[i]]
		var bg := Color("fff6e6") if owned[i] else Color("d9cfc2")
		var bc := Color("e89a3c") if i == sel else BORDER
		slot.add_theme_stylebox_override("panel", _sb(Color(bg, 0.95), 12, 4 if i == sel else 2, bc))
		l.add_theme_color_override("font_color", BROWN if owned[i] else Color("9a8d80"))

func set_clock(text: String) -> void:
	clock_label.text = text

func set_online(text: String) -> void:
	online_label.text = text

func show_fishing(v: bool) -> void:
	fish_root.visible = v

func update_fishing(zone_pos: float, zone_size: float, fish_pos: float, progress: float) -> void:
	var h := 320.0
	fish_zone.size = Vector2(54, zone_size * h)
	fish_zone.position = Vector2(0, (1.0 - zone_pos - zone_size) * h)
	fish_marker.position = Vector2(10, (1.0 - fish_pos) * h - 9)
	fish_prog.value = progress

func fade_to(a: float, t: float) -> void:
	var tw := fade.create_tween()
	tw.tween_property(fade, "color:a", a, t)

# ---------------------------------------------------------------- chat
func open_chat() -> void:
	chat_open = true
	chat_input.visible = true
	chat_input.text = ""
	chat_input.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_chat() -> void:
	chat_open = false
	chat_input.visible = false
	chat_input.release_focus()
	if open_name == "" and player and not player.headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_chat_submit(text: String) -> void:
	text = text.strip_edges()
	if text != "":
		Net.send_chat(text)
	close_chat()

func chat_add(who: String, text: String, col: Color) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.custom_minimum_size = Vector2(500, 0)
	l.add_theme_font_size_override("normal_font_size", 17)
	l.add_theme_color_override("default_color", CREAM)
	l.add_theme_color_override("font_outline_color", BROWN)
	l.add_theme_constant_override("outline_size", 6)
	var safe := text.replace("[", "(").replace("]", ")")
	if who == "":
		l.text = "[i]" + safe + "[/i]"
	else:
		l.text = "[color=#%s][b]%s[/b][/color]: %s" % [col.to_html(false), who.replace("[", "("), safe]
	chat_box.add_child(l)
	_chat_lines.append(l)
	if _chat_lines.size() > 8:
		var old = _chat_lines.pop_front()
		old.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(14.0)
	tw.tween_property(l, "modulate:a", 0.0, 2.0)

# ---------------------------------------------------------------- panels
func is_open() -> bool:
	return open_name != ""

func open_panel(name: String) -> void:
	open_name = name
	panel.visible = true
	refresh()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_panel() -> void:
	open_name = ""
	panel.visible = false
	if player and not player.headless and not chat_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func toggle(name: String) -> void:
	if open_name == name:
		close_panel()
	else:
		open_panel(name)

func refresh() -> void:
	if open_name == "":
		return
	for c in panel_body.get_children():
		c.queue_free()
	match open_name:
		"bag": _panel_bag()
		"cook": _panel_cook()
		"build": _panel_build()
		"journal": _panel_journal()
		"emote": _panel_emote()
		"pause": _panel_pause()

func _scroll(minh: float = 380.0) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, minh)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_body.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	sc.add_child(v)
	return v

func _panel_bag() -> void:
	panel_title.text = "Bag & Crafting"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_body.add_child(h)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(400, 0)
	h.add_child(left)
	left.add_child(label("Your things  (click food to eat)", 16, Color("8a6a4f")))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(400, 380)
	left.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	sc.add_child(grid)
	var any := false
	for id in player.inv.keys():
		var n := int(player.inv[id])
		if n <= 0:
			continue
		any = true
		var b := Button.new()
		b.text = "%s  x%d" % [Game.item_name(id), n]
		b.icon = icon(Game.item_color(id))
		b.custom_minimum_size = Vector2(190, 40)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var item_id: String = id
		if Game.ITEMS.has(id) and Game.ITEMS[id].has("food"):
			b.tooltip_text = "Eat: +%d tummy" % int(Game.ITEMS[id]["food"])
			b.pressed.connect(func() -> void:
				player.eat(item_id)
				refresh())
		grid.add_child(b)
	if not any:
		left.add_child(label("Empty! Pick up sticks, pebbles,\nberries and flowers with [E].", 16))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	right.add_child(label("Craft", 16, Color("8a6a4f")))
	for r in Game.RECIPES:
		if r["station"] != "":
			continue
		right.add_child(_recipe_row(r))
	right.add_child(label("Cooking happens at a campfire [E].", 15, Color("8a6a4f")))

func _recipe_row(r: Dictionary) -> Control:
	var row := HBoxContainer.new()
	var ok: bool = player.has_items(r["cost"])
	var owned_tool: bool = Game.ITEMS[r["out"]].get("tool", false) and int(player.inv.get(r["out"], 0)) > 0
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Game.item_name(r["out"])
	if Game.ITEMS[r["out"]].has("food"):
		title += "  (+%d tummy)" % int(Game.ITEMS[r["out"]]["food"])
	info.add_child(label(title, 18))
	info.add_child(label(Game.cost_text(r["cost"]), 14, Color("8a6a4f")))
	row.add_child(info)
	var rec: Dictionary = r
	var craft_cb := func() -> void:
		player.craft(rec)
		refresh()
	var b := button("Owned" if owned_tool else "Make", craft_cb)
	b.disabled = (not ok) or owned_tool
	b.custom_minimum_size = Vector2(90, 40)
	row.add_child(b)
	return row

func _panel_cook() -> void:
	panel_title.text = "Campfire Cooking"
	var v := _scroll()
	for r in Game.RECIPES:
		if r["station"] == "campfire":
			v.add_child(_recipe_row(r))

func _panel_build() -> void:
	panel_title.text = "Build  (R rotate, Click place, X remove, Right-click cancel)"
	panel_title.add_theme_font_size_override("font_size", 20)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(760, 420)
	panel_body.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(grid)
	for id in Game.BUILD_ORDER:
		var d: Dictionary = Game.BUILDS[id]
		var b := Button.new()
		b.text = "%s\n%s" % [d["name"], Game.cost_text(d["cost"])]
		b.custom_minimum_size = Vector2(244, 62)
		b.add_theme_font_size_override("font_size", 15)
		b.disabled = not player.has_items(d["cost"])
		var bid: String = id
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			close_panel()
			player.start_build(bid))
		grid.add_child(b)

func _panel_journal() -> void:
	panel_title.text = "Cozy Journal"
	var v := _scroll(420)
	v.add_child(label("Goals", 20, Color("8a6a4f")))
	for t in Game.TASKS:
		var done: bool = player.journal.has(t["id"])
		var prog := mini(int(player.stats.get(t["stat"], 0)), int(t["need"]))
		var txt: String = ("[done]  " if done else "[%d/%d]  " % [prog, int(t["need"])]) + t["text"]
		v.add_child(label(txt, 17, Color("4f8a4a") if done else BROWN))
	v.add_child(label("Fish Collection", 20, Color("8a6a4f")))
	var grid := GridContainer.new()
	grid.columns = 3
	v.add_child(grid)
	for f in Game.FISH:
		var got: bool = player.fish_log.has(f["id"])
		var t2: String = "%s  (%d cm)" % [f["name"], int(player.fish_log[f["id"]])] if got else "???  (%s)" % _when_text(f["when"])
		var l := label(t2, 15, BROWN if got else Color("a89c90"))
		l.custom_minimum_size = Vector2(240, 0)
		grid.add_child(l)

func _when_text(w: String) -> String:
	match w:
		"day": return "daytime"
		"night": return "at night"
		"rain": return "in the rain"
	return "anytime"

func _panel_emote() -> void:
	panel_title.text = "Emotes"
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	panel_body.add_child(grid)
	var names := ["Wave", "Dance", "Sit", "Love", "Cheer", "Stop"]
	for i in names.size():
		var e := i + 1 if i < 5 else 0
		var cb := func() -> void:
			player.set_emote(e)
			close_panel()
		var b := button(names[i], cb, 22)
		b.custom_minimum_size = Vector2(230, 70)
		grid.add_child(b)

func _panel_pause() -> void:
	panel_title.text = "Paused"
	var v := _scroll(420)
	var info := ""
	if Game.mode == "host":
		var ips: Array = []
		for a in IP.get_local_addresses():
			if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"):
				ips.append(a)
		info = "Hosting on port %d.  Friends on your Wi-Fi join with:  %s\n(Over the internet: forward UDP port %d on your router, share your public IP.)" % [Game.port, ", ".join(ips), Game.port]
	elif Game.mode == "join":
		info = "Visiting %s's world." % Net.pname(1)
	else:
		info = "Playing solo. Choose 'Host' in the main menu to play with friends."
	var il := label(info, 15)
	il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	il.custom_minimum_size = Vector2(700, 0)
	v.add_child(il)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	row.add_child(button("Resume", close_panel, 20))
	if Net.is_host():
		var save_cb := func() -> void:
			world.save_all()
			toast("World saved!")
		row.add_child(button("Save World", save_cb, 20))
	var menu_cb := func() -> void:
		world.quit_to_menu()
	row.add_child(button("Quit to Menu", menu_cb, 20))
	var quit_cb := func() -> void:
		world.save_all()
		get_tree().quit()
	row.add_child(button("Quit Game", quit_cb, 20))
	v.add_child(label("Settings", 20, Color("8a6a4f")))
	v.add_child(_slider("Mouse sensitivity", "sens", 0.05, 0.8))
	v.add_child(_slider("Music volume", "music", 0.0, 1.0))
	v.add_child(_slider("Sound volume", "sfx", 0.0, 1.0))
	var qrow := HBoxContainer.new()
	var ql := label("Graphics", 16)
	ql.custom_minimum_size = Vector2(200, 0)
	qrow.add_child(ql)
	var qb := Button.new()
	qb.text = Game.QUALITY_NAMES[Game.q()]
	qb.custom_minimum_size = Vector2(220, 36)
	qb.pressed.connect(func() -> void:
		Game.settings["quality"] = (Game.q() + 2) % 3
		qb.text = Game.QUALITY_NAMES[Game.q()]
		Game.save_profile()
		world.apply_quality()
		toast("Grass & forest density changes next time the world loads."))
	qrow.add_child(qb)
	v.add_child(qrow)
	var help := label("Controls: WASD move, Shift run, Space jump, Mouse look, Scroll zoom, E interact, Click use tool, 1-4 tools, B build, Tab bag, J journal, G emotes, T chat, Q snack, F5 save", 14, Color("8a6a4f"))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(700, 0)
	v.add_child(help)

func _slider(text: String, key: String, mn: float, mx: float) -> Control:
	var row := HBoxContainer.new()
	var l := label(text, 16)
	l.custom_minimum_size = Vector2(200, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = 0.01
	s.value = float(Game.settings.get(key, 0.5))
	s.custom_minimum_size = Vector2(300, 24)
	s.value_changed.connect(func(val: float) -> void:
		Game.settings[key] = val
		Sfx.apply_volume()
		Game.save_profile())
	row.add_child(s)
	return row
