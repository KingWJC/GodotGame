extends RefCounted

## ASCII 预制块解析。令牌见 doc/21 §4.3：
## # 墙  . 地面  , 细节地面  P 柱  S 出生  E 敌人  X 门  D 道具  L 光源  F 前景  B 可破坏占位
## 不用 class_name（避免 headless 首次加载全局类未登记）；调用方 preload 本脚本。

const WALKABLE := ".,SEDXLFB" ## 含锚点所在格均可走（锚点在地面上）
const LAYOUT_ROOT := "res://data/rooms/layouts"

var room_id: String = ""
var variant: String = ""
var width: int = 0
var height: int = 0
var cells: PackedStringArray = PackedStringArray() ## row-major 单字符
var spawn_cell: Vector2i = Vector2i(-1, -1)
var door_cells: Array[Vector2i] = []
var enemy_cells: Array[Vector2i] = []
var prop_cells: Array[Vector2i] = []
var light_cells: Array[Vector2i] = []
var fg_cells: Array[Vector2i] = []
var pillar_cells: Array[Vector2i] = []
var breakable_cells: Array[Vector2i] = []


static func list_variants(room_id: String) -> PackedStringArray:
	var dir_path := "%s/%s" % [LAYOUT_ROOT, room_id]
	var out: PackedStringArray = PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.ends_with(".layout"):
			out.append(name.trim_suffix(".layout"))
		name = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


static func pick_variant(room_id: String, seed_value: int) -> String:
	var variants := list_variants(room_id)
	if variants.is_empty():
		return ""
	var idx := absi(seed_value) % variants.size()
	return variants[idx]


static func load_layout(room_id: String, variant: String) -> RefCounted:
	var path := "%s/%s/%s.layout" % [LAYOUT_ROOT, room_id, variant]
	if not FileAccess.file_exists(path):
		push_warning("layout missing %s" % path)
		return null
	var text := FileAccess.get_file_as_string(path)
	return parse(text, room_id, variant)


static func parse(text: String, room_id: String = "", variant: String = "") -> RefCounted:
	var layout = new()
	layout.room_id = room_id
	layout.variant = variant
	var lines: PackedStringArray = PackedStringArray()
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("//") or line.begins_with(";"):
			continue
		## 去 CR
		line = line.replace("\r", "")
		lines.append(line)
	if lines.is_empty():
		return null
	layout.height = lines.size()
	layout.width = lines[0].length()
	layout.cells.resize(layout.width * layout.height)
	for y in layout.height:
		var row := lines[y]
		if row.length() < layout.width:
			row = row.rpad(layout.width, "#")
		for x in layout.width:
			var ch := row.substr(x, 1)
			layout.cells[y * layout.width + x] = ch
			var cell := Vector2i(x, y)
			match ch:
				"S":
					layout.spawn_cell = cell
				"X":
					layout.door_cells.append(cell)
				"E":
					layout.enemy_cells.append(cell)
				"D":
					layout.prop_cells.append(cell)
				"L":
					layout.light_cells.append(cell)
				"F":
					layout.fg_cells.append(cell)
				"P":
					layout.pillar_cells.append(cell)
				"B":
					layout.breakable_cells.append(cell)
	return layout


func at(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= width or y >= height:
		return "#"
	return cells[y * width + x]


func is_wall(x: int, y: int) -> bool:
	var ch := at(x, y)
	return ch == "#" or ch == "P"


func is_walkable(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= width or y >= height:
		return false
	var ch := at(x, y)
	if ch == "#" or ch == "P":
		return false
	return true


func cell_center(cell: Vector2i, tile_px: int = 32) -> Vector2:
	return Vector2((cell.x + 0.5) * tile_px, (cell.y + 0.5) * tile_px)


## 洪水填充：从 start 可达的所有可行走格。
func flood_reachable(start: Vector2i) -> Dictionary:
	var seen: Dictionary = {}
	if not is_walkable(start.x, start.y):
		return seen
	var q: Array[Vector2i] = [start]
	seen[start] = true
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d: Vector2i in dirs:
			var nxt: Vector2i = c + d
			if seen.has(nxt):
				continue
			if not is_walkable(nxt.x, nxt.y):
				continue
			seen[nxt] = true
			q.append(nxt)
	return seen


func connectivity_ok() -> bool:
	if spawn_cell.x < 0:
		return false
	var reach := flood_reachable(spawn_cell)
	for d in door_cells:
		if not reach.has(d):
			return false
	for e in enemy_cells:
		if not reach.has(e):
			return false
	return true
