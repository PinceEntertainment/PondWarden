extends CanvasLayer
## Interface : barre de ressources, barre de construction, panneau de gestion,
## bilan de fin de journée et messages.

var main: Node2D

var money_label: Label
var day_label: Label
var health_bar: ProgressBar
var health_label: Label
var rep_label: Label
var clients_label: Label
var speed_buttons := {}
var tool_buttons := {}
var hint_label: Label
var notif_box: VBoxContainer
var manage_panel: PanelContainer
var price_label: Label
var stock_labels := {}
var cleaner_check: CheckButton
var pond_info: Label
var report_panel: PanelContainer
var report_text: RichTextLabel
var help_panel: PanelContainer

const TOOLS := [
	["observe", "Observer", "Regarder l'étang (clic droit ou Échap pour revenir ici)"],
	["dig", "Creuser", "Agrandir l'étang d'une case, depuis la berge"],
	["fill", "Remblayer", "Reboucher une case d'eau"],
	["ponton", "Ponton", "Un poste de pêche pour un pêcheur, sur la berge"],
	["plant", "Plantes", "Plantes aquatiques : améliorent la santé de l'eau"],
	["aerator", "Aérateur", "Oxygène l'eau : gros bonus de santé chaque nuit"],
	["demolish", "Démolir", "Retire une construction (50 % remboursés)"],
]


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)

	_build_top_bar(root)
	_build_toolbar(root)
	_build_manage_panel(root)
	_build_report_panel(root)
	_build_help_panel(root)

	notif_box = VBoxContainer.new()
	notif_box.position = Vector2(6, 26)
	notif_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(notif_box)

	Game.stats_changed.connect(_refresh)
	Game.notify.connect(show_notification)
	_refresh()
	update_tool_hint()


# ------------------------------------------------------------------ thème
func _panel_style(bg: Color, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0 else 0)
	sb.set_content_margin_all(4)
	return sb


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 10
	th.set_stylebox("panel", "PanelContainer", _panel_style(Color(0.10, 0.15, 0.22, 0.92), Color(0.25, 0.35, 0.45)))
	var btn := _panel_style(Color(0.16, 0.23, 0.32), Color(0.28, 0.38, 0.5))
	btn.set_content_margin_all(3)
	var hover := _panel_style(Color(0.22, 0.31, 0.42), Color(0.45, 0.6, 0.75))
	hover.set_content_margin_all(3)
	var pressed := _panel_style(Color(0.18, 0.36, 0.26), Color(0.45, 0.85, 0.5))
	pressed.set_content_margin_all(3)
	th.set_stylebox("normal", "Button", btn)
	th.set_stylebox("hover", "Button", hover)
	th.set_stylebox("pressed", "Button", pressed)
	th.set_stylebox("hover_pressed", "Button", pressed)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_stylebox("disabled", "Button", _panel_style(Color(0.12, 0.14, 0.18), Color(0.2, 0.22, 0.26)))
	th.set_color("font_color", "Label", Color(0.93, 0.93, 0.88))
	th.set_color("font_color", "Button", Color(0.93, 0.93, 0.88))
	th.set_constant("separation", "HBoxContainer", 4)
	th.set_constant("separation", "VBoxContainer", 3)
	var bar_bg := _panel_style(Color(0.08, 0.1, 0.12), Color(0.25, 0.3, 0.35))
	bar_bg.set_content_margin_all(0)
	var bar_fill := _panel_style(Color(0.35, 0.78, 0.45))
	bar_fill.set_content_margin_all(0)
	th.set_stylebox("background", "ProgressBar", bar_bg)
	th.set_stylebox("fill", "ProgressBar", bar_fill)
	return th


