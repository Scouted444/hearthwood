extends CharacterBody3D
## The local player: movement, camera, tools, building, fishing, survival stats, journal.

const AvatarS = preload("res://scripts/avatar.gd")
const TOOL_ITEMS := ["", "axe", "pickaxe", "rod"]
const TOOL_NAMES := ["Hands", "Axe", "Pickaxe", "Fishing Rod"]

var world
var hud
var model
var cam_yaw: Node3D
var cam_pitch: Node3D
var spring: SpringArm3D
var cam: Camera3D
var headless := false

var yaw := 0.0
var pitch := -0.3
var zoom := 5.0
var inv := {}
var tool := 0
var stats := {}
var journal := {}
var fish_log := {}
var hunger := 100.0
var warmth := 100.0
var health := 100.0
var emote := 0
var action := 0
var swing_count := 0
var use_cd := 0.0
var hits := {}
var target := {}
var spawn_point := Vector3(0, 2, 2)
var _rest_pos := Vector3.ZERO
var _state_t := 0.0
var _sec_t := 0.0
var _warn_t := 0.0
var _t := 0.0
var swimming := false

# building
var build_type := ""
var ghost: Node3D
var ghost_rot := 0
var ghost_ok := false
var ghost_snap := {}

# fishing: 0 none, 1 waiting, 2 bite, 3 reeling
var fstate := 0
var ftimer := 0.0
var bobber_pos := Vector3.ZERO
var bobber: Node3D
var cast_origin := Vector3.ZERO
var cur_fish := {}
var zone_pos := 0.3
var zone_vel := 0.0
var fish_pos := 0.5
var fish_target := 0.5
var fish_tt := 0.0
var fprog := 0.3

