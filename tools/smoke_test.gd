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
		game.speed = 30
		main.hud.help_panel.visible = false
		game.day_ended.connect(func(r):
			days_seen += 1
			print("Jour %d : argent %d, clients %d, perdus %d, prises %d (gardées %d), santé %d, note %.2f, stock %s, events %s" % [r.day, r.money_end, r.clients, r.lost, r.catches, r.kept, r.health_end, game.reputation(), str(r.stock_end), str(r.get("events", []))])
			game.start_next_day())
		# Teste les outils
		main.tool = "ponton"; print(main.check_tool(Vector2i(40, 12))); main.apply_tool(Vector2i(40, 12))
		main.tool = "dig"; main.apply_tool(Vector2i(52, 19))
		main.tool = "plant"; main.apply_tool(Vector2i(40, 19))
		main.tool = "aerator"; main.apply_tool(Vector2i(42, 18))
		main.tool = "demolish"; main.apply_tool(Vector2i(42, 18))
		main.tool = "fill"; main.apply_tool(Vector2i(52, 19))
		print("pontons ", game.pontons, " eau ", game.water_tiles, " argent ", game.money)
	return days_seen >= 15 or frames > 20000
