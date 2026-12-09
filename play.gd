extends Control

const Stories := preload("res://story.gd")
const World := preload("res://world.gd")
const TEXT := Color("#eee5df")
const MUTED := Color("#a8b6cd")
const ACCENT := Color("#eac09c")

var book := {}
var node_id := ""
var world: World
var heading: Label
var hint: Label
var speaker: Label
var words: RichTextLabel
var bust: TextureRect
var dialogue: Panel
var options: HBoxContainer
var workshop: Panel
var draft_title: LineEdit
var draft_text: TextEdit
var draft_kind: OptionButton
var status: Label
var picker: FileDialog
var pick_action: Callable
var dialogue_fade: Tween


func _ready() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC", "Arial"])
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 17
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", Color("#1c2434"))
	theme.set_stylebox("normal", "Button", _style(Color("#25334d"), Color("#567083")))
	theme.set_stylebox("hover", "Button", _style(Color("#dbb79c"), Color("#eacfb9")))
	theme.set_stylebox("pressed", "Button", _style(Color("#b7957e"), Color("#dfbfa3")))
	_build_ui()
	var args := OS.get_cmdline_user_args()
	var story_path := args[1] if args.size() == 2 and args[0] == "--story" else Stories.LOCAL
	var loaded := Stories.load_story(story_path)
	if loaded.has("error"):
		if story_path != Stories.LOCAL:
			status.text = loaded.error
			workshop.show()
		loaded = Stories.load_story(Stories.EXAMPLE)
	_load(loaded.story)


func _build_ui() -> void:
	var base := ColorRect.new()
	base.color = Color("#0e1727")
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(self, base, Rect2(0, 0, 960, 600))
	heading = _label(self, "", Rect2(30, 20, 548, 55), 32, TEXT)
	_button(self, "制作故事", Rect2(604, 29, 150, 37), _open_workshop)
	_button(self, "重玩", Rect2(765, 29, 72, 37), _restart)
	_button(self, "示例", Rect2(849, 29, 80, 37), func() -> void: _load(Stories.load_story(Stories.EXAMPLE).story))
	world = World.new()
	world.position = Vector2(30, 90)
	add_child(world)
	hint = _label(self, "", Rect2(32, 442, 895, 91), 20, ACCENT)
	_label(self, "WASD 或方向键移动   E  /  Enter 调查", Rect2(32, 543, 890, 35), 15, MUTED)

	dialogue = _panel(self, Rect2(30, 338, 900, 240), Color("#101b2e"))
	bust = TextureRect.new()
	bust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bust.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(dialogue, bust, Rect2(10, -136, 218, 318))
	speaker = _label(dialogue, "", Rect2(23, 11, 620, 33), 18, ACCENT)
	_button(dialogue, "加入立绘", Rect2(787, 10, 99, 30), _open_portrait)
	words = RichTextLabel.new()
	words.add_theme_color_override("default_color", TEXT)
	words.add_theme_font_size_override("normal_font_size", 20)
	words.add_theme_constant_override("line_separation", 7)
	_place(dialogue, words, Rect2(23, 52, 851, 111))
	options = HBoxContainer.new()
	options.add_theme_constant_override("separation", 8)
	_place(dialogue, options, Rect2(21, 181, 858, 42))
	dialogue.hide()

	workshop = _panel(self, Rect2(30, 88, 900, 486), Color("#141f32"))
	_button(workshop, "返回游戏", Rect2(756, 15, 125, 34), workshop.hide)
	draft_title = LineEdit.new()
	draft_title.placeholder_text = "给故事起个名字"
	draft_title.max_length = 80
	_place(workshop, draft_title, Rect2(20, 17, 411, 36))
	draft_kind = OptionButton.new()
	for kind: String in Stories.KINDS_ZH:
		draft_kind.add_item(kind)
	_place(workshop, draft_kind, Rect2(442, 17, 126, 36))
	_button(workshop, "打开文本或剧情", Rect2(579, 17, 164, 36), _open_source)
	draft_text = TextEdit.new()
	draft_text.placeholder_text = "说几句你的故事，或粘贴大纲、聊天片段、日记。可以使用系统语音输入。"
	draft_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_place(workshop, draft_text, Rect2(20, 66, 860, 314))
	status = _label(workshop, "", Rect2(21, 390, 857, 35), 15, MUTED)
	_button(workshop, "导出当前剧情", Rect2(20, 434, 164, 36), _export_story)
	_button(workshop, "生成并试玩", Rect2(716, 434, 164, 36), _use_draft)
	workshop.hide()

	picker = FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_selected.connect(func(path: String) -> void: pick_action.call(path))
	add_child(picker)


func _physics_process(delta: float) -> void:
	if dialogue.visible or workshop.visible or picker.visible:
		return
	var movement := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)
	if keys != Vector2.ZERO:
		movement = keys.normalized()
	world.hero_position = (world.hero_position + movement * 215.0 * delta).clamp(Vector2(21, 212), Vector2(879, 325))
	world.motion += delta
	world.queue_redraw()
	var spot: String = book.nodes[node_id].spot
	hint.text = "E  调查 · " + spot if _near() else "去亮点处调查 · " + spot


func _unhandled_key_input(event: InputEvent) -> void:
	if dialogue.visible or workshop.visible or picker.visible or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_E or event.is_action_pressed("ui_accept"):
		if _near():
			_show_page()
			get_viewport().set_input_as_handled()


