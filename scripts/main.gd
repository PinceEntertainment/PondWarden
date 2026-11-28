extends Node2D
## La carte : grille de cases, étang, constructions et arrivée des pêcheurs.
##
## Le terrain est peint dans une image (une case = 4 x 4 pixels), mise à jour
## seulement autour des cases modifiées. La vie de l'étang (remous, bulles),
## les constructions et les pêcheurs sont dessinés par des nœuds enfants.

const TILE := 4          # taille d'une case en pixels
const W := 160           # largeur de la carte, en cases
const H := 92            # hauteur de la carte, en cases
const TREE_SIZE := 6     # un arbre occupe 6 x 6 cases
const BUSH_SIZE := 3     # un buisson occupe 3 x 3 cases
const DIST_MAX := 8
const PONTON_SPACING := 4  # distance minimale entre deux pontons, en cases

enum T { GRASS, WATER, PATH, TREE }

const FisherScene := preload("res://scripts/fisher.gd")
const WaterLife := preload("res://scripts/water_life.gd")
const BuildLayer := preload("res://scripts/build_layer.gd")
const Hud := preload("res://scripts/hud.gd")
const Look := preload("res://scripts/look.gd")

## Quand viennent les habitués : probabilité de venir dans la journée,
## heure d'arrivée (min, max) et durée de pêche en heures (min, max).
const REGULAR_SCHEDULE := {
	"papi": {"chance": 0.8, "hour": [6.0, 7.5], "stay": [3.0, 4.0]},
	"carpiste": {"chance": 0.35, "hour": [15.0, 17.0], "stay": [10.0, 10.0]},
	"braconnier": {"chance": 0.15, "hour": [6.0, 17.0], "stay": [2.0, 4.0]},
	"competitrice": {"chance": 0.3, "hour": [8.0, 10.0], "stay": [5.0, 7.0]},
	"enfant": {"chance": 0.35, "hour": [13.0, 15.0], "stay": [1.5, 2.5]},
}

## Taille au sol de chaque construction, en cases (le coin haut-gauche est l'ancre).
const FOOTPRINT := {"ponton": Vector2i(1, 1), "plant": Vector2i(2, 2), "aerator": Vector2i(2, 2),
	"bench": Vector2i(3, 1), "bin": Vector2i(2, 2), "boutique": Vector2i(4, 4), "buvette": Vector2i(6, 4)}
## Constructions posées sur la terre ferme (elles bloquent le passage).
const LAND_BUILDINGS := ["bench", "bin", "boutique", "buvette"]
## Constructions qu'on peut tourner avec R (le ponton s'oriente tout seul vers l'eau).
const ROTATABLE := ["bench", "bin", "boutique", "buvette", "plant", "aerator"]
const GuardScene := preload("res://scripts/guard.gd")

var tiles: PackedInt32Array
var variants: PackedInt32Array        # variante d'herbe pour chaque case
var objects: Dictionary = {}          # ancre (Vector2i) -> "ponton" | "plant" | "aerator"
var camera: Camera2D
var panning := false                  # clic molette maintenu : on fait glisser la vue
const ZOOM_MIN := 1.0                 # vue d'ensemble (toute la carte)
const ZOOM_MAX := 2.5
var rots: Dictionary = {}             # ancre -> rotation (0 à 3, quarts de tour)
var place_rot := 0                    # rotation choisie pour la prochaine construction (touche R)
var occ: Dictionary = {}              # case occupée (Vector2i) -> ancre de la construction
var trees: Array = []                 # coin haut-gauche de chaque arbre
var bushes: Array = []                # coin haut-gauche de chaque buisson (3 x 3 cases)
var reeds: Array = []                 # touffes de roseaux : {"c": case, "v": variante}
var dist: PackedInt32Array            # distance à la rive (en cases), voir _compute_dist()
var accueil_rect := Rect2i(10, 58, 12, 8)
var accueil_door := Vector2i(16, 66)
var entrance := Vector2i(16, H - 1)

var tool: String = "observe"
var hover_cell := Vector2i(-1, -1)
var water_life_dirty := false
var last_paint_cell := Vector2i(-1, -1)
var painting := false                 # bouton gauche maintenu (creuser / remblayer en glissant)
var arrival_acc := 0.0
var regular_plan: Array = []          # habitués attendus aujourd'hui : {id, hour, stay}
var guard: Node2D = null

var astar := AStarGrid2D.new()
var water_life: Node2D
var build_layer: Node2D
var fisher_root: Node2D
var overlay: Node2D
var hud: CanvasLayer
var tint: CanvasModulate
var selected_fisher: Node2D = null

