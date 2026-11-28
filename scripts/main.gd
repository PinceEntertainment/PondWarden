extends Node2D
## La carte : grille de cases, étang, constructions et arrivée des pêcheurs.
##
## Le terrain est dessiné case par case dans _draw(). La vie de l'étang
## (remous, bulles), les constructions et les pêcheurs sont dessinés par des
## nœuds enfants.

const TILE := 8          # taille d'une case en pixels
const W := 80            # largeur de la carte, en cases
const H := 46            # hauteur de la carte, en cases

enum T { GRASS, WATER, PATH, TREE }

const FisherScene := preload("res://scripts/fisher.gd")
const WaterLife := preload("res://scripts/water_life.gd")
const BuildLayer := preload("res://scripts/build_layer.gd")
const Hud := preload("res://scripts/hud.gd")

var tiles: PackedInt32Array
var variants: PackedInt32Array        # variante d'herbe pour chaque case
var objects: Dictionary = {}          # Vector2i -> "ponton" | "plant" | "aerator"
var trees: Array = []                 # coin haut-gauche de chaque arbre (2 x 2 cases)
var accueil_rect := Rect2i(6, 30, 6, 4)
var accueil_door := Vector2i(9, 34)
var entrance := Vector2i(9, H - 1)

var tool: String = "observe"
var hover_cell := Vector2i(-1, -1)
var arrival_acc := 0.0

var astar := AStarGrid2D.new()
var water_life: Node2D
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

	water_life = WaterLife.new()
	water_life.main = self
	add_child(water_life)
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


const DIRS8 := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]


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
			set_tile(c, T.GRASS)
			variants[idx(c)] = rng.randi_range(0, 2) if rng.randf() < 0.35 else 0
	# Petit étang aux bords irréguliers, au centre
	var center := Vector2(40.0, 19.0)
	for y in H:
		for x in W:
			var v := Vector2((x + 0.5 - center.x) / 11.0, (y + 0.5 - center.y) / 6.5)
			var ang := v.angle()
			var radius := 1.0 + 0.10 * sin(ang * 3.0 + 1.0) + 0.06 * sin(ang * 5.0 + 2.0)
			if v.length() <= radius:
				set_tile(Vector2i(x, y), T.WATER)
	# Chemin depuis l'entrée (en bas) jusqu'à l'accueil, puis vers l'étang
	for y in range(accueil_door.y, H):
		set_tile(Vector2i(entrance.x, y), T.PATH)
	for x in range(entrance.x, 30):
		set_tile(Vector2i(x, accueil_door.y), T.PATH)
	# Arbres (2 x 2 cases) : bordure de la carte et quelques arbres isolés
	for ay in range(2, H - 1, 2):
		for ax in range(0, W - 1, 2):
			var border := ay <= 5 or ax <= 3 or ax >= W - 5 or ay >= H - 4
			if border and rng.randf() < 0.9:
				_try_add_tree(Vector2i(ax, ay))
			elif not border and rng.randf() < 0.025:
				_try_add_tree(Vector2i(ax + rng.randi_range(0, 1), ay + rng.randi_range(0, 1)))
	# Deux pontons de départ : au sud et à l'ouest de l'étang
	for start in [[Vector2i(40, 19), Vector2i(0, 1)], [Vector2i(40, 19), Vector2i(-1, 0)]]:
		var c: Vector2i = start[0]
		while is_water(c):
			c += start[1]
		if is_bank(c):
			objects[c] = "ponton"


## Ajoute un arbre si les 4 cases sont de l'herbe libre, loin de l'eau et de l'accueil.
func _try_add_tree(a: Vector2i) -> void:
	var zone := Rect2i(a - Vector2i(1, 1), Vector2i(4, 4))
	for y in range(zone.position.y, zone.end.y):
		for x in range(zone.position.x, zone.end.x):
			var c := Vector2i(x, y)
			if in_map(c) and (tile(c) == T.WATER or tile(c) == T.PATH or in_accueil(c)):
				return
	if accueil_rect.grow(2).intersects(Rect2i(a, Vector2i(2, 2))):
		return
	for dy in 2:
		for dx in 2:
			var c := a + Vector2i(dx, dy)
			if not in_map(c) or tile(c) != T.GRASS:
				return
	for dy in 2:
		for dx in 2:
			set_tile(a + Vector2i(dx, dy), T.TREE)
	trees.append(a)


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
	water_life.on_map_changed()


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
					for d in DIRS8:
						if in_map(c + d) and is_land(c + d):
							edge = true
					draw_texture(tex.water_shallow if edge else tex.water, pos)
				T.PATH:
					draw_texture(tex.path, pos)
				_:
					if _near_water(c):
						draw_texture(tex.bank, pos)
					else:
						draw_texture(tex["grass_%d" % variants[idx(c)]], pos)


## Pour le dessin : une case de terre qui touche l'eau, même en diagonale.
func _near_water(c: Vector2i) -> bool:
	for d in DIRS8:
		if is_water(c + d):
			return true
	return false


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
			elif c.y >= H - 4 or c.y <= 4 or c.x <= 3 or c.x >= W - 4:
				reason = "Trop près du bord"
		"fill":
			if not is_water(c):
				reason = "Remblaie une case d'eau"
			elif objects.has(c):
				reason = "Retire d'abord ce qui est posé dessus"
			elif Game.water_tiles <= 24:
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
	water_life.on_map_changed()