func _near() -> bool:
	return world.hero_position.distance_to(World.POINTS[world.marker]) <= 51.0


func _load(story: Dictionary) -> void:
	book = story
	heading.text = book.title
	_restart()


func _restart() -> void:
	world.hero_position = Vector2(299, 287)
	_set_page(book.start)


func _set_page(id: String) -> void:
	node_id = id
	var spot: String = book.nodes[node_id].spot
	var known := Stories.SPOTS.find(spot)
	world.marker = known if known >= 0 else posmod(spot.hash(), World.POINTS.size())
	dialogue.hide()
	world.queue_redraw()


func _show_page() -> void:
	var page: Dictionary = book.nodes[node_id]
	dialogue.show()
	speaker.text = page.speaker
	words.text = page.text
	words.scroll_to_line(0)
	_update_portrait()
	for child in options.get_children():
		options.remove_child(child)
		child.queue_free()
	for choice: Dictionary in page.choices:
		_option(choice.label, _set_page.bind(choice.to))
	if page.choices.is_empty():
		_option("故事结束 · 重玩", _restart)
	if is_instance_valid(dialogue_fade):
		dialogue_fade.kill()
	dialogue.modulate.a = 0.0
	dialogue_fade = create_tween()
	dialogue_fade.tween_property(dialogue, "modulate:a", 1.0, 0.17)


func _option(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.tooltip_text = text
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	options.add_child(button)


func _open_workshop() -> void:
	status.text = ""
	workshop.show()


func _open_source() -> void:
	_pick(["*.txt, *.md ; 文本", "*.json ; 剧情 JSON"], FileDialog.FILE_MODE_OPEN_FILE, _read_source)


func _read_source(path: String) -> void:
	if path.get_extension().to_lower() == "json":
		var result := Stories.load_story(path)
		if result.has("error"):
			status.text = result.error
			return
		_accept(result.story)
		return
	var raw := Stories.read_text(path)
	if raw.has("error"):
		status.text = raw.error
		return
	draft_text.text = raw.text
	if draft_title.text.is_empty():
		draft_title.text = path.get_file().get_basename()
	status.text = "已读入文字。"


func _use_draft() -> void:
	var result := Stories.from_text(draft_text.text, Stories.KINDS[draft_kind.selected], draft_title.text)
	if result.has("error"):
		status.text = result.error
		return
	_accept(result.story)


func _accept(story: Dictionary) -> void:
	var error := Stories.write_story(Stories.LOCAL, story)
	if error != OK:
		status.text = "保存失败 · " + error_string(error)
		return
	_load(story)
	workshop.hide()


func _export_story() -> void:
	_pick(["*.json ; 剧情 JSON"], FileDialog.FILE_MODE_SAVE_FILE, _write_export)


func _write_export(path: String) -> void:
	var error := Stories.write_story(path, book)
	status.text = "已导出当前可玩的剧情。" if error == OK else "保存失败 · " + error_string(error)


func _open_portrait() -> void:
	_pick(["*.png, *.jpg, *.jpeg, *.webp ; 角色图片"], FileDialog.FILE_MODE_OPEN_FILE, _use_portrait)


func _use_portrait(path: String) -> void:
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		hint.text = "无法读取图片。"
		return
	var scale := minf(1, 768.0 / maxf(image.get_width(), image.get_height()))
	if scale < 1.0:
		image.resize(roundi(image.get_width() * scale), roundi(image.get_height() * scale), Image.INTERPOLATE_LANCZOS)
	var destination := _portrait_path()
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destination.get_base_dir()))
	if error == OK:
		error = image.save_png(destination)
	if error == OK:
		_update_portrait()
	else:
		hint.text = "无法保存立绘。"


func _portrait_path() -> String:
	var name: String = book.nodes[node_id].speaker
	return "user://private/portraits/%s/%s.png" % [JSON.stringify(book).sha256_text(), name.sha256_text()]


func _update_portrait() -> void:
	var path := _portrait_path()
	var image: Image
	if FileAccess.file_exists(path):
		image = Image.load_from_file(path)
	bust.texture = ImageTexture.create_from_image(image) if image != null and not image.is_empty() else null
	var left := 225.0 if bust.texture != null else 23.0
	speaker.position.x = left
	words.position.x = left
	words.size.x = 874.0 - left


func _pick(filters: PackedStringArray, mode: FileDialog.FileMode, callback: Callable) -> void:
	pick_action = callback
	picker.filters = filters
	picker.file_mode = mode
	picker.popup_centered_ratio(0.75)


func _style(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


func _panel(parent: Control, rect: Rect2, fill: Color) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _style(fill, Color("#455c75")))
	_place(parent, panel, rect)
	return panel


func _label(parent: Control, text: String, rect: Rect2, points: int, tint: Color) -> Label:
	var control := Label.new()
	control.text = text
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	control.add_theme_font_size_override("font_size", points)
	control.add_theme_color_override("font_color", tint)
	control.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent, control, rect)
	return control


func _button(parent: Control, title: String, rect: Rect2, action: Callable) -> Button:
	var control := Button.new()
	control.text = title
	control.pressed.connect(action)
	_place(parent, control, rect)
	return control


func _place(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size
