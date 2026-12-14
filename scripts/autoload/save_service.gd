extends Node
## Sauvegarde. Aujourd'hui : fichier JSON local.
## Demain : on ajoutera un backend cloud (Play Games / Nakama) avec la même interface.

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_profile(data: Dictionary) -> void:
	var payload := {"version": SAVE_VERSION, "time": Time.get_unix_time_from_system(), "profile": data}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Sauvegarde impossible : %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(payload))
	f.close()


func load_profile() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("profile"):
		return {}
	return parsed["profile"]


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
