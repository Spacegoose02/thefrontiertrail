class_name SaveGame
extends RefCounted
## Keeps one journey on disk. It is written to a second file first, so that
## losing power half way never costs you the last good save.

const VERSION := 1

static var path := "user://journey.save"


static func write(kept: Dictionary) -> bool:
	kept["version"] = VERSION
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		push_warning("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_var(kept)
	var stored := file.get_error() == OK
	file.close()
	return stored and DirAccess.rename_absolute(path + ".new", path) == OK


## The saved journey, or an empty dictionary when there is none to go on with.
static func read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 8:
		return {}
	var kept: Variant = file.get_var()
	if not kept is Dictionary or kept.get("version") != VERSION or not kept.has("journey"):
		return {}
	return kept


static func forget() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