## Teinte de l'ambiance selon l'heure : aube fraîche, journée douce, soirée dorée puis crépuscule.
const TINT_KEYS := [[6.0, Color(0.70, 0.68, 0.80)], [8.0, Color(0.84, 0.84, 0.86)],
	[13.0, Color(0.90, 0.90, 0.88)], [17.5, Color(0.88, 0.82, 0.74)], [20.0, Color(0.70, 0.60, 0.64)],
	[22.0, Color(0.46, 0.45, 0.60)]]

var tex := {}
var src_img := {}                     # images sources du terrain (8 x 8)
var clean_water := {}                 # images d'eau d'origine, avant d'être troublées
var murk_level := -1                  # trouble de l'eau actuellement peint (0 à 10)
var trash: Array = []                 # déchets : {p: position en pixels, k: sorte (0 à 3)}
var terrain_img: Image
var terrain_tex: ImageTexture


func _ready() -> void:
	randomize()
	for n in ["grass_0", "grass_1", "grass_2", "grass_lush", "bank", "path", "water", "water_shallow",
			"water_deep", "tree", "bush", "reeds_0", "reeds_1", "ponton", "accueil", "plant", "aerator",
			"bench", "bin", "boutique", "buvette"]:
		tex[n] = load("res://assets/sprites/%s.png" % n)
	for n in ["grass_0", "grass_1", "grass_2", "grass_lush", "bank", "path", "water", "water_shallow",
			"water_deep"]:
		var img: Image = tex[n].get_image()
		img.convert(Image.FORMAT_RGBA8)
		src_img[n] = img
		if n.begins_with("water"):
			clean_water[n] = img.duplicate()

	_generate_map()
	_update_murk()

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

	# Ambiance : une teinte qui suit l'heure et un léger assombrissement des bords
	tint = CanvasModulate.new()
	add_child(tint)
	# Caméra : molette = zoom vers la souris, clic molette ou flèches = se déplacer
	camera = Camera2D.new()
	camera.position = Vector2(W * TILE, H * TILE) / 2.0
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = W * TILE
	camera.limit_bottom = H * TILE
	add_child(camera)
	camera.make_current()
	var vignette := Sprite2D.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.set_color(1, Color(0.02, 0.04, 0.03, 0.55))
	grad.add_point(0.55, Color(0, 0, 0, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 0.5)
	gt.width = 160
	gt.height = 92
	vignette.texture = gt
	vignette.centered = false
	vignette.scale = Vector2(W * TILE / 160.0, H * TILE / 92.0)
	vignette.z_index = 25
	add_child(vignette)

	hud = Hud.new()
	hud.main = self
	add_child(hud)

	Game.day_ended.connect(_on_day_ended)
	Game.day_started.connect(_on_day_started)

	_setup_astar()
	terrain_img = Image.create(W * TILE, H * TILE, false, Image.FORMAT_RGBA8)
	_repaint(Rect2i(0, 0, W, H))
	terrain_tex = ImageTexture.create_from_image(terrain_img)
	_refresh_world()
	Game.init_pond()
	_plan_regulars()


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
## On choisit le côté qui a le plus d'eau devant lui.
func water_dir(c: Vector2i) -> Vector2i:
	var best := Vector2i(0, -1)
	var best_n := -1
	for d in DIRS:
		var n := 0
		for k in range(1, 6):
			if is_water(c + d * k):
				n += 1
		if n > best_n:
			best_n = n
			best = d
	return best


func cell_center(c: Vector2i) -> Vector2:
	return Vector2(c * TILE) + Vector2(TILE, TILE) * 0.5


## Construction présente sur une case (renvoie son ancre, ou (-1, -1)).
func object_at(c: Vector2i) -> Vector2i:
	return occ.get(c, Vector2i(-1, -1))


func _generate_map() -> void:
	tiles.resize(W * H)
	variants.resize(W * H)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var flowers := FastNoiseLite.new()
	flowers.seed = 3
	flowers.frequency = 0.08
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			set_tile(c, T.GRASS)
			# Les fleurs poussent par taches, pas au hasard partout
			var v := 0
			if flowers.get_noise_2d(x, y) > 0.35 and rng.randf() < 0.45:
				v = 2
			elif rng.randf() < 0.25:
				v = 1
			variants[idx(c)] = v
	# L'étang : grand, aux bords irréguliers, au centre de l'écran
	var center := Vector2(82.0, 40.0)
	for y in H:
		for x in W:
			# L'étang racheté est petit : on l'agrandira en creusant
			var v := Vector2((x + 0.5 - center.x) / 24.0, (y + 0.5 - center.y) / 14.0)
			var ang := v.angle()
			var radius := 1.0 + 0.09 * sin(ang * 2.0 + 0.6) + 0.06 * sin(ang * 3.0 + 2.0) \
				+ 0.035 * sin(ang * 7.0 + 1.0)
			if v.length() <= radius:
				set_tile(Vector2i(x, y), T.WATER)
	_compute_dist()

	# Sentier (2 cases) qui fait le tour de l'étang, à quelques pas de la berge
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			var d := dist[idx(c)]
			if not is_water(c) and (d == 7 or d == 8) and not accueil_rect.grow(1).has_point(c):
				set_tile(c, T.PATH)
	# Chemin de l'entrée (en bas) à l'accueil, puis de l'accueil au sentier
	for y in range(accueil_door.y, H):
		for dx in 2:
			set_tile(Vector2i(entrance.x + dx, y), T.PATH)
	var x := entrance.x + 2
	while x < W - 1 and tile(Vector2i(x, accueil_door.y)) != T.PATH:
		for dy in 2:
			set_tile(Vector2i(x, accueil_door.y + dy), T.PATH)
		x += 1

	# Bosquets : la forêt borde la carte et forme quelques îlots, jamais collés à l'eau
	var forest := FastNoiseLite.new()
	forest.seed = 11
	forest.frequency = 0.045
	for ay in range(0, H - 2, 3):
		for ax in range(-2, W - 2, 3):
			var edge := minf(minf(ax + 3.0, W - ax - 3.0), minf(ay + 3.0, H - ay - 3.0))
			var score := forest.get_noise_2d(ax, ay) + clampf(1.0 - edge / 14.0, 0.0, 1.0) * 1.2
			var a := Vector2i(ax + rng.randi_range(0, 1), ay + rng.randi_range(0, 1))
			if score > 0.45:
				_try_add_tree(a)
			elif score > 0.2 and rng.randf() < 0.5:
				_try_add_bush(a)            # buissons en lisière des bosquets

	# Roseaux : par groupes, dans l'eau peu profonde
	var reed_noise := FastNoiseLite.new()
	reed_noise.seed = 5
	reed_noise.frequency = 0.12
	for y in H:
		for x2 in W:
			var c := Vector2i(x2, y)
			# L'étang est laissé à l'abandon : les roseaux ont envahi les bords
			if is_water(c) and dist[idx(c)] <= 3 and reed_noise.get_noise_2d(x2, y) > 0.0 \
					and rng.randf() < 0.55:
				reeds.append({"c": c, "v": rng.randi_range(0, 1)})

	# Des déchets un peu partout près de l'eau, laissés par l'ancien propriétaire
	for k in 160:
		var c := Vector2i(rng.randi_range(0, W - 1), rng.randi_range(0, H - 1))
		var d := dist[idx(c)]
		if tile(c) == T.GRASS and d >= 1 and d <= 9 or is_water(c) and d <= 2:
			trash.append({"p": Vector2(c * TILE) + Vector2(rng.randf_range(0, 3), rng.randf_range(0, 3)),
				"k": rng.randi_range(0, 3)})

	# Trois vieux pontons de départ, répartis autour de l'étang
	for dir in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, -1)]:
		var c := Vector2i(center)
		while is_water(c):
			c += dir
		# En diagonale, on peut tomber sur une case qui ne touche l'eau qu'en coin
		if not is_bank(c):
			c -= Vector2i(dir.x, 0)
		if is_bank(c):
			_place(c, "ponton")
			_clear_reeds(c, 6)


