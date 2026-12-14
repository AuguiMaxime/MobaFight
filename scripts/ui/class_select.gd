class_name ClassSelect
extends CanvasLayer
## Écran de choix de classe.

signal chosen(class_id: String)


func _ready() -> void:
	layer = 20
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiKit.theme()
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	root.add_child(margin)
	var v := UiKit.vbox(14)
	margin.add_child(v)
	var title := UiKit.label("MobaFight - Choisissez votre classe", 36, UiKit.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	v.add_child(grid)
	for cid in GameData.CLASS_ORDER:
		var c: Dictionary = GameData.CLASSES[cid]
		var w: Dictionary = GameData.WEAPONS[c["weapon"]]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var cv := UiKit.vbox(4)
		card.add_child(cv)
		cv.add_child(UiKit.label(c["name"], 28, UiKit.GOLD))
		cv.add_child(UiKit.label("Spé : %s   -   %s" % [c["spec"], w["name"]], 17, Color(0.8, 0.85, 1.0)))
		var d := UiKit.label(c["desc"] + "\n" + c["passive_desc"] + "\nUltime : " + GameData.SKILLS[c["ultimate"]]["name"], 16)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(d)
		var id: String = cid
		cv.add_child(UiKit.button("Jouer " + String(c["name"]), func(): chosen.emit(id), 50))
		grid.add_child(card)
	v.add_child(UiKit.label("Graphismes : packs KayKit de Kay Lousberg (CC0)", 14, Color(0.5, 0.5, 0.5)))
