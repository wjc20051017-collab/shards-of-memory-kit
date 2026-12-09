extends SceneTree

const Stories := preload("res://story.gd")
const PLAY := preload("res://play.tscn")

var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(5.0).timeout.connect(func() -> void: quit(3))
	var demo := Stories.load_story(Stories.EXAMPLE)
	_check(not demo.has("error"), "bundled story validates")
	_check(Stories.choose(demo.story, "ticket", "ride").id == "ride", "ride ending")
	_check(Stories.choose(demo.story, "ticket", "stay").id == "stay", "stay ending")
	_check(Stories.choose(demo.story, "ticket", "absent").has("error"), "unknown choices rejected")
	_check(Stories.load_story("res://no-such-file.json").has("error"), "missing story reports an error")
	_check(Stories.from_text(" ", "diary", "").has("error"), "empty source rejected")
	var draft := Stories.from_text("从天桥醒来。\n去看自己没送出的信。", "outline", "虚构大纲")
	_check(draft.story.nodes.s1.speaker == "旁白", "outline imports")
	var chat := Stories.from_text("\ufeff甲：晚上见。\r\nLong Name: 月台见。\n【脚步声】", "chat", "虚构对话")
	_check(chat.story.nodes.s1.speaker == "甲" and chat.story.nodes.s2.speaker == "Long Name" and chat.story.nodes.s3.speaker == "旁白", "chat speakers and narration import")
	var diary := Stories.from_text("第一天。\n" + "我们一起走了很久。".repeat(55), "diary", "虚构日记")
	_check(diary.story.nodes.s1.speaker == "日记" and diary.story.nodes.size() > 2, "long diary wraps into more pages")
	for imported: Dictionary in [draft, chat, diary]:
		var ending: String = "s%d" % imported.story.nodes.size()
		_check(Stories.validate(imported.story).is_empty() and imported.story.nodes[ending].choices.is_empty(), "import has a valid playable ending")
	_check(Stories.write_story("user://private/test.json", draft.story) == OK, "writes local story")
	_check(Stories.write_story("user://private/test.json", chat.story) == OK, "replaces previous local story")
	_check(Stories.load_story("user://private/test.json").story.title == "虚构对话", "local story can be loaded")
	var game := PLAY.instantiate()
	root.add_child(game)
	await process_frame
	_check(game.heading.text == "末班车开往月亮", "graphical game opens template")
	var before: Vector2 = game.world.hero_position
	Input.action_press("ui_left")
	for frame in range(12):
		await physics_frame
	Input.action_release("ui_left")
	_check(game.world.hero_position.x < before.x, "movement responds to keyboard input")
	await _take("01-platform")
	game.world.hero_position = game.world.POINTS[game.world.marker]
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.keycode = KEY_E
	key.pressed = true
	root.push_input(key)
	await process_frame
	_check(game.dialogue.visible and game.speaker.text == "旁白", "nearby interaction opens dialogue")
	game.options.get_child(0).pressed.emit()
	_check(not game.dialogue.visible and game.node_id == "ticket", "first action advances the graphical game")
	game._show_page()
	game.options.get_child(1).pressed.emit()
	_check(game.node_id == "stay", "graphical game reaches a branch ending")
	game._show_page()
	await _take("02-dialogue")
	game._open_workshop()
	game.draft_kind.select(1)
	game.draft_text.text = "甲：你听见了吗？\n乙：火车快来了。"
	game.draft_title.text = "虚构测试"
	game._use_draft()
	_check(not game.workshop.visible and game.heading.text == "虚构测试", "workshop builds and opens pasted material")
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color("#7d9aaf"))
	_check(image.save_png("user://private/test-portrait.png") == OK, "portrait fixture written")
	game._show_page()
	game._use_portrait("user://private/test-portrait.png")
	_check(game.bust.texture != null and game.words.position.x > 200, "imported portrait leaves space for dialogue")
	game._set_page("s2")
	game._show_page()
	_check(game.bust.texture == null, "portrait belongs to its speaker")
	game._open_workshop()
	await _take("03-workshop")
	quit(1 if failed else 0)


func _take(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		return
	for frame in range(15):
		await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(args[0].path_join(name + ".png")) == OK, "captured " + name)


func _check(ok: bool, name: String) -> void:
	if ok:
		print("PASS ", name)
	else:
		printerr("FAIL ", name)
		failed = true
