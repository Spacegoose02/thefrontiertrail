class_name Screens
extends CanvasLayer
## The full-screen panels: choosing a traveler, talking, trading and traveling.
## They only show the journey and call its functions. All work with a controller alone.

var is_open := false

var _panel := PanelContainer.new()
var _list := VBoxContainer.new()
var _cancel := Callable()
var _last_focus: Control
var _refresh := Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.04, 0.03, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel.add_theme_stylebox_override("panel", Look.panel())
	_panel.theme = Look.theme()
	center.add_child(_panel)
	_list.add_theme_constant_override("separation", 10)
	_panel.add_child(_list)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and _cancel.is_valid():
		get_viewport().set_input_as_handled()
		_cancel.call()


func close() -> void:
	is_open = false
	visible = false
	_cancel = Callable()
	_refresh = Callable()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Steps aside while the pause menu is in front.
func set_covered(covered: bool) -> void:
	if not is_open:
		return
	if covered:
		_last_focus = get_viewport().gui_get_focus_owner()
	visible = not covered
	if not covered and is_instance_valid(_last_focus):
		_last_focus.grab_focus()


## Shows some words and a button for each choice. A choice is [words, what to do].
## B or Esc does what the last choice does.
func choose(title: String, words: String, choices: Array) -> void:
	_start(title, 760.0)
	_text(words)
	_gap()
	var first: Button = null
	for choice: Array in choices:
		var button := _button(_list, choice[0], choice[1])
		if first == null:
			first = button
	_cancel = choices[-1][1]
	first.grab_focus()


## Changes what B or Esc does on the screen that is showing.
func on_cancel(action: Callable) -> void:
	_cancel = action


func tell(title: String, words: String) -> void:
	choose(title, words, [["Goodbye", close]])


func new_journey(journey: Journey, begin: Callable) -> void:
	_start("The Frontier Trail", 760.0)
	_text("Salem, Virginia. October 1849.\nYou have a wagon, %s and no place that is safely yours. Somewhere out there is a home." % [
		Journey.dollars(journey.money)
	])
	_gap()
	var who := _button(_list, "", func() -> void: journey.choose_traveler(not journey.plays_woman))
	var names: Array[Button] = []
	for i in journey.names.size():
		names.append(_button(_list, "", journey.next_name.bind(i)))
	_text("Press a name to change it.", Look.FAINT, 20)
	_gap()
	_button(_list, "Begin in Salem", begin)
	_refresh = func() -> void:
		who.text = "You are a %s" % ("woman" if journey.plays_woman else "man")
		var roles := ["You", "Your husband" if journey.plays_woman else "Your wife", "Your daughter", "Your son"]
		for i in names.size():
			names[i].text = "%s:  %s" % [roles[i], journey.names[i]]
	_watch(journey)
	who.grab_focus()


## Buying and selling. Left and right move between the minus and plus buttons.
func trade(journey: Journey, shop: String, title: String, words: String) -> void:
	_start(title, 1080.0)
	_text(words)
	var purse := _text("", Look.GOLD)
	var rows: Array[Dictionary] = []
	for entry in journey.sold_at(shop):
		rows.append(_trade_row(journey, shop, entry))
	var note := _text("", Look.FAINT, 20)
	note.custom_minimum_size.y = 30.0
	for row in rows:
		var entry: Dictionary = row["entry"]
		var id: String = entry["id"]
		var describe := func() -> void: note.text = entry["detail"]
		row["less"].focus_entered.connect(describe)
		row["more"].focus_entered.connect(describe)
		row["less"].pressed.connect(func() -> void: _say(note, journey.sell(id, shop), entry["detail"]))
		row["more"].pressed.connect(func() -> void: _say(note, journey.buy(id, shop), entry["detail"]))
	var done := _button(_list, "Done", close)
	_cancel = close
	_refresh = func() -> void:
		var team := "No team yet"
		if journey.team() != "":
			team = "your team can haul %d lb" % journey.can_haul()
		if shop == "country":
			purse.text = "You have %s." % Journey.dollars(journey.money)
		else:
			purse.text = "You have %s.   Wagon load %d lb, %s." % [
				Journey.dollars(journey.money), journey.load_pounds(), team
			]
		for row in rows:
			row["count"].text = str(journey.count(row["entry"]["id"]))
	_watch(journey)
	if rows.is_empty():
		done.grab_focus()
	else:
		rows[0]["more"].grab_focus()


