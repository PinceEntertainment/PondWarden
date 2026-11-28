extends SceneTree
## Test automatique : lance la partie en accéléré pendant quelques journées.
## godot --headless -s tools/smoke_test.gd

var main
var frames := 0
var days_seen := 0

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(_delta: float) -> bool:
	frames += 1
	var game = root.get_node("Game")
	if frames == 2:
		if OS.get_environment("LANG_GAME") != "":
			TranslationServer.set_locale(OS.get_environment("LANG_GAME"))
			main.rebuild_hud()
		game.speed = 30
		main.hud.help_panel.visible = false
		game.day_ended.connect(func(r):
			days_seen += 1
			print("Jour %d : argent %d, recettes %s, dépenses %s, clients %d, perdus %d, licences %s, prises %d (gardées %d), amendes %s, santé %d, note %.2f, débloqué %s" % [r.day, r.money_end, str(r.income), str(r.expenses), r.clients, r.lost, str(r.licenses), r.catches, r.kept, str(r.fines_list), r.health_end, game.reputation(), str(game.unlocked_keys.keys())])
			var nb := 0
			for sp in r.born: nb += r.born[sp]
			var ne := 0
			for sp in r.eaten: ne += r.eaten[sp]
			print("  poissons %d, nés %d, mangés %d, légendes %s, charge %d%%" % [game.pond.total_count(), nb, ne, str(r.legends), int(r.load * 100)])
			if r.has("month_summary"):
				print("  MOIS : ", r.month_summary.title, " résultat ", r.month_summary.income_total - r.month_summary.expenses_total)
			# Ouvre chaque onglet et la fiche d'un pêcheur pour vérifier les textes
			for t in 7:
				main.hud.open_manage(t)
			main.hud.manage_panel.visible = false
			main.hud.show_fisher(null)
			game.start_next_day())
		# Teste les outils
		var bank := Vector2i(-1, -1)
		for x in range(80, 160):
			if main.is_bank(Vector2i(x, 40)):
				bank = Vector2i(x, 40)
				break
		print("berge test ", bank)
		main.tool = "ponton"; main.apply_tool(bank)
		var dig := bank + Vector2i(0, 6)
		while not main.is_bank(dig) and dig.x > 0:
			dig.x -= 1
		main.tool = "dig"; main.apply_tool(dig)
		main.tool = "plant"; main.apply_tool(Vector2i(82, 40))
		main.tool = "aerator"; main.apply_tool(Vector2i(86, 40))
		main.tool = "clean"; main.apply_tool(bank + Vector2i(1, 0))
		main.tool = "demolish"; main.apply_tool(Vector2i(87, 41))
		main.tool = "fill"; main.apply_tool(dig)
		game.buy_fish("brochet", 3, true)
		game.buy_fish("gardon", 50, false)
		print("Visiteurs attendus jour 1 : ", game.expected_daily_visitors())
		game.set_staff("garde", true)
		game.set_staff("agent", true)
		main.tool = "bench"; main.place_rot = 1; main.apply_tool(Vector2i(60, 75)); main.place_rot = 0
		main.tool = "bin"; main.apply_tool(Vector2i(66, 75))
		print("pontons ", game.pontons, " eau ", game.water_tiles, " argent ", game.money)
	return days_seen >= 15 or frames > 20000