func _ready() -> void:
	headless = DisplayServer.get_name() == "headless"
	collision_layer = 8
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(52.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	cs.shape = cap
	cs.position = Vector3(0, 0.85, 0)
	add_child(cs)
	model = AvatarS.new()
	add_child(model)
	model.build(Game.profile, false)
	model.is_local = true
	cam_yaw = Node3D.new()
	cam_yaw.position = Vector3(0, 1.6, 0)
	add_child(cam_yaw)
	cam_pitch = Node3D.new()
	cam_yaw.add_child(cam_pitch)
	spring = SpringArm3D.new()
	spring.spring_length = zoom
	spring.collision_mask = 1 | 2 | 4
	spring.margin = 0.2
	var ss := SphereShape3D.new()
	ss.radius = 0.2
	spring.shape = ss
	spring.position = Vector3(0.45, 0, 0)
	cam_pitch.add_child(spring)
	spring.add_excluded_object(get_rid())
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 900.0
	spring.add_child(cam)
	cam.current = true
	bobber = Node3D.new()
	Game.part(bobber, Game.m_sphere, Color("e8524a"), Vector3(0, 0.06, 0), Vector3(0.18, 0.14, 0.18), Vector3.ZERO, true)
	Game.part(bobber, Game.m_sphere, Color.WHITE, Vector3(0, 0.14, 0), Vector3(0.14, 0.1, 0.14), Vector3.ZERO, true)
	bobber.visible = false
	world.add_child.call_deferred(bobber)
	var start := Vector3(0, 0, 2.5)
	start.y = world.height_at(start.x, start.z) + 0.3
	global_position = start
	spawn_point = start
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh_hotbar()

# ---------------------------------------------------------------- data
func get_data() -> Dictionary:
	return {"inv": inv, "tool": tool, "pos": Game.arr3(global_position), "spawn": Game.arr3(spawn_point),
		"hunger": hunger, "warmth": warmth, "health": health, "journal": journal, "stats": stats, "fish": fish_log}

func load_data(d: Dictionary) -> void:
	if d.is_empty():
		return
	inv = {}
	for k in d.get("inv", {}).keys():
		inv[k] = int(d["inv"][k])
	stats = {}
	for k in d.get("stats", {}).keys():
		stats[k] = int(d["stats"][k])
	fish_log = {}
	for k in d.get("fish", {}).keys():
		fish_log[k] = int(d["fish"][k])
	journal = d.get("journal", {})
	hunger = float(d.get("hunger", 100.0))
	warmth = float(d.get("warmth", 100.0))
	health = maxf(30.0, float(d.get("health", 100.0)))
	if d.has("spawn"):
		spawn_point = Game.v3(d["spawn"])
	if d.has("pos"):
		var p := Game.v3(d["pos"])
		if p != Vector3.ZERO:
			p.y = maxf(p.y, world.height_at(p.x, p.z) + 0.2)
			global_position = p
	select_tool(int(d.get("tool", 0)), true)

func count(id: String) -> int:
	return int(inv.get(id, 0))

func has_items(cost: Dictionary) -> bool:
	for k in cost.keys():
		if count(k) < int(cost[k]):
			return false
	return true

func add_item(id: String, n: int, quiet: bool = false) -> void:
	if n <= 0:
		return
	inv[id] = count(id) + n
	if id == "wood":
		stat_add("wood", n)
	if not quiet:
		hud.toast("+%d %s" % [n, Game.item_name(id)], Game.item_color(id).darkened(0.35))
	if hud.is_open():
		hud.refresh()

func take_items(cost: Dictionary) -> void:
	for k in cost.keys():
		inv[k] = count(k) - int(cost[k])
		if inv[k] <= 0:
			inv.erase(k)

func stat_add(s: String, n: int = 1) -> void:
	stats[s] = int(stats.get(s, 0)) + n

func is_sleeping() -> bool:
	return action == 3

# ---------------------------------------------------------------- input
func _input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := float(Game.settings.get("sens", 0.25)) * 0.01
		yaw -= mm.relative.x * sens
		pitch = clampf(pitch - mm.relative.y * sens, -1.35, 0.55)

func _ui_blocked() -> bool:
	return hud.is_open() or hud.chat_open

func _handle_actions() -> void:
	if hud.chat_open:
		if Input.is_action_just_pressed("pause"):
			hud.close_chat()
		return
	if Input.is_action_just_pressed("pause"):
		if hud.is_open():
			hud.close_panel()
		elif build_type != "":
			end_build()
		elif fstate != 0:
			_end_fishing("")
		else:
			hud.open_panel("pause")
		return
	if Input.is_action_just_pressed("inventory"):
		hud.toggle("bag")
	if Input.is_action_just_pressed("journal"):
		hud.toggle("journal")
	if Input.is_action_just_pressed("emote"):
		hud.toggle("emote")
	if Input.is_action_just_pressed("build"):
		if build_type != "":
			end_build()
		else:
			hud.toggle("build")
	if hud.is_open():
		return
	if Input.is_action_just_pressed("chat"):
		hud.open_chat()
		return
	if Input.is_action_just_pressed("quicksave"):
		world.save_all()
		hud.toast("Saved!")
	for i in 4:
		if Input.is_action_just_pressed("tool%d" % (i + 1)):
			select_tool(i)
	if Input.is_action_just_pressed("zoom_in"):
		zoom = maxf(2.0, zoom - 0.6)
	if Input.is_action_just_pressed("zoom_out"):
		zoom = minf(10.0, zoom + 0.6)
	if Input.is_action_just_pressed("eat"):
		eat_best()
	if Input.is_action_just_pressed("rotate"):
		ghost_rot = (ghost_rot + 1) % 8
	if Input.is_action_just_pressed("remove"):
		_try_remove()
	if Input.is_action_just_pressed("cancel"):
		if build_type != "":
			end_build()
		elif fstate != 0:
			_end_fishing("Reeled in.")
	if Input.is_action_just_pressed("interact"):
		interact()
	if Input.is_action_just_pressed("use"):
		if not headless and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			use_tool()

# ---------------------------------------------------------------- movement
func _physics_process(delta: float) -> void:
	_t += delta
	var input := Vector2.ZERO
	if not _ui_blocked() and fstate != 3:
		input = Input.get_vector("left", "right", "forward", "back")
	if input.length() > 0.1 and (action == 3 or action == 4):
		_stand_up()
	if action == 3 or action == 4:
		velocity = Vector3.ZERO
		global_position = _rest_pos
		_update_model(delta, Vector3.ZERO)
		return
	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	if dir.length() > 0.1:
		if emote != 0:
			emote = 0
		if fstate == 1 or fstate == 2:
			_end_fishing("You walked away and reeled in.")
	var running := Input.is_action_pressed("run") and not _ui_blocked()
	var spd := 6.6 if running else 3.9
	swimming = global_position.y < -0.75 and world.is_water(global_position)
	if swimming:
		spd *= 0.55
	var hv := Vector3(velocity.x, 0, velocity.z).lerp(dir * spd, minf(1.0, delta * 10.0))
	velocity.x = hv.x
	velocity.z = hv.z
	if swimming:
		velocity.y = lerpf(velocity.y, (-0.55 - global_position.y) * 4.0, minf(1.0, delta * 5.0))
		if Input.is_action_just_pressed("jump") and not _ui_blocked():
			velocity.y = 5.0
	elif is_on_floor():
		if Input.is_action_just_pressed("jump") and not _ui_blocked():
			velocity.y = 6.8
			Sfx.play("pop", 0.7)
	else:
		velocity.y -= 18.0 * delta
	move_and_slide()
	var p := global_position
	p.x = clampf(p.x, -95.0, 95.0)
	p.z = clampf(p.z, -95.0, 95.0)
	if p.y < world.height_at(p.x, p.z) - 3.0 or p.y < -20.0:
		p.y = world.height_at(p.x, p.z) + 0.5
		velocity = Vector3.ZERO
	global_position = p
	_update_model(delta, dir)

func _update_model(delta: float, dir: Vector3) -> void:
	if dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 12.0))
	elif build_type != "" or fstate != 0:
		var f := -cam.global_transform.basis.z
		model.rotation.y = lerp_angle(model.rotation.y, atan2(f.x, f.z), minf(1.0, delta * 8.0))
	model.speed = Vector2(velocity.x, velocity.z).length()
	model.airborne = not is_on_floor() and not swimming and action == 0
	model.emote = emote
	model.tool = tool
	model.action = action if action != 0 else (2 if fstate != 0 else 0)
	model.bobber = bobber_pos
	var fwd_yaw := yaw + PI
	var rel := wrapf(fwd_yaw - model.rotation.y, -PI, PI)
	if absf(rel) > 1.9 or action != 0:
		rel = 0.0
	model.look_yaw = clampf(rel, -1.0, 1.0)
	model.look_pitch = clampf(-pitch * 0.45 - 0.1, -0.4, 0.4) if action == 0 else 0.0
	var want_fov := 78.0 if model.speed > 5.5 else 70.0
	cam.fov = lerpf(cam.fov, want_fov, minf(1.0, delta * 4.0))

