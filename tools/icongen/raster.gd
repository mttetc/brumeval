extends SceneTree


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var size := int(args[1])
	var file := FileAccess.open(args[0], FileAccess.READ)
	var failures := 0
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty():
			continue
		var parts := line.split("\t")
		var svg := FileAccess.get_file_as_string(parts[0])
		var image := Image.new()
		if image.load_svg_from_string(svg, float(size) / 512.0) != OK:
			printerr("svg illisible : %s" % parts[0])
			failures += 1
			continue
		image.save_png(parts[1])
	quit(1 if failures > 0 else 0)