## Vrai si la zone (plus une marge) est de l'herbe libre, loin de l'eau, des chemins et de l'accueil.
func _area_free(r: Rect2i, margin: int, water_margin: int) -> bool:
	if accueil_rect.grow(3).intersects(r):
		return false
	for y in range(r.position.y - margin, r.end.y + margin):
		for x in range(r.position.x - margin, r.end.x + margin):
			var c := Vector2i(x, y)
			if in_map(c) and (tile(c) == T.PATH or (tile(c) != T.WATER and dist[idx(c)] <= water_margin)):
				return false
			if in_map(c) and tile(c) == T.WATER:
				return false
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, y)
			if in_map(c) and tile(c) != T.GRASS:
				return false
	return true


func _fill_area(r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if in_map(Vector2i(x, y)):
				set_tile(Vector2i(x, y), T.TREE)


func _try_add_tree(a: Vector2i) -> void:
	var r := Rect2i(a, Vector2i(TREE_SIZE, TREE_SIZE))
	if _area_free(r, 1, 5):
		_fill_area(r)
		trees.append(a)


func _try_add_bush(a: Vector2i) -> void:
	var r := Rect2i(a, Vector2i(BUSH_SIZE, BUSH_SIZE))
	if _area_free(r, 0, 3):
		_fill_area(r)
		bushes.append(a)


func _clear_reeds(c: Vector2i, radius: int) -> void:
	reeds = reeds.filter(func(e): return maxi(absi(e.c.x - c.x), absi(e.c.y - c.y)) > radius)


## Calcule, pour chaque case, la distance (en cases, plafonnée) à la rive :
## pour une case d'eau, la distance à la terre ; pour une case de terre, à l'eau.
## Sert à dessiner les dégradés (eau profonde, peu profonde, sable, herbe grasse).
## `write` : zone à recalculer (toute la carte par défaut). Après un coup de pelle, seules les cases
## proches changent, et on ne parcourt qu'un petit carré autour : c'est ce qui rend le creusage fluide.
func _compute_dist(write := Rect2i()) -> void:
	var full := Rect2i(0, 0, W, H)
	if write.size == Vector2i.ZERO:
		write = full
		dist.resize(W * H)
	write = write.intersection(full)
	# Un chemin de DIST_MAX cases ne sort jamais de cette marge : le résultat dans `write` est exact.
	var e := write.grow(DIST_MAX + 1).intersection(full)
	var ew := e.size.x
	var eh := e.size.y
	var wat := PackedByteArray()
	wat.resize(ew * eh)
	var ld := PackedInt32Array()
	ld.resize(ew * eh)
	ld.fill(DIST_MAX + 1)
	for ly in eh:
		for lx in ew:
			wat[ly * ew + lx] = 1 if tiles[(e.position.y + ly) * W + e.position.x + lx] == T.WATER else 0
	var queue := PackedInt32Array()
	# Cases de bord : un voisin (même hors de la zone) n'est pas du même type
	for ly in eh:
		var y := e.position.y + ly
		for lx in ew:
			var x := e.position.x + lx
			var w := tiles[y * W + x] == T.WATER
			for d in DIRS8:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and ny >= 0 and nx < W and ny < H and (tiles[ny * W + nx] == T.WATER) != w:
					ld[ly * ew + lx] = 1
					queue.append(ly * ew + lx)
					break
	var head := 0
	while head < queue.size():
		var li := queue[head]
		head += 1
		var dc := ld[li]
		if dc >= DIST_MAX:
			continue
		var lx := li % ew
		var ly := li / ew
		var w := wat[li]
		for d in DIRS8:
			var nx: int = lx + d.x
			var ny: int = ly + d.y
			if nx < 0 or ny < 0 or nx >= ew or ny >= eh:
				continue
			var ni := ny * ew + nx
			if wat[ni] == w and ld[ni] > dc + 1:
				ld[ni] = dc + 1
				queue.append(ni)
	for y in range(write.position.y, write.end.y):
		for x in range(write.position.x, write.end.x):
			dist[y * W + x] = ld[(y - e.position.y) * ew + (x - e.position.x)]


## Taille au sol d'une construction tournée de `rot` quarts de tour.
func footprint(what: String, rot: int = 0) -> Vector2i:
	var fp: Vector2i = FOOTPRINT[what]
	return Vector2i(fp.y, fp.x) if rot % 2 == 1 else fp


## Taille au sol d'une construction déjà posée.
func footprint_at(anchor: Vector2i) -> Vector2i:
	return footprint(objects[anchor], rots.get(anchor, 0))


func rotate_placement() -> void:
	if tool not in ROTATABLE:
		return
	place_rot = (place_rot + 1) % 4
	overlay.queue_redraw()
	hud.update_tool_hint()


func _place(anchor: Vector2i, what: String, rot: int = 0) -> void:
	objects[anchor] = what
	if rot != 0:
		rots[anchor] = rot
	var fp: Vector2i = footprint(what, rot)
	for dy in fp.y:
		for dx in fp.x:
			occ[anchor + Vector2i(dx, dy)] = anchor
	if what in LAND_BUILDINGS and astar.region.size.x > 0:
		for dy in fp.y:
			for dx in fp.x:
				_update_astar_cell(anchor + Vector2i(dx, dy))


func _remove(anchor: Vector2i) -> void:
	var what: String = objects[anchor]
	var fp: Vector2i = footprint_at(anchor)
	for dy in fp.y:
		for dx in fp.x:
			occ.erase(anchor + Vector2i(dx, dy))
	objects.erase(anchor)
	rots.erase(anchor)
	if what in LAND_BUILDINGS:
		for dy in fp.y:
			for dx in fp.x:
				_update_astar_cell(anchor + Vector2i(dx, dy))


## Y a-t-il un banc à moins de `radius` cases ?
func bench_near(c: Vector2i, radius: int) -> bool:
	for a in objects:
		if objects[a] == "bench" and maxi(absi(a.x - c.x), absi(a.y - c.y)) <= radius:
			return true
	return false


func _setup_astar() -> void:
	astar.region = Rect2i(0, 0, W, H)
	astar.cell_size = Vector2(TILE, TILE)
	astar.offset = Vector2(TILE, TILE) * 0.5
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in H:
		for x in W:
			_update_astar_cell(Vector2i(x, y))


func _update_astar_cell(c: Vector2i) -> void:
	var solid := tile(c) == T.WATER or tile(c) == T.TREE or in_accueil(c)
	if occ.has(c) and objects[occ[c]] in LAND_BUILDINGS:
		solid = true
	astar.set_point_solid(c, solid)
	# Les chemins coûtent moins cher : les pêcheurs les préfèrent
	astar.set_point_weight_scale(c, 0.5 if tile(c) == T.PATH else 1.0)


## Recalcule les compteurs (eau, plantes...) après une modification.
func _refresh_world() -> void:
	var water := tiles.count(T.WATER)
	var counts := {}
	for k in FOOTPRINT:
		counts[k] = 0
	for a in objects:
		counts[objects[a]] += 1
	Game.water_tiles = water
	Game.plants = counts.plant
	Game.aerators = counts.aerator
	Game.pontons = counts.ponton
	Game.benches = counts.bench
	Game.bins = counts.bin
	Game.has_buvette = counts.buvette > 0
	Game.has_boutique = counts.boutique > 0
	Game.trash_count = trash.size()
	Game.cover = reeds.size()
	Game.stats_changed.emit()
	build_layer.queue_redraw()
	# Les remous sont recalculés une fois le geste fini, pas à chaque case creusée
	water_life_dirty = true


func find_path(from: Vector2i, to: Vector2i) -> PackedVector2Array:
	if not in_map(from) or not in_map(to):
		return PackedVector2Array()
	return astar.get_point_path(from, to)


# ------------------------------------------------------------------ dessin du terrain
func _draw() -> void:
	draw_texture(terrain_tex, Vector2.ZERO)


## Repeint la zone donnée (en cases) dans l'image du terrain.
func _repaint(area: Rect2i) -> void:
	area = area.intersection(Rect2i(0, 0, W, H))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var c := Vector2i(x, y)
			var n := ""
			var d := dist[idx(c)]
			match tile(c):
				T.WATER:
					# eau peu profonde près du bord, puis moyenne, puis profonde au large
					n = "water_shallow" if d <= 2 else ("water" if d <= 4 else "water_deep")
				T.PATH:
					n = "path"
				_:
					# sable sur la berge, puis herbe grasse, puis prairie
					n = "bank" if d <= 2 else ("grass_lush" if d <= 4 else "grass_%d" % variants[idx(c)])
			# Les textures font 8 x 8 : on prend le morceau qui correspond à la position,
			# pour que le motif soit continu d'une case à l'autre.
			var src := Rect2i((x * TILE) % 8, (y * TILE) % 8, TILE, TILE)
			terrain_img.blit_rect(src_img[n], src, Vector2i(x * TILE, y * TILE))


func _terrain_changed(c: Vector2i) -> void:
	_update_astar_cell(c)
	_compute_dist(Rect2i(c - Vector2i(DIST_MAX + 1, DIST_MAX + 1), Vector2i(DIST_MAX * 2 + 3, DIST_MAX * 2 + 3)))
	_clear_reeds(c, 2)
	_repaint(Rect2i(c - Vector2i(DIST_MAX + 1, DIST_MAX + 1), Vector2i(DIST_MAX * 2 + 3, DIST_MAX * 2 + 3)))
	terrain_tex.update(terrain_img)
	queue_redraw()


# ------------------------------------------------------------------ outils
## Renvoie "" si l'action est possible, sinon la raison du refus.
func check_tool(c: Vector2i) -> String:
	if not in_map(c):
		return tr("Off the map")
	var cost: int = Game.COSTS.get(tool, 0)
	var reason := ""
	match tool:
		"observe":
			return ""
		"dig":
			if (tile(c) != T.GRASS and tile(c) != T.PATH) or in_accueil(c) or occ.has(c):
				reason = tr("Dig on grass or a path")
			elif not is_bank(c):
				reason = tr("The pond grows from its bank")
			elif c.y >= H - 6 or c.y <= 7 or c.x <= 5 or c.x >= W - 6:
				reason = tr("Too close to the edge")
		"fill":
			if not is_water(c):
				reason = tr("Fill a water tile")
			elif occ.has(c):
				reason = tr("Remove what is built on it first")
			elif Game.water_tiles <= 200:
				reason = tr("The pond cannot be smaller")
			elif _ponton_near(c, 6):
				reason = tr("Too close to a pontoon")
		"ponton":
			if (tile(c) != T.GRASS and tile(c) != T.PATH) or in_accueil(c) or occ.has(c):
				reason = tr("Place the pontoon on a free bank")
			elif not is_bank(c):
				reason = tr("A pontoon goes on the bank")
			elif _ponton_near(c, PONTON_SPACING):
				reason = tr("Too close to another pontoon")
		"plant", "aerator":
			for dy in 2:
				for dx in 2:
					var n := c + Vector2i(dx, dy)
					if not is_water(n) or occ.has(n):
						reason = tr("Goes in the water, on 2 x 2 free tiles")
		"bench", "bin", "boutique", "buvette":
			var fp: Vector2i = footprint(tool, place_rot)
			for dy in fp.y:
				for dx in fp.x:
					var n := c + Vector2i(dx, dy)
					if not in_map(n) or tile(n) != T.GRASS or occ.has(n) or in_accueil(n):
						reason = tr("Goes on free grass (%d x %d tiles)") % [fp.x, fp.y]
			if reason == "" and (tool == "buvette" or tool == "boutique") and _count(tool) > 0:
				reason = tr("Only one %s for now") % (tr("snack bar") if tool == "buvette" else tr("bait shop"))
		"demolish":
			if not occ.has(c):
				reason = tr("Nothing to demolish here")
		"clean":
			if _trash_near(c).is_empty():
				reason = tr("No litter here")
	if reason == "" and Game.unlock_info(tool).size() > 0 and not Game.is_unlocked(tool):
		reason = tr("Unlocked when the pond reaches %.1f stars") % Game.unlock_info(tool).stars
	if reason == "" and cost > 0 and not Game.can_afford(cost):
		reason = tr("Not enough money")
	return reason


func _count(what: String) -> int:
	var n := 0
	for a in objects:
		if objects[a] == what:
			n += 1
	return n


func _ponton_near(c: Vector2i, dist: int) -> bool:
	for a in objects:
		if objects[a] == "ponton" and maxi(absi(a.x - c.x), absi(a.y - c.y)) < dist:
			return true
	return false


## Applique l'outil sur une case. `quiet` : pas de message d'erreur (en glissant).
func apply_tool(c: Vector2i, quiet := false) -> void:
	if tool == "observe":
		return
	var reason := check_tool(c)
	if reason != "":
		if not quiet:
			Game.notify.emit(reason, Color(1, 0.6, 0.5))
		return
	var cost: int = Game.COSTS.get(tool, 0)
	match tool:
		"dig":
			set_tile(c, T.WATER)
			_terrain_changed(c)
		"fill":
			set_tile(c, T.GRASS)
			_terrain_changed(c)
		"ponton", "plant", "aerator", "bench", "bin", "boutique", "buvette":
			_place(c, tool, place_rot if tool in ROTATABLE else 0)
			_clear_reeds(c, 4 if tool == "ponton" else 1)
		"clean":
			var near := _trash_near(c)
			for t in near:
				trash.erase(t)
			var gain: int = near.size() * Game.TRASH_REWARD
			Game.earn(gain, "recyclage")
			float_text(cell_center(c), tr("%d litter picked up") % near.size() + "  " + tr("+$%d") % gain, Color(0.7, 1, 0.7))
			build_layer.queue_redraw()
		"demolish":
			var a := object_at(c)
			var what: String = objects[a]
			_remove(a)
			var refund: int = Game.COSTS[what] / 2
			Game.earn(refund, "demolition")
			float_text(cell_center(a), tr("+$%d") % refund, Color(0.6, 1, 0.6))
			for f in fisher_root.get_children():
				if f.spot == a:
					f.leave()
	if cost > 0:
		Game.spend(cost, "construction")
		if not quiet:
			float_text(cell_center(c), tr("-$%d") % cost, Color(1, 0.7, 0.5))
	_refresh_world()


func set_tool(t: String) -> void:
	tool = t
	overlay.queue_redraw()
	hud.update_tool_hint()


func _mouse_cell() -> Vector2i:
	return Vector2i((get_global_mouse_position() / TILE).floor())


## Zoom de la caméra en gardant le point sous la souris au même endroit.
func zoom_camera(factor: float, at_screen: Vector2) -> void:
	var off := at_screen - get_viewport_rect().size / 2.0
	var before := camera.position + off / camera.zoom.x     # point du monde sous la souris
	var z := clampf(camera.zoom.x * factor, ZOOM_MIN, ZOOM_MAX)
	camera.zoom = Vector2(z, z)
	camera.position = before - off / z
	_clamp_camera()


## Garde le centre de la caméra dans la carte (les limites seules laissent la position dériver).
func _clamp_camera() -> void:
	var half := get_viewport_rect().size / camera.zoom / 2.0
	var size := Vector2(W * TILE, H * TILE)
	camera.position.x = clampf(camera.position.x, half.x, maxf(half.x, size.x - half.x))
	camera.position.y = clampf(camera.position.y, half.y, maxf(half.y, size.y - half.y))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and panning:
		camera.position -= event.relative / camera.zoom
		_clamp_camera()
	if event is InputEventMouseMotion:
		var c := _mouse_cell()
		if c != hover_cell:
			hover_cell = c
			overlay.queue_redraw()
			hud.update_tool_hint()
			# Creuser et remblayer se font aussi en glissant la souris
			if painting and (tool == "dig" or tool == "fill"):
				# On suit la souris case par case, même quand elle va vite
				var from := last_paint_cell if in_map(last_paint_cell) else c
				var steps := maxi(absi(c.x - from.x), absi(c.y - from.y))
				for k in range(1, steps + 1):
					apply_tool(Vector2i(Vector2(from).lerp(Vector2(c), float(k) / steps).round()), true)
				last_paint_cell = c
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			painting = event.pressed
			last_paint_cell = _mouse_cell()
			if event.pressed:
				if tool == "observe":
					select_fisher(fisher_at(get_global_mouse_position()))
				else:
					apply_tool(_mouse_cell())
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			set_tool("observe")
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			panning = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_camera(1.15, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_camera(1.0 / 1.15, event.position)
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
				if not hud.close_top_panel():
					set_tool("observe")
			KEY_G:
				hud.open_manage(0)
			KEY_R:
				rotate_placement()


func _draw_overlay() -> void:
	if tool == "observe" or not in_map(hover_cell):
		return
	var ok := check_tool(hover_cell) == ""
	var col := Color(0.4, 1, 0.5, 0.45) if ok else Color(1, 0.35, 0.3, 0.45)
	if tool == "demolish" and occ.has(hover_cell):
		var a := object_at(hover_cell)
		var fp: Vector2i = footprint_at(a)
		overlay.draw_rect(Rect2(Vector2(a * TILE), Vector2(fp * TILE)).grow(1), col, false, 1.0)
		return
	var size: Vector2i = footprint(tool, place_rot) if FOOTPRINT.has(tool) else Vector2i(1, 1)
	var r := Rect2(Vector2(hover_cell * TILE), Vector2(size * TILE))
	overlay.draw_rect(r, col)
	overlay.draw_rect(r.grow(1), Color(col, 0.9), false, 1.0)
	# Aperçu de la construction, dans le sens choisi avec R
	if tool in ROTATABLE:
		draw_rotated(overlay, tex[tool], hover_cell, tool, place_rot, Color(1, 1, 1, 0.75))


## Dessine le sprite d'une construction tourné de `rot` quarts de tour, centré sur sa place au sol.
func draw_rotated(ci: CanvasItem, texture: Texture2D, anchor: Vector2i, what: String, rot: int,
		modulate := Color.WHITE) -> void:
	var center := Vector2(anchor * TILE) + Vector2(footprint(what, rot) * TILE) / 2.0
	ci.draw_set_transform(center, rot * PI / 2.0, Vector2.ONE)
	ci.draw_texture(texture, -texture.get_size() / 2.0, modulate)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
## Le pêcheur le plus proche du point (à quelques pixels près), ou null.
func fisher_at(p: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d := 8.0
	for f in fisher_root.get_children():
		if f.is_queued_for_deletion():
			continue
		var d: float = f.position.distance_to(p + Vector2(0, 3))   # le point de repère est aux pieds
		if d < best_d:
			best_d = d
			best = f
	return best


## Reconstruit l'interface (après un changement de langue), sans toucher à la partie.
func rebuild_hud() -> void:
	var help: bool = hud.help_panel.visible
	var sel := selected_fisher
	remove_child(hud)
	hud.queue_free()
	hud = Hud.new()
	hud.main = self
	hud.show_help = help
	add_child(hud)
	if not Game.day_running and not Game.history.is_empty():
		hud.show_report(Game.history[-1])
	if is_instance_valid(sel):
		select_fisher(sel)


func select_fisher(f: Node2D) -> void:
	if is_instance_valid(selected_fisher):
		selected_fisher.selected = false
	selected_fisher = f
	if f != null:
		f.selected = true
	hud.show_fisher(f)


func _update_tint() -> void:
	var h := Game.hour
	var col: Color = TINT_KEYS[0][1]
	for i in TINT_KEYS.size() - 1:
		var a: Array = TINT_KEYS[i]
		var b: Array = TINT_KEYS[i + 1]
		if h >= a[0] and h <= b[0]:
			col = (a[1] as Color).lerp(b[1], (h - a[0]) / (b[0] - a[0]))
			break
		if h > b[0]:
			col = b[1]
	tint.color = col


func _process(delta: float) -> void:
	_update_tint()
	if water_life_dirty and not painting:
		water_life_dirty = false
		water_life.on_map_changed()
	# Flèches ou ZQSD/WASD pour déplacer la vue quand on a zoomé
	var move := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		move.x -= 1
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		move.x += 1
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		move.y -= 1
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		move.y += 1
	if move != Vector2.ZERO and camera.zoom.x > ZOOM_MIN:
		camera.position += move.normalized() * 220.0 * delta / camera.zoom.x
		_clamp_camera()
	var gd := Game.game_delta(delta)
	if gd <= 0.0:
		return
	if Game.hour < Game.LAST_ARRIVAL_HOUR:
		arrival_acc += Game.arrival_rate() * gd / Game.SECONDS_PER_HOUR
		while arrival_acc >= 1.0:
			arrival_acc -= 1.0
			_spawn_fisher()
	for plan in regular_plan:
		if Game.hour >= plan.hour:
			regular_plan.erase(plan)
			_spawn_fisher(plan.id, plan.stay)
			break
	Game.fishers_present = fisher_root.get_child_count()
	_update_guard()


## Le garde-pêche apparaît quand on l'embauche et part quand on le renvoie.
func _update_guard() -> void:
	if Game.staff.garde and guard == null:
		guard = GuardScene.new()
		guard.main = self
		add_child(guard)
		guard.start()
	elif not Game.staff.garde and guard != null:
		guard.queue_free()
		guard = null


func free_pontons() -> Array:
	var taken := {}
	for f in fisher_root.get_children():
		taken[f.spot] = true
	var free: Array = []
	for c in objects:
		if objects[c] == "ponton" and not taken.has(c):
			free.append(c)
	return free


## Tire au sort les habitués qui viendront aujourd'hui, et à quelle heure.
func _plan_regulars() -> void:
	regular_plan.clear()
	for id in REGULAR_SCHEDULE:
		if id == "competitrice" and not Game.is_unlocked("competitrice"):
			continue
		var sch: Dictionary = REGULAR_SCHEDULE[id]
		if randf() < sch.chance:
			regular_plan.append({"id": id, "hour": randf_range(sch.hour[0], sch.hour[1]),
				"stay": randf_range(sch.stay[0], sch.stay[1])})


func _spawn_fisher(regular_id := "", stay := 0.0) -> void:
	var free := free_pontons()
	free.shuffle()
	var spot := Vector2i(-1, -1)
	for c in free:
		if not find_path(accueil_door, c).is_empty():
			spot = c
			break
	if spot.x < 0:
		Game.report.lost = Game.report.get("lost", 0) + 1
		if regular_id != "":
			Game.notify.emit(tr("%s left: no free pontoon.") % Look.regulars()[regular_id].name,
				Color(1, 0.7, 0.5))
		return
	var f: Node2D = FisherScene.new()
	f.main = self
	f.spot = spot
	if regular_id != "":
		var info: Dictionary = Look.regulars()[regular_id]
		f.regular_id = regular_id
		f.display_name = info.name
		f.look = info.look
		f.stay_hours = stay
		f.poacher = regular_id == "braconnier"
		Game.report.regulars.append(info.name)
	fisher_root.add_child(f)
	f.start()


func _on_day_ended(_report: Dictionary) -> void:
	for f in fisher_root.get_children():
		f.queue_free()
	arrival_acc = 0.0
	hud.show_report(_report)


## Déchets à portée de l'outil Nettoyer (environ 3 cases autour du curseur).
func _trash_near(c: Vector2i) -> Array:
	var center := cell_center(c)
	return trash.filter(func(t): return t.p.distance_to(center) <= TILE * 3.5)


## Un pêcheur qui part laisse parfois un déchet près de son ponton (moins s'il y a des poubelles).
func add_trash_near(c: Vector2i) -> void:
	if randf() > 0.35 * (1.0 - minf(Game.bins * 0.15, 0.6)):
		return
	var p := cell_center(c) + Vector2(randf_range(-8, 8), randf_range(-8, 8))
	if is_water(Vector2i((p / TILE).floor())) and randf() < 0.5:
		return
	trash.append({"p": p, "k": randi_range(0, 3)})
	Game.trash_count = trash.size()
	build_layer.queue_redraw()


## L'eau se trouble quand la santé de l'étang baisse : vert-brun et vaseuse.
func _update_murk() -> void:
	var level := int(round((1.0 - Game.health / 100.0) * 10.0))
	if level == murk_level:
		return
	murk_level = level
	var f := level / 10.0 * 0.85
	var murk := Color(0.30, 0.34, 0.16)
	for n in clean_water:
		var img: Image = clean_water[n].duplicate()
		for y in img.get_height():
			for x in img.get_width():
				var col := img.get_pixel(x, y)
				img.set_pixel(x, y, col.lerp(murk, f))
		src_img[n] = img
	if terrain_img != null:
		_repaint(Rect2i(0, 0, W, H))
		terrain_tex.update(terrain_img)
		queue_redraw()


func _on_day_started() -> void:
	# La nuit, l'agent d'entretien ramasse une partie des déchets
	if Game.staff.agent:
		for k in mini(10, trash.size()):
			trash.pop_back()
	Game.trash_count = trash.size()
	build_layer.queue_redraw()
	_update_murk()
	water_life.on_map_changed()
	_plan_regulars()