func _stand_up() -> void:
	action = 0
	emote = 0
	collision_mask = 1 | 2 | 4
	global_position = _rest_pos + Vector3(0, 0.3, 0) + model.global_transform.basis.z * 1.0

# ---------------------------------------------------------------- per-frame logic
func _process(delta: float) -> void:
	use_cd -= delta
	cam_yaw.rotation.y = yaw
	cam_pitch.rotation.x = pitch
	spring.spring_length = lerpf(spring.spring_length, zoom, minf(1.0, delta * 8.0))
	_handle_actions()
	_survival(delta)
	_update_target()
	_update_ghost()
	_fish_process(delta)
	_state_t -= delta
	if _state_t <= 0.0:
		_state_t = 1.0 / 15.0
		Net.send_state([global_position, model.rotation.y, model.speed, model.airborne, emote, tool, model.action, bobber_pos, swing_count])
	_sec_t -= delta
	if _sec_t <= 0.0:
		_sec_t = 1.0
		check_journal()
	hud.update_stats(hunger, warmth, health)

func _survival(delta: float) -> void:
	var sleeping := action == 3
	var running: bool = Input.is_action_pressed("run") and model.speed > 5.0
	hunger -= delta * (100.0 / 780.0) * (1.4 if running else 1.0) * (0.35 if sleeping else 1.0)
	var cold: bool = world.is_night() or world.weather == 2
	var cozy: bool = world.warmth_near(global_position) or world.is_under_roof(global_position)
	if cozy or sleeping:
		warmth += delta * 12.0
	elif cold:
		warmth -= delta * (100.0 / 300.0)
	else:
		warmth += delta * 2.5
	if swimming:
		warmth -= delta * 3.0
	hunger = clampf(hunger, 0.0, 100.0)
	warmth = clampf(warmth, 0.0, 100.0)
	if hunger <= 0.0 or warmth <= 0.0:
		health -= delta * 1.5
	elif hunger > 30.0 and warmth > 30.0:
		health += delta * (2.5 if sleeping else 0.8)
	health = clampf(health, 0.0, 100.0)
	_warn_t -= delta
	if _warn_t <= 0.0:
		if hunger < 20.0:
			hud.toast("Your tummy rumbles... press Q for a snack!", Color("c0614f"))
			_warn_t = 25.0
		elif warmth < 25.0:
			hud.toast("Brrr! Get near a campfire or under a roof.", Color("4f7ac0"))
			_warn_t = 25.0
	if health <= 0.0:
		_faint()

func _faint() -> void:
	health = 55.0
	hunger = maxf(hunger, 45.0)
	warmth = maxf(warmth, 60.0)
	_end_fishing("")
	if action != 0:
		_stand_up()
	hud.fade.color.a = 1.0
	hud.fade_to(0.0, 2.0)
	global_position = spawn_point + Vector3(0, 0.5, 0)
	velocity = Vector3.ZERO
	hud.toast("You got too worn out and woke up back at camp. Take care of yourself!", Color("c0614f"))

