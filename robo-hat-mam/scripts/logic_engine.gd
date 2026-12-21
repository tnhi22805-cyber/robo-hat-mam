class_name LogicEngine
extends RefCounted

# Direction constants: 0=North(-Y), 1=East(+X), 2=South(+Y), 3=West(-X)
const DIR_VECS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0)
]

const TILE_FLOOR := "."
const TILE_WALL := "#"
const TILE_PIT := "~"
const TILE_GOAL := "G"
const TILE_BRIDGE := "B"

var width: int = 4
var height: int = 4
var optimal_cards: int = 1
var level_data: Dictionary = {}

# Runtime mutable state
var grid: Array = [] # Array[Array[String]]
var robot_pos: Vector2i = Vector2i.ZERO
var robot_dir: int = 1
var collectibles: Array = [] # Array[{"id": int, "pos": Vector2i, "collected": bool}]
var crates: Array = [] # Array[{"id": int, "pos": Vector2i, "filled_pit": bool}]
var switches: Array = [] # Array[{"id": String, "pos": Vector2i, "active": bool, "targets": Array[Vector2i]}]
var gates: Array = [] # Array[{"pos": Vector2i, "open": bool, "switch_id": String}]


func load_level(data: Dictionary) -> void:
	level_data = data.duplicate(true)
	reset()


func reset() -> void:
	width = int(level_data.get("width", 4))
	height = int(level_data.get("height", 4))
	optimal_cards = int(level_data.get("optimal_cards", 1))

	grid = []
	var raw_grid: Array = level_data.get("grid", [])
	for y in range(height):
		var row: Array = []
		var line := str(raw_grid[y]) if y < raw_grid.size() else ""
		for x in range(width):
			var ch := line.substr(x, 1) if x < line.length() else TILE_FLOOR
			row.append(ch)
		grid.append(row)

	var r: Dictionary = level_data.get("robot", {"x": 0, "y": 0, "dir": 1})
	robot_pos = Vector2i(int(r.get("x", 0)), int(r.get("y", 0)))
	robot_dir = posmod(int(r.get("dir", 1)), 4)

	collectibles = []
	var raw_collectibles: Array = level_data.get("collectibles", [])
	for i in range(raw_collectibles.size()):
		var c: Dictionary = raw_collectibles[i]
		collectibles.append({
			"id": i,
			"pos": Vector2i(int(c["x"]), int(c["y"])),
			"collected": false
		})

	crates = []
	var raw_crates: Array = level_data.get("crates", [])
	for i in range(raw_crates.size()):
		var cr: Dictionary = raw_crates[i]
		crates.append({
			"id": int(cr.get("id", i)),
			"pos": Vector2i(int(cr["x"]), int(cr["y"])),
			"filled_pit": false
		})

	switches = []
	var raw_switches: Array = level_data.get("switches", [])
	for sw in raw_switches:
		var targets: Array = []
		for t in sw.get("targets", []):
			targets.append(Vector2i(int(t["x"]), int(t["y"])))
		switches.append({
			"id": str(sw["id"]),
			"pos": Vector2i(int(sw["x"]), int(sw["y"])),
			"active": bool(sw.get("active", false)),
			"targets": targets
		})

	gates = []
	var raw_gates: Array = level_data.get("gates", [])
	for g in raw_gates:
		gates.append({
			"pos": Vector2i(int(g["x"]), int(g["y"])),
			"open": bool(g.get("open", false)),
			"switch_id": str(g.get("switch_id", ""))
		})


static func expand_program(cards: Array) -> Array:
	# Returns Array[{"cmd": String, "card_index": int}]
	var result: Array = []
	var stack: Array = []
	var i := 0
	# Parse into nested AST then flatten with original card_index preserved.
	var root_block := _parse_block(cards, 0, false)
	var nodes: Array = root_block["nodes"]
	_flatten_nodes(nodes, result)
	return result