func _icon(name: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/sprites/icon_%s.png" % name)
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.custom_minimum_size = Vector2(16, 16)
	return t


func _label(text: String = "", size: int = 10) -> Label:
	var l := Label.new()
	l.text = text
	if size != 10:
		l.add_theme_font_size_override("font_size", size)
	return l


# ------------------------------------------------------------------ barre du haut
func _build_top_bar(root: Control) -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.custom_minimum_size = Vector2(0, 22)
	var sb := _panel_style(Color(0.09, 0.13, 0.19, 0.95))
	sb.set_content_margin_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	bar.add_theme_stylebox_override("panel", sb)
	root.add_child(bar)
	var hb := HBoxContainer.new()
	bar.add_child(hb)

	hb.add_child(_icon("coin"))
	money_label = _label()
	money_label.custom_minimum_size.x = 56
	hb.add_child(money_label)

	hb.add_child(_icon("health"))
	health_bar = ProgressBar.new()
	health_bar.custom_minimum_size = Vector2(50, 8)
	health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	health_bar.show_percentage = false
	health_bar.tooltip_text = "Santé de l'étang"
	hb.add_child(health_bar)
	health_label = _label()
	health_label.custom_minimum_size.x = 30
	hb.add_child(health_label)

	hb.add_child(_icon("star"))
	rep_label = _label()
	rep_label.custom_minimum_size.x = 36
	rep_label.tooltip_text = "Note moyenne laissée par les derniers pêcheurs"
	hb.add_child(rep_label)

	hb.add_child(_icon("person"))
	clients_label = _label()
	clients_label.tooltip_text = "Pêcheurs présents / nombre de pontons"
	hb.add_child(clients_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)

	day_label = _label()
	hb.add_child(day_label)

	for s in [[0, "II"], [1, "x1"], [2, "x2"], [4, "x4"]]:
		var b := Button.new()
		b.text = s[1]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(22, 0)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "Pause (Espace)" if s[0] == 0 else "Vitesse %s (touche %d)" % [s[1], [0, 1, 2, 0, 3][s[0]]]
		b.pressed.connect(func(): Game.set_speed(s[0]))
		hb.add_child(b)
		speed_buttons[s[0]] = b


# ------------------------------------------------------------------ barre de construction
func _build_toolbar(root: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	vb.offset_bottom = -4
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vb)

	var hint_panel := PanelContainer.new()
	hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hint_panel)
	hint_label = _label("", 9)
	hint_panel.add_child(hint_label)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(panel)
	var hb := HBoxContainer.new()
	panel.add_child(hb)
	for t in TOOLS:
		var b := Button.new()
		b.icon = load("res://assets/sprites/icon_%s.png" % t[0])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		var cost: int = Game.COSTS.get(t[0], 0)
		b.text = t[1] if cost == 0 else "%s\n%d €" % [t[1], cost]
		b.add_theme_font_size_override("font_size", 8)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.custom_minimum_size = Vector2(48, 50)
		b.tooltip_text = t[2]
		b.pressed.connect(func(): main.set_tool(t[0]))
		hb.add_child(b)
		tool_buttons[t[0]] = b
	var sep := VSeparator.new()
	hb.add_child(sep)
	var mb := Button.new()
	mb.icon = load("res://assets/sprites/icon_manage.png")
	mb.text = "Gestion"
	mb.add_theme_font_size_override("font_size", 8)
	mb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mb.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	mb.custom_minimum_size = Vector2(48, 50)
	mb.focus_mode = Control.FOCUS_NONE
	mb.tooltip_text = "Prix de la licence, rempoissonnement, employé"
	mb.pressed.connect(func(): manage_panel.visible = not manage_panel.visible)
	hb.add_child(mb)


func update_tool_hint() -> void:
	if hint_label == null:
		return
	for k in tool_buttons:
		tool_buttons[k].button_pressed = (k == main.tool)
	var text := ""
	for t in TOOLS:
		if t[0] == main.tool:
			text = t[2]
	if main.tool != "observe" and main.in_map(main.hover_cell):
		var reason: String = main.check_tool(main.hover_cell)
		if reason != "":
			text = reason
	elif main.tool == "observe" and main.in_map(main.hover_cell):
		text = _describe_cell(main.hover_cell)
	hint_label.text = text


func _describe_cell(c: Vector2i) -> String:
	if main.in_accueil(c):
		return "Accueil : les pêcheurs y achètent leur licence"
	if main.occ.has(c):
		var a: Vector2i = main.object_at(c)
		match main.objects[a]:
			"ponton":
				for f in main.fisher_root.get_children():
					if f.spot == a:
						return f.describe()
				return "Ponton libre"
			"plant":
				return "Plantes aquatiques"
			"aerator":
				return "Aérateur"
	if main.is_water(c):
		return "Eau : environ %d poissons dans l'étang (%d cases)" % [int(Game.total_fish()), Game.water_tiles]
	if main.tile(c) == main.T.TREE:
		return "Arbre"
	if main.is_bank(c):
		return "Berge : on peut y poser un ponton"
	return "Choisis un outil dans la barre du bas"