func wake_up() -> void:
	if action == 3:
		stat_add("slept")
		warmth = 100.0
		health = 100.0
		hunger = maxf(0.0, hunger - 10.0)
		hud.fade.color.a = 1.0
		hud.fade_to(0.0, 2.5)
		hud.toast("Good morning, sleepyhead! A brand new day.", Color("e89a3c"))
		Sfx.play("task")
		_stand_up()

# ---------------------------------------------------------------- targeting & interaction
func _cam_forward() -> Vector3:
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.01:
		return Vector3.FORWARD
	return f.normalized()

func _update_target() -> void:
	target = {}
	if build_type != "" or action == 3:
		hud.set_prompt("" if build_type != "" else "Sleeping... move to get up")
		return
	var p := global_position
	var fwd := _cam_forward()
	var best := 999.0
	for rid in world.res_near(p):
		var r: Dictionary = world.res[rid]
		if r["depleted"]:
			continue
		var d: Vector3 = r["pos"] - p
		d.y = 0.0
		var dist := d.length()
		var reach: float = Game.RES_INFO[r["type"]]["reach"]
		if dist > reach:
			continue
		var score := dist - fwd.dot(d.normalized()) * 1.2
		if score < best:
			best = score
			target = {"kind": "res", "id": rid, "type": r["type"], "pos": r["pos"]}
	for b in world.builds.values():
		var t: String = b["type"]
		if not (t == "campfire" or t == "bed" or t == "garden" or t in Game.SEATS):
			continue
		var d2: Vector3 = b["pos"] - p
		d2.y = 0.0
		var dist2 := d2.length()
		if dist2 > (2.4 if t == "garden" or t == "bed" else 2.0):
			continue
		var score2 := dist2 - fwd.dot(d2.normalized()) * 1.2 - 0.3
		if score2 < best:
			best = score2
			target = {"kind": "build", "id": b["id"], "type": t, "pos": b["pos"]}
	hud.set_prompt(_prompt_text())

func _prompt_text() -> String:
	if fstate == 1:
		return "Waiting for a bite...   [Click] reel in"
	if fstate == 2:
		return "!!  A BITE!  Click now!  !!"
	if fstate == 3:
		return "Hold Click to raise the green bar - keep the fish inside!"
	if target.is_empty():
		if tool == 3 and _find_cast_spot() != Vector3.ZERO:
			return "[Click] Cast your line"
		return ""
	var t: String = target["type"]
	if target["kind"] == "res":
		match t:
			"tree":
				return "[Click] Chop tree" if tool == 1 else ("Tree - press 2 for your axe" if count("axe") > 0 else "Tree - craft an Axe first (Tab)")
			"rock":
				return "[Click] Mine rock" if tool == 2 else ("Rock - press 3 for your pickaxe" if count("pickaxe") > 0 else "Rock - craft a Pickaxe first (Tab)")
			"bush":
				return "[E] Pick berries"
			"mushroom":
				return "[E] Pick mushrooms"
			"flower":
				return "[E] Pick flowers"
			"stick":
				return "[E] Pick up stick"
			"pebble":
				return "[E] Pick up pebbles"
	else:
		var b: Dictionary = world.builds.get(target["id"], {})
		if b.is_empty():
			return ""
		match t:
			"campfire":
				return "[E] Cook at the campfire"
			"bed":
				return "[E] Sleep" if world.is_night() else "[E] Take a nap (sleep at night to skip it)"
			"garden":
				var st: int = world.plot_stage(b)
				if st < 0:
					return "[E] Plant seeds" if _seed_choice() != "" else "Garden plot - find seeds in berry bushes & flowers"
				if st >= 3:
					return "[E] Harvest %s" % Game.item_name(b["crop"])
				return "Growing %s...  %d%%" % [Game.item_name(b["crop"]), int(world.plot_progress(b) * 100.0)]
			_:
				return "[E] Sit down"
	return ""

func interact() -> void:
	if action != 0:
		_stand_up()
		return
	if target.is_empty():
		return
	if target["kind"] == "res":
		var t: String = target["type"]
		if t == "tree" or t == "rock":
			use_tool()
			return
		model.swing()
		swing_count += 1
		Net.to_server("req_harvest", [target["id"]])
	else:
		var b: Dictionary = world.builds.get(target["id"], {})
		if not b.is_empty():
			try_interact_build(b)