static func _parse_block(cards: Array, start_idx: int, stop_on_end: bool) -> Dictionary:
	var nodes: Array = []
	var i := start_idx
	while i < cards.size():
		var cmd := str(cards[i])
		if cmd == "LOOP_END":
			if stop_on_end:
				return {"nodes": nodes, "next_idx": i + 1}
			# Ignore stray closing bracket
			i += 1
			continue
		if cmd == "LOOP_2" or cmd == "LOOP_3" or cmd == "LOOP_4":
			var times := 2
			if cmd == "LOOP_3":
				times = 3
			elif cmd == "LOOP_4":
				times = 4
			var sub := _parse_block(cards, i + 1, true)
			nodes.append({
				"type": "loop",
				"times": times,
				"card_index": i,
				"children": sub["nodes"]
			})
			i = int(sub["next_idx"])
			continue
		nodes.append({
			"type": "cmd",
			"cmd": cmd,
			"card_index": i
		})
		i += 1
	return {"nodes": nodes, "next_idx": i}


static func _flatten_nodes(nodes: Array, out: Array) -> void:
	for n in nodes:
		if str(n["type"]) == "loop":
			var times := int(n["times"])
			var children: Array = n["children"]
			if children.is_empty():
				continue
			for _r in range(times):
				_flatten_nodes(children, out)
		else:
			out.append({
				"cmd": str(n["cmd"]),
				"card_index": int(n["card_index"])
			})


func in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < width and pos.y >= 0 and pos.y < height


func get_tile(pos: Vector2i) -> String:
	if not in_bounds(pos):
		return TILE_WALL
	return str(grid[pos.y][pos.x])


func get_gate_at(pos: Vector2i) -> Dictionary:
	for g in gates:
		if g["pos"] == pos:
			return g
	return {}


func is_gate_closed(pos: Vector2i) -> bool:
	var g := get_gate_at(pos)
	if g.is_empty():
		return false
	return not bool(g["open"])


func get_crate_at(pos: Vector2i) -> Dictionary:
	for cr in crates:
		if not bool(cr["filled_pit"]) and cr["pos"] == pos:
			return cr
	return {}


func get_switch_at(pos: Vector2i) -> Dictionary:
	for sw in switches:
		if sw["pos"] == pos:
			return sw
	return {}


func is_blocking_solid(pos: Vector2i) -> bool:
	if not in_bounds(pos):
		return true
	var t := get_tile(pos)
	if t == TILE_WALL:
		return true
	if is_gate_closed(pos):
		return true
	if not get_crate_at(pos).is_empty():
		return true
	return false


func is_on_goal() -> bool:
	return get_tile(robot_pos) == TILE_GOAL


func get_collected_count() -> int:
	var count := 0
	for c in collectibles:
		if bool(c["collected"]):
			count += 1
	return count


func get_total_collectibles() -> int:
	return collectibles.size()


func compute_stars(card_count: int) -> int:
	if not is_on_goal():
		return 0
	var stars := 1
	if get_collected_count() >= get_total_collectibles():
		stars = 2
		if card_count <= optimal_cards:
			stars = 3
	return stars


func _collect_at_robot() -> int:
	for c in collectibles:
		if not bool(c["collected"]) and c["pos"] == robot_pos:
			c["collected"] = true
			return int(c["id"])
	return -1


func _toggle_switch(sw: Dictionary) -> Array:
	var new_active := not bool(sw["active"])
	sw["active"] = new_active
	var changed_gates: Array = []
	var targets: Array = sw["targets"]
	for g in gates:
		var matches_id := str(g["switch_id"]) != "" and str(g["switch_id"]) == str(sw["id"])
		var matches_pos := targets.has(g["pos"])
		if matches_id or matches_pos:
			g["open"] = not bool(g["open"])
			changed_gates.append({
				"pos": g["pos"],
				"open": bool(g["open"])
			})
	return changed_gates


