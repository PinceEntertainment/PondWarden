extends SceneTree
## Test de l'écosystème seul : simule plusieurs années, avec une douzaine de
## pêcheurs par jour qui utilisent la vraie logique de pêche (Game.try_catch)
## et gardent environ un tiers de leurs prises. Affiche l'évolution par mois.
## godot --headless -s tools/eco_test.gd

const Fisher := preload("res://scripts/fisher.gd")
var done := false

func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	_run()
	return false

func _run() -> void:
	var Game = root.get_node("Game")
	var pond = Game.pond
	Game.water_tiles = 3300
	Game.health = 85.0
	var techs := Fisher.PROFILES.keys()
	var legends := 0
	var caught_month := 0
	var kept_month := 0
	if OS.get_cmdline_user_args().has("achats"):
		pond.add_fish("brochet", 3, 60.0)
		pond.add_fish("tanche", 20, 35.0)
		pond.add_fish("sandre", 4, 50.0)
		pond.add_fish("silure", 1, 100.0)
	for night in 48 * 5:
		Game.day = night + 1
		var next: int = Game.day + 1
		# Une journée de pêche : 12 pêcheurs, 4 heures chacun, par pas d'une demi-heure
		for f in 12:
			var target: Dictionary = Fisher.PROFILES[techs[randi() % techs.size()]].target
			for step in 8:
				var c: Dictionary = Game.try_catch(0.5, target)
				if c.is_empty():
					continue
				caught_month += 1
				var keep: bool = randf() < 0.22 and not Game.SPECIES[c.sp].get("protected", false)
				if keep:
					kept_month += 1
				var res: Dictionary = Game.register_catch(c, keep, "test")
				if res.legend:
					legends += 1
		var first: bool = Game.day_in_month(next) == 1
		var out: Dictionary = pond.simulate_night(Game.month_index(next), first, Game.water_units(),
			Game.health, 4, 0, 120)
		if first:
			var line := "%s an %d | %4.0f kg %3d%% | pris %3d gardés %3d |" % [Game.MONTH_NAMES[Game.month_index(next)].left(4),
				Game.year(next), pond.biomass_kg(), int(out.load * 100), caught_month, kept_month]
			caught_month = 0
			kept_month = 0
			for sp in Game.SPECIES_ORDER:
				var st: Dictionary = pond.stats(sp)
				if st.count > 0:
					line += " %s %d(%d/%d)" % [sp.left(4), st.count, int(st.avg), int(st.max)]
			print(line)
			for e in out.events:
				if not e.begins_with("Frai"):
					print("    ", e)
	print("Prises légendaires : ", legends)
	for sp in pond.records:
		print("  record ", sp, " ", int(pond.records[sp].cm), " cm ", pond.weight_text(pond.records[sp].g))
