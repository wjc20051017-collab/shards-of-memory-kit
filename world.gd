extends Node2D

const ROOM := Rect2(0, 0, 900, 340)
const POINTS := [Vector2(203, 228), Vector2(466, 221), Vector2(730, 226)]
const COLORS := [Color("#7cc1be"), Color("#efbe8f"), Color("#adabf0")]
const PERSON := [
	"   DDDDD   ", "  DTTTTDD  ", "  DTTTTTD  ", "  DSSSSD   ",
	"   SPSP    ", "   SSSS    ", "  DHCHHD   ", " DHHCHHHD  ",
	" DHHCHHHD  ", "  DHCHHD   ", "   DDDD    ", "  DDDDDD   ",
	"  TTT TT   ",
]

var marker := 0
var hero_position := Vector2(299, 287)
var motion := 0.0


func _draw() -> void:
	draw_rect(ROOM, Color("#151e37"))
	draw_rect(Rect2(0, 111, 900, 60), Color("#202c47"))
	for i in range(34):
		var point := Vector2(12 + ((i * 617) % 871), 9 + ((i * 163) % 137))
		draw_rect(Rect2(point, Vector2.ONE * (3 if i % 8 == 0 else 2)), Color("#7185a0"))
	for i in range(14):
		var height := 20 + (i * 73) % 59
		var x := i * 67.0
		draw_rect(Rect2(x, 184 - height, 61, height), Color("#19253b"))
		for row in range(1, int(height) / 11):
			var shade := Color("#675d66") if (i + row) % 3 == 0 else Color("#3b485f")
			draw_rect(Rect2(x + 10, 176 - row * 11, 12, 2), shade)
	draw_rect(Rect2(0, 184, 900, 7), Color("#927876"))
	draw_rect(Rect2(0, 191, 900, 149), Color("#2b3a52"))
	for row in range(7):
		var y := 198.0 + row * 24.0
		draw_line(Vector2(0, y), Vector2(900, y), Color("#24324a"), 2.0)
		for column in range(-1, 14):
			var x := column * 75 + (0 if row % 2 == 0 else 37)
			draw_line(Vector2(x, y), Vector2(x, y + 24), Color("#27354c"), 2.0)
	_draw_station()
	var active: Vector2 = POINTS[marker]
	var tint: Color = COLORS[marker]
	draw_circle(active + Vector2(0, -8), 13.0 + sin(motion * 3.0) * 2.0, Color(tint, 0.23))
	draw_rect(Rect2(active.x - 3.0, active.y - 12.0 + roundf(sin(motion * 3.0) * 2), 6.0, 6.0), tint)
	_draw_shadow(hero_position + Vector2(0, 3), Vector2(14, 4), Color(0.06, 0.09, 0.16, 0.5))
	var left := hero_position.round() - Vector2(16, 38)
	var palette := {"D": Color("#242131"), "S": Color("#f4bd9a"), "P": Color("#3b2c38"), "T": Color("#ad5659"), "H": Color("#7f4b75"), "C": Color("#c68a8b")}
	for y in range(PERSON.size()):
		for x in range(PERSON[y].length()):
			var tile: String = PERSON[y][x]
			if palette.has(tile):
				draw_rect(Rect2(left + Vector2(x, y) * 3.0, Vector2(3, 3)), palette[tile])


func _draw_shadow(at: Vector2, ell: Vector2, tint: Color) -> void:
	var points := PackedVector2Array()
	for index in range(16):
		points.append(at + Vector2.from_angle(index * TAU / 16.0) * ell)
	draw_colored_polygon(points, tint)


func _draw_station() -> void:
	for x: float in [169.0, 755.0]:
		draw_rect(Rect2(x, 68, 4, 134), Color("#9a949c"))
		draw_rect(Rect2(x - 10, 66, 24, 8), Color("#475066"))
		draw_rect(Rect2(x - 5, 74, 14, 7), Color("#e3bb91"))
		draw_colored_polygon(PackedVector2Array([Vector2(x - 5, 80), Vector2(x + 10, 80), Vector2(x + 69, 206), Vector2(x - 65, 206)]), Color(0.91, 0.65, 0.49, 0.1))
	draw_rect(Rect2(413, 160, 107, 33), Color("#433b4f"))
	draw_rect(Rect2(419, 159, 95, 4), Color("#a27775"))
	draw_rect(Rect2(420, 176, 94, 6), Color("#7c626b"))
	draw_rect(Rect2(412, 192, 109, 8), Color("#996f6f"))
	draw_rect(Rect2(420, 200, 6, 15), Color("#777483"))
	draw_rect(Rect2(506, 200, 6, 15), Color("#777483"))
	draw_rect(Rect2(699, 101, 33, 32), Color("#3d435d"))
	draw_rect(Rect2(703, 105, 25, 24), Color("#d8c9bb"))
	draw_rect(Rect2(714, 109, 2, 10), Color("#4e5067"))
	draw_rect(Rect2(715, 117, 7, 2), Color("#4e5067"))
