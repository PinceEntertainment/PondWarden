extends Node2D
## La carte : grille de cases, étang, constructions et arrivée des pêcheurs.
##
## Le terrain est dessiné case par case dans _draw(). Les poissons, les
## constructions et les pêcheurs sont dessinés par des nœuds enfants.

const TILE := 16
const W := 40
const H := 23

enum T { GRASS, WATER, PATH, TREE }

const FisherScene := preload("res://scripts/fisher.gd")
const FishLayer := preload("res://scripts/fish_layer.gd")
const BuildLayer := preload("res://scripts/build_layer.gd")
const Hud := preload("res://scripts/hud.gd")

var tiles: PackedInt32Array
var variants: PackedInt32Array        # variante d'herbe pour chaque case
var objects: Dictionary = {}          # Vector2i -> "ponton" | "plant" | "aerator"
var accueil_rect := Rect2i(3, 15, 3, 2)
var accueil_door := Vector2i(4, 17)
var entrance := Vector2i(4, 22)

var tool: String = "observe"
var hover_cell := Vector2i(-1, -1)
var arrival_acc := 0.0

var astar := AStarGrid2D.new()
var fish_layer: Node2D
var build_layer: Node2D
var fisher_root: Node2D
var overlay: Node2D
var hud: CanvasLayer

var tex := {}


func _ready() -> void:
	randomize()
	for n in ["grass_0", "grass_1", "grass_2", "bank", "path", "water", "water_shallow", "tree",
			"ponton", "accueil", "plant", "aerator"]:
		tex[n] = load("res://assets/sprites/%s.png" % n)

	_generate_map()

	fish_layer = FishLayer.new()
	fish_layer.main = self
	add_child(fish_layer)
	build_layer = BuildLayer.new()
	build_layer.main = self
	add_child(build_layer)
	fisher_root = Node2D.new()
	fisher_root.y_sort_enabled = true
	add_child(fisher_root)
	overlay = Node2D.new()
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)

	hud = Hud.new()
	hud.main = self
	add_child(hud)

	Game.day_ended.connect(_on_day_ended)
	Game.day_started.connect(_on_day_started)
	_refresh_world()


# ------------------------------------------------------------------ carte
func idx(c: Vector2i) -> int:
	return c.y * W + c.x


