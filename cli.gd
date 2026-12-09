extends SceneTree

const Stories := preload("res://story.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var response := _run(args)
	print(JSON.stringify(response))
	quit(1 if response.has("error") else 0)


func _run(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return _usage()
	if args[0] == "import":
		if args.size() != 5:
			return _usage()
		var raw := Stories.read_text(args[2])
		if raw.has("error"):
			return raw
		var result := Stories.from_text(raw.text, args[1], args[4])
		if result.has("error"):
			return result
		if FileAccess.file_exists(args[3]):
			return {"error": "输出文件已存在，请改用新路径。"}
		var error := Stories.write_story(args[3], result.story)
		return {"ok": true, "output": args[3], "nodes": result.story.nodes.size()} if error == OK else {"error": error_string(error)}
	if args.size() < 2 or args[0] not in ["validate", "show", "choose"]:
		return _usage()
	var loaded := Stories.load_story(Stories.EXAMPLE if args[1] == "demo" else args[1])
	if loaded.has("error"):
		return loaded
	match args[0]:
		"validate":
			return {"ok": true, "title": loaded.story.title, "nodes": loaded.story.nodes.size()} if args.size() == 2 else _usage()
		"show":
			if args.size() > 3:
				return _usage()
			return Stories.current(loaded.story, args[2] if args.size() == 3 else loaded.story.start)
		"choose":
			if args.size() == 4:
				return Stories.choose(loaded.story, args[2], args[3])
	return _usage()


func _usage() -> Dictionary:
	return {"error": "用法", "usage": ["show <story.json|demo> [node]", "choose <story.json|demo> <node> <choice>", "validate <story.json|demo>", "import <outline|chat|diary> <input.txt> <output.json> <title>"]}