# ------------------------------------------------------------------ panneau de gestion
func _build_manage_panel(root: Control) -> void:
	manage_panel = PanelContainer.new()
	manage_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	manage_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	manage_panel.offset_top = 26
	manage_panel.offset_right = -4
	manage_panel.custom_minimum_size = Vector2(178, 0)
	root.add_child(manage_panel)
	var vb := VBoxContainer.new()
	manage_panel.add_child(vb)

	var title := _label("GESTION DE L'ÉTANG", 10)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	vb.add_child(title)

	vb.add_child(_label("Prix de la licence (journée)", 9))
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	for d in [-5, -1]:
		hb.add_child(_small_button(str(d), func(): _change_price(d)))
	price_label = _label()
	price_label.custom_minimum_size.x = 40
	price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb.add_child(price_label)
	for d in [1, 5]:
		hb.add_child(_small_button("+" + str(d), func(): _change_price(d)))

	vb.add_child(HSeparator.new())
	vb.add_child(_label("Rempoissonner", 9))
	for sp in Game.SPECIES_ORDER:
		var info: Dictionary = Game.SPECIES[sp]
		var row := HBoxContainer.new()
		vb.add_child(row)
		var ic := TextureRect.new()
		ic.texture = load("res://assets/sprites/fish_%s.png" % sp)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(16, 12)
		row.add_child(ic)
		var l := _label("", 9)
		l.custom_minimum_size.x = 78
		row.add_child(l)
		stock_labels[sp] = l
		var cost: int = info.price * info.batch
		var b := _small_button("+%d  %d€" % [info.batch, cost], func(): Game.buy_fish(sp))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)

	vb.add_child(HSeparator.new())
	cleaner_check = CheckButton.new()
	cleaner_check.text = "Agent d'entretien (%d€/jour)" % Game.CLEANER_WAGE
	cleaner_check.add_theme_font_size_override("font_size", 9)
	cleaner_check.focus_mode = Control.FOCUS_NONE
	cleaner_check.toggled.connect(func(on): Game.cleaner_hired = on; _refresh())
	vb.add_child(cleaner_check)

	pond_info = _label("", 8)
	pond_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	pond_info.custom_minimum_size.x = 170
	vb.add_child(pond_info)


func _small_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 9)
	b.pressed.connect(cb)
	return b


func _change_price(d: int) -> void:
	Game.license_price = clampi(Game.license_price + d, 0, 99)
	_refresh()


# ------------------------------------------------------------------ bilan de fin de journée
func _build_report_panel(root: Control) -> void:
	report_panel = PanelContainer.new()
	report_panel.set_anchors_preset(Control.PRESET_CENTER)
	report_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	report_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	report_panel.custom_minimum_size = Vector2(300, 250)
	report_panel.visible = false
	root.add_child(report_panel)
	var vb := VBoxContainer.new()
	report_panel.add_child(vb)
	report_text = RichTextLabel.new()
	report_text.bbcode_enabled = true
	report_text.fit_content = true
	report_text.scroll_active = false
	report_text.add_theme_font_size_override("normal_font_size", 9)
	report_text.add_theme_font_size_override("bold_font_size", 10)
	report_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(report_text)
	var b := Button.new()
	b.text = "Commencer la journée suivante"
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		report_panel.visible = false
		Game.start_next_day())
	vb.add_child(b)


func show_report(r: Dictionary) -> void:
	var income: int = r.get("licenses", 0) + r.get("refund", 0)
	var spent: int = r.get("build", 0) + r.get("stocking", 0) + r.get("wages", 0) + r.get("upkeep", 0)
	var result: int = r.money_end - r.money_start
	var t := "[center][b]BILAN DU JOUR %d[/b][/center]\n" % r.day
	t += "[b]Argent[/b]\n"
	t += "  Licences : [color=#9be38f]+%d €[/color] (%d pêcheurs)\n" % [r.get("licenses", 0), r.get("clients", 0)]
	if r.get("refund", 0) > 0:
		t += "  Démolitions remboursées : [color=#9be38f]+%d €[/color]\n" % r.refund
	t += "  Constructions : [color=#f0a08a]-%d €[/color]   Rempoissonnement : [color=#f0a08a]-%d €[/color]\n" % [r.get("build", 0), r.get("stocking", 0)]
	t += "  Salaires : [color=#f0a08a]-%d €[/color]   Entretien courant : [color=#f0a08a]-%d €[/color]\n" % [r.get("wages", 0), r.get("upkeep", 0)]
	var col := "#9be38f" if result >= 0 else "#f0a08a"
	t += "  Résultat : [color=%s]%+d €[/color]   (recettes %d €, dépenses %d €)\n" % [col, result, income, spent]
	t += "[b]Pêcheurs[/b]\n"
	var revs: Array = r.get("reviews", [])
	var avg := 0.0
	for x in revs:
		avg += x
	if revs.size() > 0:
		avg /= revs.size()
	t += "  Venus : %d   Repartis faute de ponton libre : %d\n" % [r.get("clients", 0), r.get("lost", 0)]
	t += "  Prises : %d dont %d gardées   Note du jour : %s\n" % [r.get("catches", 0), r.get("kept", 0),
		("%.1f/5" % avg) if revs.size() > 0 else "-"]
	var regs: Array = r.get("regulars", [])
	if regs.size() > 0:
		t += "  Habitués venus : %s\n" % ", ".join(regs)
	if r.get("poached", 0) > 0:
		t += "  [color=#f0a08a]Le braconnier a emporté %d poisson(s) sans licence ![/color]\n" % r.poached
	t += "[b]Étang[/b]\n"
	t += "  Santé : %d %% → %d %%\n" % [int(r.health_start), int(r.health_end)]
	for sp in Game.SPECIES_ORDER:
		var a := int(r.stock_start[sp])
		var b := int(r.stock_end[sp])
		var dc := "#9be38f" if b >= a else "#f0a08a"
		t += "  %s : %d → [color=%s]%d[/color]\n" % [Game.SPECIES[sp].name, a, dc, b]
	for e in r.get("events", []):
		t += "[color=#f0d08a]• %s[/color]\n" % e
	if r.money_end < 0:
		t += "[color=#f0a08a]Trésorerie négative ! Baisse tes dépenses ou attire plus de pêcheurs.[/color]\n"
	report_text.text = t
	report_panel.visible = true