func in_map(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H


func tile(c: Vector2i) -> int:
	if not in_map(c):
		return T.TREE
	return tiles[idx(c)]


func set_tile(c: Vector2i, t: int) -> void:
	tiles[idx(c)] = t


func is_water(c: Vector2i) -> bool:
	return tile(c) == T.WATER


func is_land(c: Vector2i) -> bool:
	return in_map(c) and tile(c) != T.WATER


func in_accueil(c: Vector2i) -> bool:
	return accueil_rect.has_point(c)


const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


## Une case de terre est une « berge » si elle touche l'eau (haut, bas, gauche, droite).
func is_bank(c: Vector2i) -> bool:
	if not is_land(c):
		return false
	for d in DIRS:
		if is_water(c + d):
			return true
	return false


## Direction de l'eau vue depuis une case de berge (pour orienter un ponton).
func water_dir(c: Vector2i) -> Vector2i:
	for d in DIRS:
		if is_water(c + d):
			return d
	return Vector2i(0, -1)


func cell_center(c: Vector2i) -> Vector2:
	return Vector2(c * TILE) + Vector2(TILE, TILE) * 0.5


func _generate_map() -> void:
	tiles.resize(W * H)
	variants.resize(W * H)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			var t := T.GRASS
			# Bordure d'arbres (en haut, sous la barre de ressources, et sur les côtés)
			if y <= 1 or x <= 0 or x >= W - 1:
				t = T.TREE
			elif (y <= 2 or x <= 1 or x >= W - 2) and rng.randf() < 0.6:
				t = T.TREE
			set_tile(c, t)
			variants[idx(c)] = rng.randi_range(0, 2) if rng.randf() < 0.35 else 0
	# Quelques arbres isolés
	for p in [Vector2i(8, 5), Vector2i(31, 6), Vector2i(33, 15), Vector2i(10, 12), Vector2i(27, 17)]:
		set_tile(p, T.TREE)
	# Petit étang ovale au centre
	var center := Vector2(20.0, 10.0)
	for y in H:
		for x in W:
			var d := Vector2((x - center.x) / 5.2, (y - center.y) / 3.3)
			if d.length() <= 1.0:
				set_tile(Vector2i(x, y), T.WATER)
	# Chemin depuis l'entrée (en bas) jusqu'à l'accueil
	for y in range(accueil_door.y, H):
		set_tile(Vector2i(entrance.x, y), T.PATH)
	for x in range(entrance.x, 14):
		set_tile(Vector2i(x, accueil_door.y), T.PATH)
	for r in accueil_rect.size.y:
		for q in accueil_rect.size.x:
			set_tile(accueil_rect.position + Vector2i(q, r), T.GRASS)
	# Deux pontons de départ
	for c in [Vector2i(20, 14), Vector2i(14, 10)]:
		if is_bank(c):
			objects[c] = "ponton"


## Recalcule tout ce qui dépend de la carte après une modification.
func _refresh_world() -> void:
	astar.region = Rect2i(0, 0, W, H)
	astar.cell_size = Vector2(TILE, TILE)
	astar.offset = Vector2(TILE, TILE) * 0.5
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			var solid := tile(c) == T.WATER or tile(c) == T.TREE or in_accueil(c)
			astar.set_point_solid(c, solid)
			# Les chemins coûtent moins cher : les pêcheurs les préfèrent
			astar.set_point_weight_scale(c, 0.5 if tile(c) == T.PATH else 1.0)

	var water := 0
	var n_plants := 0
	var n_aer := 0
	var n_pontons := 0
	for t in tiles:
		if t == T.WATER:
			water += 1
	for c in objects:
		match objects[c]:
			"plant": n_plants += 1
			"aerator": n_aer += 1
			"ponton": n_pontons += 1
	Game.water_tiles = water
	Game.plants = n_plants
	Game.aerators = n_aer
	Game.pontons = n_pontons
	Game.stats_changed.emit()
	queue_redraw()
	build_layer.queue_redraw()
	fish_layer.on_map_changed()


func find_path(from: Vector2i, to: Vector2i) -> PackedVector2Array:
	if not in_map(from) or not in_map(to):
		return PackedVector2Array()
	return astar.get_point_path(from, to)


# ------------------------------------------------------------------ dessin du terrain
func _draw() -> void:
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			var pos := Vector2(c * TILE)
			match tile(c):
				T.WATER:
					var edge := false
					for d in DIRS:
						if is_land(c + d):
							edge = true
					draw_texture(tex.water_shallow if edge else tex.water, pos)
				T.PATH:
					draw_texture(tex.path, pos)
				_:
					if is_bank(c):
						draw_texture(tex.bank, pos)
					else:
						draw_texture(tex["grass_%d" % variants[idx(c)]], pos)


# ------------------------------------------------------------------ outils
## Renvoie "" si l'action est possible, sinon la raison du refus.
func check_tool(c: Vector2i) -> String:
	if not in_map(c):
		return "Hors de la carte"
	var cost: int = Game.COSTS.get(tool, 0)
	var reason := ""
	match tool:
		"observe":
			return ""
		"dig":
			if tile(c) != T.GRASS or in_accueil(c) or objects.has(c):
				reason = "Creuse sur de l'herbe libre"
			elif not is_bank(c):
				reason = "L'étang s'agrandit à partir de la berge"
			elif c.y >= H - 2 or c.y <= 2 or c.x <= 1 or c.x >= W - 2:
				reason = "Trop près du bord"
		"fill":
			if not is_water(c):
				reason = "Remblaie une case d'eau"
			elif objects.has(c):
				reason = "Retire d'abord ce qui est posé dessus"
			elif Game.water_tiles <= 6:
				reason = "L'étang ne peut pas être plus petit"
			else:
				for d in DIRS:
					if objects.get(c + d, "") == "ponton":
						reason = "Un ponton donne sur cette case"
		"ponton":
			if tile(c) != T.GRASS or in_accueil(c) or objects.has(c):
				reason = "Pose le ponton sur une berge libre"
			elif not is_bank(c):
				reason = "Un ponton se pose sur la berge"
		"plant", "aerator":
			if not is_water(c) or objects.has(c):
				reason = "Se pose dans l'eau, sur une case libre"
		"demolish":
			if not objects.has(c):
				reason = "Rien à démolir ici"
	if reason == "" and cost > 0 and not Game.can_afford(cost):
		reason = "Pas assez d'argent"
	return reason


func apply_tool(c: Vector2i) -> void:
	if tool == "observe":
		return
	var reason := check_tool(c)
	if reason != "":
		Game.notify.emit(reason, Color(1, 0.6, 0.5))
		return
	var cost: int = Game.COSTS.get(tool, 0)
	match tool:
		"dig":
			set_tile(c, T.WATER)
		"fill":
			set_tile(c, T.GRASS)
		"ponton", "plant", "aerator":
			objects[c] = tool
		"demolish":
			var what: String = objects[c]
			objects.erase(c)
			var refund: int = Game.COSTS[what] / 2
			Game.earn(refund, "refund")
			float_text(cell_center(c), "+%d €" % refund, Color(0.6, 1, 0.6))
			for f in fisher_root.get_children():
				if f.spot == c:
					f.leave()
	if cost > 0:
		Game.spend(cost, "build")
		float_text(cell_center(c), "-%d €" % cost, Color(1, 0.7, 0.5))
	_refresh_world()


func set_tool(t: String) -> void:
	tool = t
	overlay.queue_redraw()
	hud.update_tool_hint()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var c := Vector2i((get_global_mouse_position() / TILE).floor())
		if c != hover_cell:
			hover_cell = c
			overlay.queue_redraw()
			hud.update_tool_hint()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			apply_tool(Vector2i((get_global_mouse_position() / TILE).floor()))
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			set_tool("observe")
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				Game.set_speed(1 if Game.speed == 0 else 0)
			KEY_1:
				Game.set_speed(1)
			KEY_2:
				Game.set_speed(2)
			KEY_3:
				Game.set_speed(4)
			KEY_ESCAPE:
				set_tool("observe")


func _draw_overlay() -> void:
	if tool == "observe" or not in_map(hover_cell):
		return
	var ok := check_tool(hover_cell) == ""
	var col := Color(0.4, 1, 0.5, 0.35) if ok else Color(1, 0.35, 0.3, 0.35)
	var r := Rect2(Vector2(hover_cell * TILE), Vector2(TILE, TILE))
	overlay.draw_rect(r, col)
	overlay.draw_rect(r, Color(col, 0.9), false, 1.0)


func float_text(pos: Vector2, text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 9)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.15))
	l.add_theme_constant_override("outline_size", 3)
	l.position = pos - Vector2(12, 14)
	l.z_index = 20
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y - 14, 1.2)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.2).set_delay(0.5)
	tw.tween_callback(l.queue_free)


