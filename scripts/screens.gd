class_name Screens
extends CanvasLayer
## The full-screen panels: choosing a traveler, talking, trading and traveling.
## They only show the journey and call its functions. All work with a controller alone.

const NAME_LENGTH := 16
## Goods a shop shows at once, and how tall each is with the gap below it. The
## half row at the end shows that there are more.
const ROWS_SHOWN := 8.5
const ROW_TALL := 58.0

var is_open := false

var _panel := PanelContainer.new()
var _list := VBoxContainer.new()
var _cancel := Callable()
var _last_focus: Control
var _refresh := Callable()
## The name being written, while a name screen is up, and what to do with it.
var _written := ""
var _writing := Callable()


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


## Words that wrap change height after they are first laid out, so the panel
## is fitted again until it matches what is in it.
func _process(_delta: float) -> void:
	if visible and not _panel.size.is_equal_approx(_panel.get_combined_minimum_size()):
		(_panel.get_parent() as Container).queue_sort()


func _input(event: InputEvent) -> void:
	if visible and _writing.is_valid() and event is InputEventKey and event.pressed and _type(event):
		get_viewport().set_input_as_handled()
		return
	if visible and event.is_action_pressed("ui_cancel") and _cancel.is_valid():
		get_viewport().set_input_as_handled()
		_cancel.call()


func close() -> void:
	is_open = false
	visible = false
	_cancel = Callable()
	_refresh = Callable()
	_writing = Callable()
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


