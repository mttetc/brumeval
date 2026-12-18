## Mise en page de la barre de compétences aux tailles que l'interface reçoit
## vraiment : base 1920 × 1080 étirée en canvas_items, aspect « expand ».
## 16:9, ultra-large 21:9 (2560 × 1080), 16:10 (Steam Deck, 1920 × 1200), 4:3.
extends GutTest

const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(1920, 1200), Vector2i(1920, 1440)]


func _entries() -> Array[Dictionary]:
	var icon := SkillIcons.texture("lame_slash")
	var entries: Array[Dictionary] = [
		{"action": "attack", "icon": icon, "keyboard": "mouse_left", "keys": "J", "pad": "X", "group": 0},
		{"action": "heavy", "input": "", "icon": icon, "keyboard": "mouse_left", "keys": "J", "pad": "X", "hold": true, "group": 0},
	]
	for i in 4:
		entries.append({"action": "skill_%d" % (i + 1), "icon": icon, "keyboard": str(i + 1), "pad": "LB", "cost": 45, "group": 1})
	entries.append({"action": "dodge", "icon": icon, "keyboard": "mouse_right", "keys": "K", "pad": "B", "group": 2})
	entries.append({"action": "boost", "icon": icon, "keyboard": "R", "pad": "RT", "group": 2})
	return entries


func test_skill_bar_fits_and_stays_centred_at_every_size() -> void:
	for size in SIZES:
		var viewport := SubViewport.new()
		viewport.size = size
		add_child_autofree(viewport)
		var root := Control.new()
		root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		viewport.add_child(root)
		var bar := SkillBar.new()
		root.add_child(bar)
		bar.configure(_entries())
		await wait_process_frames(2)
		var screen := Rect2(Vector2.ZERO, Vector2(size))
		var rect := bar.get_global_rect()
		assert_true(screen.encloses(rect), "barre hors de l'écran à %s : %s" % [size, rect])
		assert_almost_eq(rect.get_center().x, size.x * 0.5, 1.0, "barre centrée à %s" % size)
		assert_almost_eq(screen.end.y - rect.end.y, SkillBar.MARGIN_BOTTOM, 1.0, "marge basse à %s" % size)
		assert_eq(bar.slots.size(), 8)
		for slot: SkillSlot in bar.slots.values():
			assert_true(rect.encloses(slot.get_global_rect()), "%s déborde de la barre à %s" % [slot.action, size])


func test_slot_shows_cooldown_seconds_and_refused_cost() -> void:
	var slot := SkillSlot.new()
	add_child_autofree(slot)
	slot.setup({"action": "skill_1", "icon": SkillIcons.texture("arc_fire"), "keyboard": "1", "pad": "LB", "cost": 12})
	slot.set_cooldown(2.4, 6.0)
	assert_eq(slot._seconds.text, "3")
	assert_almost_eq(slot._sweep.value, 0.4, 0.001)
	slot.set_cooldown(0.0, 6.0)
	assert_eq(slot._seconds.text, "")
	slot.set_affordable(false)
	assert_ne(slot._icon.modulate, Color.WHITE, "une compétence hors de portée s'assombrit, pas seulement sa couleur de coût")


func test_every_class_has_an_icon_for_each_action() -> void:
	var catalog := JsonContentCatalog.new("res://content")
	for job_id in ["lame", "arcaniste", "chasseur", "clerc"]:
		var job := catalog.get_job(job_id)
		var ids: Array[String] = [job.combo[0], job.heavy, job.mobility]
		ids.append_array(job.skills)
		for id in ids:
			assert_true(ResourceLoader.exists("res://assets/ui/icons/%s.png" % SkillIcons._base(id)), "%s : icône de %s" % [job_id, id])
	assert_true(ResourceLoader.exists("res://assets/ui/icons/arc_cata.png"))
	assert_true(ResourceLoader.exists("res://assets/ui/icons/boost.png"))


func test_gauge_trail_holds_then_drains_and_heals_snap_it() -> void:
	var gauge := Gauge.new()
	add_child_autofree(gauge)
	gauge.snap(1.0)
	gauge.set_ratio(0.6)
	gauge._process(Gauge.TRAIL_DELAY * 0.5)
	assert_eq(gauge._trail, 1.0, "la traînée attend avant de se vider")
	gauge._process(Gauge.TRAIL_DELAY)
	gauge._process(0.2)
	assert_lt(gauge._trail, 1.0)
	assert_gt(gauge._trail, 0.6)
	gauge.set_ratio(0.9)
	assert_eq(gauge._trail, 0.9, "un soin rattrape la traînée")
	assert_gt(gauge._flash, 0.0, "un gain franc fait briller la jauge")


func test_bar_follows_the_device_mouse_keyboard_alone_or_pad() -> void:
	var bar := SkillBar.new()
	add_child_autofree(bar)
	bar.configure(_entries())
	var attack: SkillSlot = bar.slots["attack"]
	var dodge: SkillSlot = bar.slots["dodge"]
	assert_true(attack._glyph.visible, "avec la souris : le pictogramme du clic")
	bar.set_mode("keys")
	assert_false(attack._glyph.visible)
	assert_eq(attack._key.text, "J")
	assert_eq(dodge._key.text, "K")
	bar.set_mode("pad")
	assert_eq(dodge._key.text, "B")
	assert_true(bar.slots["heavy"].hold, "le coup chargé s'annonce comme une touche à maintenir")
	assert_eq(bar.slots["heavy"].input_action, "", "le coup chargé n'a pas d'action à lui")


func test_every_key_and_button_drives_a_single_action() -> void:
	InputSetup.install()
	var seen := {}
	for action: String in InputSetup.actions():
		for event in InputMap.action_get_events(action):
			var id := ""
			if event is InputEventKey:
				id = "key %d" % (event as InputEventKey).physical_keycode
			elif event is InputEventMouseButton:
				id = "souris %d" % (event as InputEventMouseButton).button_index
			elif event is InputEventJoypadButton:
				id = "bouton %d" % (event as InputEventJoypadButton).button_index
			elif event is InputEventJoypadMotion:
				id = "axe %d %s" % [(event as InputEventJoypadMotion).axis, signf((event as InputEventJoypadMotion).axis_value)]
			assert_false(seen.has(id), "%s sert à la fois à %s et à %s" % [id, seen.get(id, ""), action])
			seen[id] = action
	assert_false(seen.has("key %d" % KEY_SPACE), "Espace reste libre pour le saut")


func test_sound_bank_has_every_sound_the_game_asks_for() -> void:
	for sound in ["swing", "swing_heavy", "hit", "swing_sword", "swing_staff", "swing_mace", "hit_sword", "hit_staff",
			"hit_mace", "hit_bow", "hit_magic", "shoot", "cast", "enemy_attack", "slam", "crit", "hit_weak", "break",
			"hurt", "enemy_die", "block", "parry", "guard", "dodge", "blink", "boost", "charge_1", "charge_2", "charge_3",
			"rune", "perfect", "seal_burst", "heal", "fire", "ice", "lightning", "wind", "light", "step_grass",
			"step_stone", "step_wood", "step_water", "door", "open", "talk", "cursor", "confirm", "cancel", "unlock", "level_up"]:
		assert_true(Sfx.has(sound), "bruitage manquant : " + sound)
		assert_not_null(Sfx.stream(sound), "bruitage illisible : " + sound)


func test_sound_variants_never_repeat_twice_in_a_row() -> void:
	var previous: AudioStream = null
	for i in 12:
		var stream := Sfx.stream("hit_sword")
		assert_ne(stream, previous, "la même variante deux fois de suite")
		previous = stream