func execute_step(cmd: String, card_index: int, total_cards: int) -> Dictionary:
	var ev := {
		"ok": true,
		"win": false,
		"cmd": cmd,
		"card_index": card_index,
		"action": "",
		"from_pos": robot_pos,
		"to_pos": robot_pos,
		"from_dir": robot_dir,
		"to_dir": robot_dir,
		"collected_id": -1,
		"crate_id": -1,
		"crate_from": Vector2i.ZERO,
		"crate_to": Vector2i.ZERO,
		"filled_pit": false,
		"switch_id": "",
		"switch_active": false,
		"changed_gates": [],
		"error": "",
		"stars": 0
	}

	match cmd:
		"LEFT":
			robot_dir = posmod(robot_dir - 1, 4)
			ev["action"] = "turn"
			ev["to_dir"] = robot_dir

		"RIGHT":
			robot_dir = posmod(robot_dir + 1, 4)
			ev["action"] = "turn"
			ev["to_dir"] = robot_dir

		"FORWARD":
			var target := robot_pos + DIR_VECS[robot_dir]
			if is_blocking_solid(target):
				ev["ok"] = false
				ev["action"] = "bump"
				ev["to_pos"] = target
				if is_gate_closed(target):
					ev["error"] = "Cổng laser đang đóng! Tìm công tắc để mở nhé."
				elif not get_crate_at(target).is_empty():
					ev["error"] = "Có thùng gỗ cản đường! Thử thẻ Đẩy / Bấm nhé."
				else:
					ev["error"] = "Ối! Đụng tường rồi, thử xoay hướng khác nhé."
				return ev
			var t := get_tile(target)
			robot_pos = target
			ev["to_pos"] = target
			if t == TILE_PIT:
				ev["ok"] = false
				ev["action"] = "fall_pit"
				ev["error"] = "Ôi! Robot rơi xuống hố nước! Hãy dùng thẻ Nhảy hoặc đẩy thùng lấp hố nhé."
				return ev
			ev["action"] = "move"
			ev["collected_id"] = _collect_at_robot()

		"JUMP":
			var mid := robot_pos + DIR_VECS[robot_dir]
			var land := robot_pos + DIR_VECS[robot_dir] * 2
			if is_blocking_solid(mid):
				ev["ok"] = false
				ev["action"] = "bump"
				ev["to_pos"] = mid
				ev["error"] = "Không nhảy qua tường, cổng đóng hay thùng gỗ được đâu!"
				return ev
			if is_blocking_solid(land):
				ev["ok"] = false
				ev["action"] = "bump"
				ev["to_pos"] = land
				ev["error"] = "Ô tiếp đất bị chặn rồi! Kiểm tra lại vị trí nhé."
				return ev
			var lt := get_tile(land)
			robot_pos = land
			ev["to_pos"] = land
			if lt == TILE_PIT:
				ev["ok"] = false
				ev["action"] = "fall_pit"
				ev["error"] = "Ôi! Robot nhảy trúng hố nước rồi!"
				return ev
			ev["action"] = "jump"
			ev["collected_id"] = _collect_at_robot()

		"INTERACT":
			var front := robot_pos + DIR_VECS[robot_dir]
			var cr := get_crate_at(front)
			if not cr.is_empty():
				var dest := front + DIR_VECS[robot_dir]
				if is_blocking_solid(dest):
					ev["ok"] = false
					ev["action"] = "bump"
					ev["to_pos"] = front
					ev["error"] = "Thùng gỗ bị chặn, không đẩy tiếp được!"
					return ev
				var dt := get_tile(dest)
				ev["crate_id"] = int(cr["id"])
				ev["crate_from"] = front
				ev["crate_to"] = dest
				if dt == TILE_PIT:
					cr["pos"] = dest
					cr["filled_pit"] = true
					grid[dest.y][dest.x] = TILE_BRIDGE
					ev["action"] = "fill_pit"
					ev["filled_pit"] = true
				else:
					cr["pos"] = dest
					ev["action"] = "push_crate"
					var sw_under := get_switch_at(dest)
					if not sw_under.is_empty():
						ev["switch_id"] = str(sw_under["id"])
						ev["changed_gates"] = _toggle_switch(sw_under)
						ev["switch_active"] = bool(sw_under["active"])
			else:
				var sw := get_switch_at(robot_pos)
				if sw.is_empty():
					sw = get_switch_at(front)
				if not sw.is_empty():
					ev["action"] = "toggle_switch"
					ev["switch_id"] = str(sw["id"])
					ev["changed_gates"] = _toggle_switch(sw)
					ev["switch_active"] = bool(sw["active"])
				else:
					ev["ok"] = false
					ev["action"] = "bump"
					ev["to_pos"] = front
					ev["error"] = "Không có thùng gỗ hay công tắc ở đây để tương tác!"
					return ev

	if is_on_goal():
		ev["win"] = true
		ev["stars"] = compute_stars(total_cards)

	return ev