func try_interact_build(b: Dictionary) -> void:
	var t: String = b["type"]
	match t:
		"campfire":
			hud.open_panel("cook")
		"bed":
			_end_fishing("")
			action = 3
			emote = 0
			collision_mask = 0
			_rest_pos = b["pos"] + Basis(Vector3.UP, b["rot"]) * Vector3(0, 0.62, 0.95)
			model.rotation.y = b["rot"]
			spawn_point = b["pos"] + Basis(Vector3.UP, b["rot"]) * Vector3(1.4, 0.3, 0)
			hud.toast("Zzz... (the night passes when everyone is asleep)", Color("6a7ac0"))
			hud.fade_to(0.45, 1.0)
		"garden":
			var st: int = world.plot_stage(b)
			if st < 0:
				var c := _seed_choice()
				if c == "":
					hud.toast("You need seeds! Berry bushes and flowers sometimes drop them.")
					return
				Net.to_server("req_plant", [b["id"], c])
			elif st >= 3:
				model.swing()
				Net.to_server("req_pick_plot", [b["id"]])
			else:
				hud.toast("Still growing - be patient!")
		_:
			if t in Game.SEATS:
				action = 4
				emote = 0
				collision_mask = 0
				_rest_pos = b["pos"] + Basis(Vector3.UP, b["rot"]) * Vector3(0, 0.0, -0.1)
				model.rotation.y = b["rot"]

func _seed_choice() -> String:
	for c in ["carrot", "strawberry", "pumpkin"]:
		if count(Game.CROPS[c]["seed"]) > 0:
			return c
	return ""

# ---------------------------------------------------------------- tools
func select_tool(i: int, quiet: bool = false) -> void:
	i = clampi(i, 0, 3)
	if i > 0 and count(TOOL_ITEMS[i]) <= 0:
		if not quiet:
			hud.toast("You don't have a %s yet - craft one in your bag (Tab)." % TOOL_NAMES[i])
		return
	if tool == 3 and i != 3:
		_end_fishing("")
	tool = i
	if not quiet:
		Sfx.play("click")
	_refresh_hotbar()

func _refresh_hotbar() -> void:
	var owned := [true, count("axe") > 0, count("pickaxe") > 0, count("rod") > 0]
	hud.update_hotbar(tool, owned)

func use_tool() -> void:
	if use_cd > 0.0 or action != 0:
		return
	if build_type != "":
		_place()
		return
	if tool == 3:
		use_cd = 0.25
		_fish_use()
		return
	use_cd = 0.5
	if tool == 0 and not target.is_empty() and target["kind"] == "res" and target["type"] != "tree" and target["type"] != "rock":
		interact()
		return
	emote = 0
	model.swing()
	swing_count += 1
	if target.is_empty() or target["kind"] != "res":
		return
	var t: String = target["type"]
	var rid: int = target["id"]
	if (t == "tree" and tool == 1) or (t == "rock" and tool == 2):
		var tp: Vector3 = target["pos"]
		get_tree().create_timer(0.2).timeout.connect(func() -> void: _hit(rid, t, tp))
	elif t == "tree" or t == "rock":
		hud.toast("You'll need %s for that." % ("an axe" if t == "tree" else "a pickaxe"))

func _hit(rid: int, t: String, tp: Vector3) -> void:
	if not is_inside_tree():
		return
	Sfx.play("chop" if t == "tree" else "mine")
	var chips := Game.particles("chips")
	if t == "rock":
		chips.color = Color("b8bcc0")
	world.add_child(chips)
	chips.global_position = tp + Vector3(0, 1.0 if t == "tree" else 0.5, 0)
	chips.emitting = true
	get_tree().create_timer(1.5).timeout.connect(chips.queue_free)
	world.shake_res(rid)
	hits[rid] = int(hits.get(rid, 0)) + 1
	if hits[rid] >= int(Game.RES_INFO[t]["hits"]):
		hits.erase(rid)
		Net.to_server("req_harvest", [rid])

func receive_loot(r: Dictionary) -> void:
	var t: String = r["type"]
	Sfx.play("pop")
	match t:
		"tree":
			add_item("wood", randi_range(3, 5))
			if randf() < 0.25:
				add_item("fiber", 1)
			if r["kind"] == 5:
				add_item("berries", randi_range(1, 3))
		"rock":
			add_item("stone", randi_range(3, 4))
			if r["kind"] == 1 or randf() < 0.07:
				add_item("crystal", 1)
		"bush":
			add_item("berries", randi_range(2, 3))
			add_item("fiber", randi_range(1, 2))
			if randf() < 0.35:
				add_item(["carrot_seeds", "pumpkin_seeds", "strawberry_seeds"][randi() % 3], 1)
		"mushroom":
			add_item("mushroom", randi_range(1, 2))
		"flower":
			add_item("flower", randi_range(1, 2))
			if randf() < 0.15:
				add_item("strawberry_seeds", 1)
		"stick":
			add_item("wood", 1)
			if randf() < 0.3:
				add_item("fiber", 1)
		"pebble":
			add_item("stone", randi_range(1, 2))
	_refresh_hotbar()