## Many short choices, two to a row, so that a big family still fits.
func choose_from(title: String, choices: Array) -> void:
	_start(title, 760.0)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_list.add_child(grid)
	for choice: Array in choices:
		_button(grid, choice[0], choice[1]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel = choices[-1][1]
	(grid.get_child(0) as Button).grab_focus()


## Changes what B or Esc does on the screen that is showing.
func on_cancel(action: Callable) -> void:
	_cancel = action


func tell(title: String, words: String) -> void:
	choose(title, words, [["Goodbye", close]])


## [param at] is the row to start on, counting your own name as 0.
func new_journey(journey: Journey, begin: Callable, at := -1) -> void:
	_start("The Frontier Trail", 760.0)
	_text("Salem, Virginia. October 1849.\nYou have a wagon, %s and no place that is safely yours. Somewhere out there is a home." % [
		Journey.dollars(journey.money)
	])
	_gap()
	var who := _button(_list, "", func() -> void: journey.choose_traveler(not journey.plays_woman))
	var rows: Array[Button] = []
	for i in journey.names.size() + 1:
		rows.append(_button(_list, "", func() -> void: name_someone(journey, i, func() -> void: new_journey(journey, begin, i))))
	_text("Press a name to write your own.", Look.FAINT, 20)
	_gap()
	_button(_list, "Begin in Salem", begin)
	_refresh = func() -> void:
		who.text = "You are a %s" % ("woman" if journey.plays_woman else "man")
		var roles := ["You", "Your husband" if journey.plays_woman else "Your wife", "Your daughter", "Your son"]
		for i in journey.names.size():
			rows[i].text = "%s:  %s" % [roles[i], journey.names[i]]
		rows[-1].text = "Family name:  %s" % journey.surname
	_watch(journey)
	(who if at < 0 else rows[at]).grab_focus()


## Asks for a new name for person [param who], or for the whole family when
## [param who] is one past the last person. Then does [param after].
func name_someone(journey: Journey, who: int, after: Callable) -> void:
	if who >= journey.names.size():
		write_name("The family name", journey.surname, func(now: String) -> String:
				return Journey.SURNAMES[(Journey.SURNAMES.find(now) + 1) % Journey.SURNAMES.size()],
			func(to: String) -> void:
				journey.rename_family(to)
				after.call())
		return
	write_name("Your name" if who == 0 else "A name for %s" % journey.names[who], journey.names[who],
		func(now: String) -> String: return journey.another_name(who, now),
		func(to: String) -> void:
			journey.rename(who, to)
			after.call())


## A name to write, with the keyboard or by picking letters with a controller.
## [param another] suggests a name to follow the one it is given.
func write_name(title: String, now: String, another: Callable, finish: Callable) -> void:
	_start(title, 860.0)
	var shown := _text("", Look.GOLD, 40)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text("Type it, or pick the letters.", Look.FAINT, 20).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var letters := GridContainer.new()
	letters.columns = 10
	letters.add_theme_constant_override("h_separation", 8)
	letters.add_theme_constant_override("v_separation", 8)
	_list.add_child(letters)
	var first: Button = null
	for letter in "ABCDEFGHIJKLMNOPQRSTUVWXYZ'-.".split(""):
		var key := _button(letters, letter, func() -> void: _add_letter(letter if _starts_word() else letter.to_lower()))
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if first == null:
			first = key
	_button(letters, "Space", func() -> void: _add_letter(" "))
	var below := HBoxContainer.new()
	below.add_theme_constant_override("separation", 8)
	_list.add_child(below)
	for one: Array in [
		["Erase", func() -> void: _show_name(_written.left(-1))],
		["Suggest one", func() -> void: _show_name(another.call(_written))],
		["Done", func() -> void: _writing.call()],
	]:
		_button(below, one[0], one[1]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_refresh = func() -> void: shown.text = _written + "_"
	_writing = func() -> void:
		var name_now := _written.strip_edges()
		_writing = Callable()
		finish.call(name_now)
	_cancel = func() -> void:
		_writing = Callable()
		finish.call("")
	_show_name(now)
	first.grab_focus()


func _starts_word() -> bool:
	return _written == "" or _written[-1] in [" ", "'", "-"]


func _add_letter(letter: String) -> void:
	if _written.length() < NAME_LENGTH and not (letter == " " and (_written == "" or _written.ends_with(" "))):
		_show_name(_written + letter)


func _show_name(words: String) -> void:
	_written = words
	_refresh.call()


## Returns true when a key was part of writing a name.
func _type(key: InputEventKey) -> bool:
	if key.ctrl_pressed or key.meta_pressed:
		return false
	match key.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_writing.call()
			return true
		KEY_BACKSPACE:
			_show_name(_written.left(-1))
			return true
	if key.unicode < 32:
		return false
	var letter := String.chr(key.unicode)
	if letter.to_upper() != letter.to_lower() or letter in [" ", "'", "-", "."]:
		_add_letter(letter)
	return true


## Buying and selling. Left and right move between the minus and plus buttons.
func trade(journey: Journey, shop: String, title: String, words: String, leave := close) -> void:
	_start(title, 1080.0)
	_text(words)
	var purse := _text("", Look.GOLD)
	var rows: Array[Dictionary] = []
	var goods := journey.sold_at(shop)
	var holder: Container = _list
	if goods.size() > ROWS_SHOWN:
		# A long list scrolls, and follows whichever button is chosen.
		var scroll := ScrollContainer.new()
		scroll.follow_focus = true
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size.y = ROWS_SHOWN * ROW_TALL
		_list.add_child(scroll)
		holder = VBoxContainer.new()
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		holder.add_theme_constant_override("separation", 10)
		scroll.add_child(holder)
	for entry in goods:
		rows.append(_trade_row(journey, shop, entry, holder))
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
	var done := _button(_list, "Done", leave)
	_cancel = leave
	_refresh = func() -> void:
		var team := "No team yet"
		if journey.team() != "":
			team = "your team can haul %d lb" % journey.can_haul()
		if journey.home != null:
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
## [param also] is one more thing you can do from here: [words, what to do].
func journal(journey: Journey, where: String, todo: String, more := "", also := []) -> void:
	_start("Journal", 820.0)
	_text("%s\n%s" % [journey.date_text(), where], Look.GOLD)
	_text("The %s family: %s." % [journey.surname, journey.party_text()])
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
	if not also.is_empty():
		_button(_list, also[0], also[1])


func _trade_row(journey: Journey, shop: String, entry: Dictionary, holder: Container) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	holder.add_child(row)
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
	_writing = Callable()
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