# ------------------------------------------------------------------ aide de départ
func _build_help_panel(root: Control) -> void:
	help_panel = PanelContainer.new()
	help_panel.set_anchors_preset(Control.PRESET_CENTER)
	help_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	help_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	help_panel.custom_minimum_size = Vector2(320, 0)
	root.add_child(help_panel)
	var vb := VBoxContainer.new()
	help_panel.add_child(vb)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.add_theme_font_size_override("normal_font_size", 9)
	rt.add_theme_font_size_override("bold_font_size", 9)
	rt.text = "[center][b]POND WARDEN — prototype[/b][/center]\n" \
		+ "Tu gères un petit étang de pêche. Les pêcheurs arrivent, paient leur licence à l'accueil, " \
		+ "s'installent sur un ponton libre, pêchent puis repartent en laissant une note.\n\n" \
		+ "• [b]Pontons[/b] : un pêcheur par ponton. Pas de ponton libre = client perdu.\n" \
		+ "• [b]Gestion[/b] : fixe le prix de la licence, rachète des poissons, embauche un agent d'entretien.\n" \
		+ "• [b]Santé de l'étang[/b] : baisse avec les déchets des pêcheurs et la surpopulation. " \
		+ "Plantes, aérateur et agent d'entretien la font remonter chaque nuit.\n" \
		+ "• [b]Note[/b] : plus elle est haute, plus il vient de monde.\n" \
		+ "• Chaque journée se termine par un bilan.\n\n" \
		+ "Raccourcis : Espace = pause, 1/2/3 = vitesse, clic droit = annuler l'outil."
	vb.add_child(rt)
	var b := Button.new()
	b.text = "C'est parti !"
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): help_panel.visible = false; Game.set_speed(1))
	vb.add_child(b)
	Game.speed = 0


# ------------------------------------------------------------------ messages
func show_notification(text: String, color: Color) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(text, 9)
	l.add_theme_color_override("font_color", color)
	p.add_child(l)
	notif_box.add_child(p)
	while notif_box.get_child_count() > 4:
		notif_box.get_child(0).free()
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


# ------------------------------------------------------------------ rafraîchissement
func _refresh() -> void:
	money_label.text = "%d €" % Game.money
	money_label.add_theme_color_override("font_color", Color(1, 0.55, 0.5) if Game.money < 0 else Color(0.95, 0.9, 0.6))
	health_bar.value = Game.health
	var fill := health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill:
		fill.bg_color = Color(0.35, 0.78, 0.45) if Game.health >= 50 else (Color(0.9, 0.7, 0.3) if Game.health >= 30 else Color(0.9, 0.35, 0.3))
	health_label.text = "%d %%" % int(Game.health)
	rep_label.text = "%.1f/5" % Game.reputation()
	clients_label.text = "%d/%d" % [Game.fishers_present, Game.pontons]
	for s in speed_buttons:
		speed_buttons[s].button_pressed = (s == Game.speed)
	if price_label:
		price_label.text = "%d €" % Game.license_price
		for sp in stock_labels:
			stock_labels[sp].text = "%s : %d" % [Game.SPECIES[sp].name, int(Game.stock[sp])]
		pond_info.text = "Étang : %d cases d'eau, %d plantes, %d aérateur(s).\nPêcheurs attendus : environ %.1f par heure." % [
			Game.water_tiles, Game.plants, Game.aerators, Game.arrival_rate()]


func _process(_delta: float) -> void:
	var h := int(Game.hour)
	var m := int((Game.hour - h) * 60.0) / 10 * 10
	day_label.text = "JOUR %d   %02d:%02d" % [Game.day, h, m]
	clients_label.text = "%d/%d" % [Game.fishers_present, Game.pontons]