func craft(r: Dictionary) -> void:
	if r["station"] == "campfire" and not world.near_build(global_position, "campfire", 5.0):
		hud.toast("You need to be next to a campfire to cook.")
		return
	if not has_items(r["cost"]):
		hud.toast("Not enough ingredients.")
		Sfx.play("fail")
		return
	var out: String = r["out"]
	if Game.ITEMS[out].get("tool", false) and count(out) > 0:
		return
	take_items(r["cost"])
	add_item(out, int(r["n"]), true)
	stat_add("craft_" + out)
	if r["station"] == "campfire":
		stat_add("cooked")
		hud.toast("Cooked %s!  Smells amazing." % Game.item_name(out), Color("c0702f"))
	else:
		hud.toast("Crafted %s!" % Game.item_name(out), Color("4f8a4a"))
	Sfx.play("craft")
	if Game.ITEMS[out].get("tool", false):
		var idx := TOOL_ITEMS.find(out)
		if idx > 0:
			select_tool(idx, true)
	_refresh_hotbar()

func eat(id: String) -> void:
	if count(id) <= 0 or not Game.ITEMS.has(id) or not Game.ITEMS[id].has("food"):
		return
	inv[id] = count(id) - 1
	if inv[id] <= 0:
		inv.erase(id)
	var food := float(Game.ITEMS[id]["food"])
	hunger = minf(100.0, hunger + food)
	if Game.ITEMS[id].has("warm"):
		warmth = minf(100.0, warmth + float(Game.ITEMS[id]["warm"]))
	health = minf(100.0, health + food * 0.3)
	Sfx.play("eat")
	hud.toast("Yum, %s!  +%d tummy" % [Game.item_name(id), int(food)], Color("c0702f"))
	if hud.is_open():
		hud.refresh()

func eat_best() -> void:
	var best := ""
	var best_v := 0.0
	for id in inv.keys():
		if Game.ITEMS.has(id) and Game.ITEMS[id].has("food") and count(id) > 0:
			var v := float(Game.ITEMS[id]["food"])
			if v > best_v:
				best_v = v
				best = id
	if best == "":
		hud.toast("No food! Pick berries or mushrooms, or catch a fish.")
		return
	eat(best)

func set_emote(e: int) -> void:
	if action != 0:
		_stand_up()
	emote = e
	if e == 2:
		Sfx.play("craft", 1.3)

# ---------------------------------------------------------------- building
func start_build(type: String) -> void:
	end_build()
	_end_fishing("")
	build_type = type
	ghost_rot = 0
	ghost = world.factory.make(type, true, 0.0, 0)
	world.add_child(ghost)
	hud.set_build_hint("Building: %s  (%s)\nClick place  -  R rotate  -  X remove a piece  -  Right-click / B to stop" % [Game.BUILDS[type]["name"], Game.cost_text(Game.BUILDS[type]["cost"])])

func end_build() -> void:
	if ghost:
		ghost.queue_free()
		ghost = null
	build_type = ""
	hud.set_build_hint("")

func _ray(dist: float, mask: int) -> Dictionary:
	var from := cam.global_position
	var to := from + (-cam.global_transform.basis.z) * dist
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func _update_ghost() -> void:
	if build_type == "" or ghost == null:
		return
	var hit := _ray(16.0, 1 | 4)
	var hp: Vector3
	if hit.is_empty():
		hp = global_position + _cam_forward() * 4.0
		hp.y = world.height_at(hp.x, hp.z)
	else:
		hp = hit["position"]
	var flat := Vector3(hp.x - global_position.x, 0, hp.z - global_position.z)
	if flat.length() > 7.0:
		hp = global_position + flat.normalized() * 7.0
		hp.y = world.height_at(hp.x, hp.z)
	ghost_snap = world.snap(build_type, hp, ghost_rot)
	ghost.global_position = ghost_snap["pos"]
	ghost.rotation.y = ghost_snap["rot"]
	var k: String = ghost_snap["key"]
	var ok: bool = has_items(Game.BUILDS[build_type]["cost"]) and (k == "" or not world.keys.has(k))
	if ok != ghost_ok or Game.ghost_valid != ok:
		ghost_ok = ok
		Game.ghost_valid = ok
		_paint_ghost(ghost)

