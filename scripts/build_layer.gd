extends Node2D
## Dessine le décor (roseaux, buissons, arbres), l'accueil et les constructions
## (pontons, plantes, aérateurs).

var main: Node2D
var t := 0.0


func _process(delta: float) -> void:
	t += delta
	if Game.aerators > 0:
		queue_redraw()   # pour animer les bulles des aérateurs


func _draw() -> void:
	var tex: Dictionary = main.tex
	var TILE: int = main.TILE
	for r in main.reeds:
		draw_texture(tex["reeds_%d" % r.v], Vector2(r.c * TILE) + Vector2(-1, -6))
	for c in main.objects:
		var what: String = main.objects[c]
		var pos := Vector2(c * TILE)
		match what:
			"ponton":
				# Le sprite (8 x 24) pointe vers le haut : on le tourne vers l'eau.
				# Son pied est sur la case de berge, le reste avance sur l'eau.
				var d: Vector2i = main.water_dir(c)
				var angle := Vector2(d).angle() + PI / 2.0
				var center: Vector2 = main.cell_center(c) + Vector2(d) * 10.0
				draw_set_transform(center, angle, Vector2.ONE)
				draw_texture(tex.ponton, Vector2(-4, -12))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"plant", "bench", "bin", "boutique", "buvette":
				main.draw_rotated(self, tex[what], c, what, main.rots.get(c, 0))
			"aerator":
				main.draw_rotated(self, tex.aerator, c, what, main.rots.get(c, 0))
				for k in 3:
					var ph := fmod(t * 0.8 + k / 3.0, 1.0)
					draw_arc(pos + Vector2(4, 4), 2.0 + ph * 5.0, 0, TAU, 12,
						Color(0.85, 0.95, 1.0, 0.5 * (1.0 - ph)), 1.0)
	# Déchets : canette, bouteille, sac plastique, papier
	for t in main.trash:
		var p: Vector2 = t.p.floor()
		draw_rect(Rect2(p + Vector2(0, 1), Vector2(3, 2)), Color(0, 0, 0, 0.25))   # ombre
		match t.k:
			0:      # canette rouge
				draw_rect(Rect2(p, Vector2(3, 2)), Color(0.85, 0.18, 0.15))
				draw_rect(Rect2(p, Vector2(1, 2)), Color(0.9, 0.9, 0.9))
			1:      # bouteille verte
				draw_rect(Rect2(p, Vector2(3, 1)), Color(0.25, 0.65, 0.3))
				draw_rect(Rect2(p + Vector2(3, 0), Vector2(1, 1)), Color(0.85, 0.85, 0.8))
			2:      # sac plastique
				draw_rect(Rect2(p, Vector2(3, 3)), Color(0.94, 0.94, 0.97, 0.95))
				draw_rect(Rect2(p + Vector2(1, 1), Vector2(1, 1)), Color(0.75, 0.78, 0.85))
			_:      # papier gras / carton
				draw_rect(Rect2(p, Vector2(3, 2)), Color(0.85, 0.7, 0.45))
				draw_rect(Rect2(p + Vector2(1, 0), Vector2(1, 1)), Color(0.95, 0.9, 0.75))
	draw_texture(tex.accueil, Vector2(main.accueil_rect.position * TILE))
	for a in main.bushes:
		draw_texture(tex.bush, Vector2(a * TILE))
	for a in main.trees:
		draw_texture(tex.tree, Vector2(a * TILE))