## Throwing things out to lighten the wagon.
func lighten(journey: Journey) -> void:
	_start("Lighten the load", 820.0)
	_text("Whatever you leave here stays here. The next family up the road will thank you.")
	var weight := _text("", Look.GOLD)
	var buttons := {}
	for entry in journey.goods:
		if int(entry["pounds"]) > 0 and journey.count(entry["id"]) > 0:
			buttons[entry["id"]] = _button(_list, "", journey.leave_behind.bind(entry["id"]))
	var done := _button(_list, "Done", close)
	_cancel = close
	_refresh = func() -> void:
		weight.text = "Load %d lb. Your team can haul %d lb." % [
			journey.load_pounds(), journey.can_haul()
		]
		for id: String in buttons:
			buttons[id].text = "Leave one:  %s  (you have %d)" % [
				journey.item(id)["name"], journey.count(id)
			]
	_watch(journey)
	done.grab_focus()


## [param more] is anything else worth writing down, such as how the family is.
func journal(journey: Journey, where: String, todo: String, more := "") -> void:
	_start("Journal", 820.0)
	_text("%s\n%s" % [journey.date_text(), where], Look.GOLD)
	_text("Your party: %s." % journey.party_text())
	_text("Money %s.   Load %d lb.   Food for %d days.   Miles traveled %d." % [
		Journey.dollars(journey.money), journey.load_pounds(), journey.food_days(), journey.miles
	])
	_gap()
	_text(journey.supplies_text())
	if more != "":
		_gap()
		_text(more)
	_gap()
	_text(todo, Look.GOLD)
	_cancel = close
	_button(_list, "Close", close).grab_focus()


func _trade_row(journey: Journey, shop: String, entry: Dictionary) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_list.add_child(row)
	var title := Label.new()
	title.text = entry["name"]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var price := Label.new()
	price.text = Journey.dollars(journey.price(entry["id"], shop))
	price.custom_minimum_size.x = 110.0
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(price)
	var less := _button(row, "−", Callable())
	less.custom_minimum_size.x = 64.0
	var count := Label.new()
	count.custom_minimum_size.x = 56.0
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(count)
	var more := _button(row, "+", Callable())
	more.custom_minimum_size.x = 64.0
	return {"entry": entry, "less": less, "more": more, "count": count}


func _say(note: Label, problem: String, otherwise: String) -> void:
	note.text = problem if problem != "" else otherwise
	note.add_theme_color_override("font_color", Look.GOLD if problem != "" else Look.FAINT)


func _watch(journey: Journey) -> void:
	if not journey.changed.is_connected(_on_changed):
		journey.changed.connect(_on_changed)
	_refresh.call()


func _on_changed() -> void:
	if _refresh.is_valid():
		_refresh.call()


func _start(title: String, wide: float) -> void:
	_cancel = Callable()
	_refresh = Callable()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_panel.custom_minimum_size.x = wide
	# Shrinks back after a taller screen.
	_panel.reset_size()
	is_open = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var heading := _text(title, Look.INK, 38)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _text(words: String, color := Look.INK, size := 24) -> Label:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	_list.add_child(label)
	return label


func _gap() -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 6.0
	_list.add_child(gap)


func _button(holder: Control, words: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 46.0
	if pressed.is_valid():
		button.pressed.connect(pressed)
	holder.add_child(button)
	return button