func _paint_ghost(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			c.material_override = Game.ghost_mat()
		_paint_ghost(c)

func _place() -> void:
	if ghost_snap.is_empty():
		return
	if not has_items(Game.BUILDS[build_type]["cost"]):
		hud.toast("Not enough materials: need %s" % Game.cost_text(Game.BUILDS[build_type]["cost"]))
		Sfx.play("fail")
		return
	if not ghost_ok:
		hud.toast("Something is already there.")
		Sfx.play("fail")
		return
	use_cd = 0.25
	model.swing()
	swing_count += 1
	Net.to_server("req_place", [build_type, ghost_snap["pos"], ghost_snap["rot"]])

func on_placed(type: String) -> void:
	take_items(Game.BUILDS[type]["cost"])
	stat_add("build_" + type)
	match type:
		"floor", "stone_floor":
			stat_add("floors")
		"wall", "window", "door":
			stat_add("walls")
		"roof", "peak_roof":
			stat_add("roofs")
	if Game.BUILDS[type]["cat"] != "structure":
		stat_add("decor")
	var sp := Game.particles("sparkle")
	world.add_child(sp)
	sp.global_position = ghost.global_position if ghost else global_position
	sp.emitting = true
	get_tree().create_timer(2.0).timeout.connect(sp.queue_free)
	if hud.is_open():
		hud.refresh()

func _try_remove() -> void:
	var hit := _ray(8.0, 4)
	if hit.is_empty():
		return
	var col: Object = hit["collider"]
	if col and col.has_meta("build_id"):
		Net.to_server("req_remove", [int(col.get_meta("build_id"))])

func on_removed(type: String, crop: String) -> void:
	var cost: Dictionary = Game.BUILDS[type]["cost"]
	for k in cost.keys():
		add_item(k, int(cost[k]), true)
	hud.toast("Picked up %s" % Game.BUILDS[type]["name"])
	if crop != "":
		add_item(Game.CROPS[crop]["seed"], 1, true)

func on_planted(crop: String) -> void:
	var s: String = Game.CROPS[crop]["seed"]
	take_items({s: 1})
	stat_add("planted")
	Sfx.play("pop", 1.2)
	hud.toast("Planted %s! Check back soon." % Game.item_name(crop).to_lower(), Color("4f8a4a"))

func on_crop_picked(crop: String) -> void:
	add_item(crop, randi_range(2, 4))
	if randf() < 0.6:
		add_item(Game.CROPS[crop]["seed"], randi_range(1, 2))
	stat_add("crops", 1)
	Sfx.play("craft")

# ---------------------------------------------------------------- fishing
func _find_cast_spot() -> Vector3:
	var fwd := _cam_forward()
	for d in [5.0, 3.5, 6.5, 2.5, 8.0]:
		var p: Vector3 = global_position + fwd * d
		if world.is_water(p):
			return Vector3(p.x, 0.02, p.z)
	return Vector3.ZERO

func _fish_use() -> void:
	match fstate:
		0:
			var spot := _find_cast_spot()
			if spot == Vector3.ZERO:
				hud.toast("Face the water and get closer to cast your line.")
				return
			model.swing()
			swing_count += 1
			emote = 0
			Sfx.play("cast")
			bobber_pos = spot
			bobber.global_position = spot
			bobber.visible = true
			cast_origin = global_position
			fstate = 1
			var mult := 1.0
			if world.weather == 2:
				mult = 0.6
			var tod: float = world.time_of_day()
			if (tod > 0.22 and tod < 0.32) or (tod > 0.7 and tod < 0.8):
				mult *= 0.7
			ftimer = randf_range(3.0, 9.0) * mult
			_splash(spot)
		1:
			_end_fishing("Reeled in. Nothing this time.")
		2:
			_start_minigame()

func _splash(p: Vector3) -> void:
	var s := Game.particles("splash")
	world.add_child(s)
	s.global_position = p
	s.emitting = true
	get_tree().create_timer(1.5).timeout.connect(s.queue_free)
	Sfx.play("splash")

func _pick_fish() -> Dictionary:
	var night: bool = world.is_night()
	var pool: Array = []
	var total := 0.0
	for f in Game.FISH:
		var w: String = f["when"]
		if w == "day" and night:
			continue
		if w == "night" and not night:
			continue
		if w == "rain" and world.weather != 2:
			continue
		pool.append(f)
		total += float(f["w"])
	var roll := randf() * total
	for f in pool:
		roll -= float(f["w"])
		if roll <= 0.0:
			return f
	return pool[0]

func _start_minigame() -> void:
	cur_fish = _pick_fish()
	fstate = 3
	zone_pos = 0.35
	zone_vel = 0.0
	fish_pos = 0.5
	fish_target = 0.5
	fish_tt = 0.0
	fprog = 0.3
	hud.show_fishing(true)
	Sfx.play("splash", 1.3)

func _fish_process(delta: float) -> void:
	if fstate == 0:
		return
	bobber.global_position = bobber_pos + Vector3(0, sin(_t * 3.0) * 0.03 - (0.12 if fstate == 2 else 0.0), 0)
	if fstate != 3 and global_position.distance_to(cast_origin) > 3.0:
		_end_fishing("Your line came back.")
		return
	match fstate:
		1:
			ftimer -= delta
			if ftimer <= 0.0:
				fstate = 2
				ftimer = 1.1
				Sfx.play("bite")
				_splash(bobber_pos)
		2:
			ftimer -= delta
			if ftimer <= 0.0:
				_end_fishing("It got away...")
				Sfx.play("fail")
		3:
			var diff: float = cur_fish["diff"]
			var zsize := 0.32 - diff * 0.14
			fish_tt -= delta
			if fish_tt <= 0.0:
				fish_target = randf()
				fish_tt = randf_range(0.35, 1.4) * (1.25 - diff)
			fish_pos = move_toward(fish_pos, fish_target, delta * (0.22 + diff * 1.1))
			var holding := Input.is_action_pressed("use") and not _ui_blocked()
			zone_vel += (2.6 if holding else -2.1) * delta
			zone_vel = clampf(zone_vel, -1.3, 1.3)
			zone_pos += zone_vel * delta
			if zone_pos < 0.0:
				zone_pos = 0.0
				zone_vel = absf(zone_vel) * 0.25
			if zone_pos > 1.0 - zsize:
				zone_pos = 1.0 - zsize
				zone_vel = -absf(zone_vel) * 0.25
			var inside := fish_pos >= zone_pos and fish_pos <= zone_pos + zsize
			fprog += (0.3 if inside else -0.2 * (0.8 + diff * 0.6)) * delta
			hud.update_fishing(zone_pos, zsize, fish_pos, fprog)
			if fprog >= 1.0:
				_catch()
			elif fprog <= 0.0:
				_end_fishing("The fish slipped away!")
				Sfx.play("fail")

func _catch() -> void:
	var f: Dictionary = cur_fish
	var size := randi_range(int(f["size"][0]), int(f["size"][1]))
	var id: String = f["id"]
	if id == "boot":
		add_item("old_boot", 1, true)
		hud.toast("You fished up... an Old Boot. Maybe it'd make a cute planter?", Color("6b4f3a"))
	else:
		if id == "golden":
			add_item("golden_fish", 1, true)
			stat_add("golden")
		else:
			add_item("raw_fish", 1, true)
		var best := int(fish_log.get(id, 0))
		var rec := " New record!" if size > best and best > 0 else ""
		hud.toast("You caught a %s!  (%d cm)%s" % [f["name"], size, rec], Color("2f6fa0"))
		stat_add("fish")
		if float(f["diff"]) >= 0.55:
			Net.send_announce("%s caught a %s! (%d cm)" % [Game.profile.get("name", "Someone"), f["name"], size])
	fish_log[id] = maxi(int(fish_log.get(id, 0)), size)
	var species := 0
	for k in fish_log.keys():
		if k != "boot":
			species += 1
	stats["species"] = species
	Sfx.play("catch")
	var sp := Game.particles("sparkle")
	world.add_child(sp)
	sp.global_position = global_position + Vector3(0, 1.8, 0)
	sp.emitting = true
	get_tree().create_timer(2.0).timeout.connect(sp.queue_free)
	emote = 5
	_end_fishing("")

func debug_catch() -> void:
	cur_fish = _pick_fish()
	fstate = 3
	_catch()

func _end_fishing(msg: String) -> void:
	if fstate == 0:
		return
	fstate = 0
	bobber.visible = false
	bobber_pos = Vector3.ZERO
	hud.show_fishing(false)
	if msg != "":
		hud.toast(msg)

# ---------------------------------------------------------------- journal
func check_journal() -> void:
	for t in Game.TASKS:
		var id: String = t["id"]
		if journal.has(id):
			continue
		if int(stats.get(t["stat"], 0)) >= int(t["need"]):
			journal[id] = true
			hud.toast("Goal complete: %s" % t["text"], Color("4f8a4a"))
			Sfx.play("task")
			var sp := Game.particles("sparkle")
			world.add_child(sp)
			sp.global_position = global_position + Vector3(0, 1.5, 0)
			sp.emitting = true
			get_tree().create_timer(2.0).timeout.connect(sp.queue_free)
			if journal.size() == Game.TASKS.size():
				hud.toast("You completed the whole journal! You're a true woodland legend.", Color("e89a3c"))