# ------------------------------------------------------------------ pêcheurs
func _process(delta: float) -> void:
	var gd := Game.game_delta(delta)
	if gd <= 0.0:
		return
	if Game.hour < Game.LAST_ARRIVAL_HOUR:
		arrival_acc += Game.arrival_rate() * gd / Game.SECONDS_PER_HOUR
		while arrival_acc >= 1.0:
			arrival_acc -= 1.0
			if randf() < 1.0:
				_spawn_fisher()
	Game.fishers_present = fisher_root.get_child_count()


func free_pontons() -> Array:
	var taken := {}
	for f in fisher_root.get_children():
		taken[f.spot] = true
	var free: Array = []
	for c in objects:
		if objects[c] == "ponton" and not taken.has(c):
			free.append(c)
	return free


func _spawn_fisher() -> void:
	var free := free_pontons()
	free.shuffle()
	var spot := Vector2i(-1, -1)
	for c in free:
		if not find_path(accueil_door, c).is_empty():
			spot = c
			break
	if spot.x < 0:
		Game.report.lost = Game.report.get("lost", 0) + 1
		return
	var f: Node2D = FisherScene.new()
	f.main = self
	f.spot = spot
	fisher_root.add_child(f)
	f.start()


func _on_day_ended(_report: Dictionary) -> void:
	for f in fisher_root.get_children():
		f.queue_free()
	arrival_acc = 0.0
	hud.show_report(_report)


func _on_day_started() -> void:
	fish_layer.on_map_changed()
