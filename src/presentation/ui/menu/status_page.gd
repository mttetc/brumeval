class_name StatusPage
extends MenuPage

const BODY_CROP := Rect2(10, 0, 44, 70)


func help() -> String:
	return "Attributs et compétences du héros."


func build() -> void:
	var job := App.catalog.get_job(hero.job_id)
	var preview := SpritePreview.new()
	preview.crop = BODY_CROP
	preview.position = Vector2(0, 40)
	preview.size = Vector2(300, 478)
	preview.turn_every = 1.2
	preview.anim = HeroLook.anim(hero, "idle")
	preview.show_sprite("heroes/%s_%s_%d" % [hero.job_id, hero.appearance.body, hero.appearance.hair_style], HeroLook.palette(hero),
		HeroLook.weapon_sheet(hero), HeroLook.weapon_palette(hero.weapon_for(job)))
	add_child(preview)

	var left := 340.0
	var width := WIDTH - left
	var name := UiTheme.label(hero.name, 44)
	name.position = Vector2(left, 0)
	add_child(name)
	var title := UiTheme.label("%s  ·  %s" % [job.name, job.title], 24, UiTheme.MUTED)
	title.position = Vector2(left, 56)
	add_child(title)
	var level := UiTheme.label("Nv %d" % hero.level, 30, UiTheme.TEXT, "numbers")
	level.position = Vector2(left, 0)
	level.size = Vector2(width, 50)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(level)
	var needed := Leveling.experience_to_next(hero.level)
	var exp_text := UiTheme.label("Expérience   %d / %d" % [hero.experience, needed], 20, UiTheme.MUTED, "numbers")
	exp_text.position = Vector2(left, 96)
	add_child(exp_text)
	var exp_bar := UiBar.new(UiTheme.ACCENT, 4.0)
	exp_bar.position = Vector2(left, 128)
	exp_bar.size = Vector2(width, 4)
	exp_bar.snap(float(hero.experience) / maxf(float(needed), 1.0))
	add_child(exp_bar)

	var attributes := section("Attributs", width)
	attributes.position = Vector2(left, 156)
	add_child(attributes)
	var stats := App.heroes.stats_of(hero).to_dict()
	var half := (width - 20.0) * 0.5
	for i in Stats.KEYS.size():
		var key: String = Stats.KEYS[i]
		var row := stat_row(key, float(stats[key]), half, job.resource.name if key == "max_sp" else "")
		row.position = Vector2(left + (i % 2) * (half + 20.0), 200 + int(i / 2) * 46)
		add_child(row)

	var skills := section("Compétences", width)
	skills.position = Vector2(left, 400)
	add_child(skills)
	var moves := App.heroes.moveset_of(hero)
	var index := 0
	for id: String in moves["skills"]:
		var attack := App.catalog.get_attack(id)
		var icon := UiTheme.icon(SkillIcons.texture(id), 52.0)
		icon.position = Vector2(left + (index % 2) * (half + 20.0) + 8, 448 + int(index / 2) * 64)
		add_child(icon)
		var label := UiTheme.label(attack.name, 24)
		label.position = icon.position + Vector2(66, 10)
		add_child(label)
		index += 1
