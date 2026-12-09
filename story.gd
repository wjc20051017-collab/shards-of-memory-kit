extends RefCounted

const EXAMPLE := "res://example.json"
const LOCAL := "user://private/story.json"
const KINDS := ["outline", "chat", "diary"]
const KINDS_ZH := ["口述 / 大纲", "对话", "日记"]
const MAX_SOURCE_BYTES := 512 * 1024
const MAX_STORY_BYTES := 4 * 1024 * 1024
const MAX_NODES := 1500
const MAX_LINE := 230
const SPOTS := ["窗边", "长椅", "旧钟"]


static func read_text(path: String, limit := MAX_SOURCE_BYTES) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "无法读取文件。"}
	if file.get_length() > limit:
		return {"error": "文件超过 %d KiB，请挑选要做进游戏的片段。" % (limit / 1024)}
	var value := file.get_as_text().trim_prefix("\ufeff").strip_edges()
	if value.is_empty():
		return {"error": "文件没有内容。"}
	return {"text": value}


static func load_story(path: String) -> Dictionary:
	var source := read_text(path, MAX_STORY_BYTES)
	if source.has("error"):
		return source
	var parser := JSON.new()
	if parser.parse(source.text) != OK:
		return {"error": "JSON 第 %d 行：%s" % [parser.get_error_line(), parser.get_error_message()]}
	var issue := validate(parser.data)
	return {"story": parser.data} if issue.is_empty() else {"error": issue}


static func validate(data: Variant) -> String:
	if not data is Dictionary:
		return "故事必须是一个 JSON 对象。"
	var book: Dictionary = data
	if not _nonempty(book.get("title")) or not _nonempty(book.get("start")) or not book.get("nodes") is Dictionary:
		return "需要 title、start 和 nodes。"
	var nodes: Dictionary = book.nodes
	if not nodes.has(book.start) or nodes.size() > MAX_NODES:
		return "起始段落不存在，或段落数量超过 %d。" % MAX_NODES
	for id: Variant in nodes:
		var raw: Variant = nodes[id]
		if not _nonempty(id) or not raw is Dictionary:
			return "段落 ID 和内容格式不正确。"
		var page: Dictionary = raw
		if not _nonempty(page.get("text")) or not _nonempty(page.get("speaker")) or not _nonempty(page.get("spot")):
			return "%s 缺少 text、speaker 或 spot。" % id
		if not page.get("choices") is Array or page.choices.size() > 4:
			return "%s 的 choices 应是 0 至 4 项的数组。" % id
		var ids := {}
		for option: Variant in page.choices:
			if not option is Dictionary or not _nonempty(option.get("id")) or not _nonempty(option.get("label")) or not _nonempty(option.get("to")):
				return "%s 的每个选项都需要 id、label、to。" % id
			if ids.has(option.id) or not nodes.has(option.to):
				return "%s 有重复选项或指向了不存在的段落。" % id
			ids[option.id] = true
	return ""


static func _nonempty(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()


static func from_text(raw: String, kind: String, title: String) -> Dictionary:
	if kind not in KINDS:
		return {"error": "请选择大纲、对话或日记。"}
	if raw.to_utf8_buffer().size() > MAX_SOURCE_BYTES:
		return {"error": "文字超过 512 KiB，请挑选要做进游戏的片段。"}
	var lines := raw.trim_prefix("\ufeff").replace("\r\n", "\n").replace("\r", "\n").split("\n")
	var nodes := {}
	var previous := ""
	var visited := 0
	for source_line: String in lines:
		var line := source_line.strip_edges()
		if line.is_empty():
			continue
		var speaker := "日记" if kind == "diary" else "旁白"
		if kind == "chat":
			var separators: Array[int] = [line.find(":"), line.find("：")]
			var at := line.length()
			for marker: int in separators:
				if marker > 0:
					at = mini(at, marker)
			var name := line.left(at).strip_edges()
			var speech := line.substr(at + 1).strip_edges()
			if at < line.length() and at < 25 and not speech.is_empty():
				speaker = name
				line = speech
		var spot: String = SPOTS[visited % SPOTS.size()]
		visited += 1
		while not line.is_empty():
			if nodes.size() >= MAX_NODES:
				return {"error": "段落超过 %d 个，请分成几章。" % MAX_NODES}
			var id := "s%d" % (nodes.size() + 1)
			var take := _cut_line(line)
			nodes[id] = {"speaker": speaker, "text": line.left(take), "spot": spot, "choices": []}
			if not previous.is_empty():
				nodes[previous].choices.append({"id": "next", "label": "继续", "to": id})
			previous = id
			line = line.substr(take).strip_edges()
	if nodes.is_empty():
		return {"error": "请先写一小段内容。"}
	return {"story": {"title": title.strip_edges() if not title.strip_edges().is_empty() else "我的像素故事", "start": "s1", "nodes": nodes}}


static func _cut_line(line: String) -> int:
	if line.length() <= MAX_LINE:
		return line.length()
	for index in range(MAX_LINE - 1, MAX_LINE / 2, -1):
		if "。！？.!?；;，,".contains(line[index]):
			return index + 1
	return MAX_LINE


static func write_story(path: String, story: Dictionary) -> Error:
	var folder := path.get_base_dir()
	if not folder.is_empty():
		var open_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		if open_error != OK:
			return open_error
	var temporary := path + ".pending"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(story, "  ") + "\n")
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(temporary, path)


static func current(book: Dictionary, id: String) -> Dictionary:
	if not book.nodes.has(id):
		return {"error": "找不到段落 %s。" % id}
	return {"id": id, "title": book.title, "page": book.nodes[id]}


static func choose(book: Dictionary, id: String, action: String) -> Dictionary:
	var result := current(book, id)
	if result.has("error"):
		return result
	for option: Dictionary in result.page.choices:
		if option.id == action:
			return current(book, option.to)
	return {"error": "当前段落没有选项 %s。" % action}
