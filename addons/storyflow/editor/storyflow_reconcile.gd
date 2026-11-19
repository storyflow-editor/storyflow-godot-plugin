class_name StoryFlowReconcile
extends RefCounted
## The cleanup after each import from the dock and Live Sync. What earlier syncs left in the output
## folder that the build no longer has goes to the system's trash, what is still in use is kept and
## listed, and the ownership record in storyflow_import_meta.json is brought up to date, with the
## aliases of what moved. Editor only, never in a game: the dock and Live Sync call it, then rescan
## the file system.
##
## [method after_import] checks the gates and plans (StoryFlowReconcilePlanner), and [method apply]
## carries the plan out. Godot moves nothing, so [code]moved[/code] stays empty: the import writes a
## script at its path, so a moved script's old file goes and its old path is aliased, and a media
## copy is named after its file, so a renamed medium's old copy goes. Only files the record lists
## are ever touched, each with its .import and only through the trash, and only where a sync writes
## a file of their kind. One the trash refuses, or one a scene, resource, script or project.godot
## still names, is kept, pending, and listed; so is every media copy when one of those files can't
## be read. Never a file a current item has, a copy a current media path flattens to, an image used
## in place or anything in StoryFlow Editor's content folder.

const ImporterScript := preload("res://addons/storyflow/editor/storyflow_importer.gd")
const PlannerScript := preload("res://addons/storyflow/editor/storyflow_reconcile_planner.gd")

const KIND_SCRIPT := PlannerScript.KIND_SCRIPT
const KIND_CHARACTER := PlannerScript.KIND_CHARACTER
const KIND_MEDIA := PlannerScript.KIND_MEDIA

const OLDER_EDITOR_NOTE := "This build comes from an older StoryFlow Editor, so syncs only add and update files. A newer StoryFlow Editor enables cleanup: syncs then also remove files that were moved or deleted."

## The files the export and the import write beside the scripts, which a script's file never is.
const SIDECARS: Array[String] = ["project.json", "global-variables.json", "characters.json", "data-assets.json",
	"character-index.json", "localization.json", "storyflow_import_meta.json"]

## Moves the file at an absolute path to the system's trash and answers OK when it did:
## OS.move_to_trash, which tests stand in for.
static var trash: Callable = OS.move_to_trash

## Answers the text of a file of the project, or null when it can't be read, for the check of what
## uses a media copy: FileAccess, which tests stand in for.
static var read_text: Callable = _read_text

## Set once this editor session has said that a newer StoryFlow Editor enables cleanup.
static var _older_editor_noted := false

## The metadata the output folder held before the import.
var _previous_meta: Dictionary = {}
## The build, as the planner reads it.
var _build: Dictionary = {}
## Each item of the build by [method _key], used as a set.
var _in_build: Dictionary = {}
## The content folder of the StoryFlow Editor project beside the build, or an empty string.
var _content_dir: String = ""


## Plan the cleanup after [param importer] imported [param build_dir] into [param output_dir] as
## [param project], then carry it out with [method apply]. Returns the report:
## [code]{ moved, removed, kept, released, aliased, not_reconciled, leftovers }[/code], each a list of
## sentences but [code]not_reconciled[/code], why this sync removed nothing (empty when it
## reconciled, or when it said so before), and [code]leftovers[/code], a count.
##
## Nothing runs when the build and output folders are the same folder, as on every launch, and the
## record stays as it was. An import with errors removes nothing and leaves the record as the
## importer kept it. A build the planner skips, and one lacking a script its contents list, remove
## nothing and keep the record as the last reconciled sync wrote it.
func after_import(importer: ImporterScript, project, build_dir: String, output_dir: String) -> Dictionary:
	var report := _new_report()
	_previous_meta = importer.get_previous_meta().duplicate(true)
	if _canonical(build_dir) == _canonical(output_dir):
		# The importer compares the two folders as spelled, so it takes another spelling of the same
		# folder for a sync and rewrites the record
		_keep_previous_record(output_dir)
		return report
	if importer.get_error_count() > 0:
		return _not_reconciled(report, "The import had errors, so this sync removed nothing.")
	var contents := importer.get_build_contents()
	if not contents["error"].is_empty():
		return _not_reconciled(report, "The build's contents list can't be read (%s), so this sync removed nothing. Export again from StoryFlow Editor." % contents["error"])

	_build = {
		"project_id": contents["project_id"],
		"modified": contents["modified"],
		"has_contents": contents["has_contents"],
		"data_only": contents["data_only"],
		"scripts": contents["scripts"],
		"characters": project.character_id_index.duplicate(),
		# Godot writes no file per Data Asset: they are data inside data-assets.json.
		"data_assets": [],
		"media": contents["media"],
	}
	_content_dir = _content_folder_beside(build_dir)
	var plan := PlannerScript.plan(_previous_meta, _build, _location_of.bind(output_dir), _media_hashes(build_dir))
	if plan["skip"].is_empty():
		var unread := _first_unread_script(project)
		if not unread.is_empty():
			_keep_previous_record(output_dir)
			return _not_reconciled(report, "The build is incomplete, so this sync removed nothing: %s is missing or can't be read. Sync again once StoryFlow Editor has finished exporting." % unread)
	return apply(plan, output_dir)


## Carry out [param plan], made by [method after_import] from what the import read, in
## [param output_dir]: remove what it removes and the folders that emptied, keep what can't go and
## write the record, the plan's with the files the import wrote and every file kept, pending. A
## skipped plan puts back the record the output folder held before the import. Returns the report.
func apply(plan: Dictionary, output_dir: String) -> Dictionary:
	var report := _new_report()
	if not plan["skip"].is_empty():
		_keep_previous_record(output_dir)
		return _not_reconciled(report, _skip_sentence(plan["skip"]))

	_in_build = {}
	for listed_script in _build["scripts"]:
		_in_build[_key(KIND_SCRIPT, listed_script["id"])] = true
	for id in _build["characters"]:
		_in_build[_key(KIND_CHARACTER, id)] = true
	for path in _build["media"]:
		_in_build[_key(KIND_MEDIA, path)] = true
	# What the import wrote: its own record of the files it wrote or found up to date
	var meta := ImporterScript._read_import_meta(output_dir)
	var written := _written_files(meta)
	var entries := _record_entries(plan, written)
	if plan["switched_project"]:
		report["not_reconciled"] = "This output folder switched to another StoryFlow Editor project, so this sync removed nothing. Use a separate output folder for each project."
	else:
		entries.append_array(_remove(_candidates(plan, written), _protected_files(entries, written, meta), output_dir, report))
		for entry in plan["releases"]:
			if not entry["file"].is_empty():
				report["released"].append("Released %s: it is outside %s, so syncs leave it alone from now on." % [entry["file"], output_dir])

	meta["record_version"] = ImporterScript.RECORD_VERSION
	meta["project_id"] = _build["project_id"]
	meta["last_reconciled_export"] = _build["modified"]
	meta["owned_files"] = entries
	meta["script_aliases"] = plan["script_aliases"]
	meta["character_aliases"] = plan["character_aliases"]
	ImporterScript.write_import_meta(output_dir, meta)
	_add_alias_lines(report, plan["script_aliases"], _previous_meta.get("script_aliases"), "script path", "script")
	_add_alias_lines(report, plan["character_aliases"], _previous_meta.get("character_aliases"), "character key", "character")
	_log(report)
	return report


static func _new_report() -> Dictionary:
	return {"moved": [], "removed": [], "kept": [], "released": [], "aliased": [], "not_reconciled": "", "leftovers": 0}


static func _not_reconciled(report: Dictionary, why: String) -> Dictionary:
	report["not_reconciled"] = why
	_log(report)
	return report


func _skip_sentence(skip: String) -> String:
	if skip == PlannerScript.SKIP_NO_MANIFEST:
		if _build["has_contents"]:
			return "The project has no project id yet, so this sync removed nothing. This happens when its .storyflow file is read-only: make that file writable, open the project in StoryFlow Editor and sync again."
		# Said once in an editor session: every sync of such a build would say it again.
		if _older_editor_noted:
			return ""
		_older_editor_noted = true
		return OLDER_EDITOR_NOTE
	if skip == PlannerScript.SKIP_INVALID_IDS:
		return "The build lists a script with a missing or repeated id, so this sync removed nothing. Export it again from StoryFlow Editor."
	if skip == PlannerScript.SKIP_PATH_OUTSIDE_BUILD:
		return "The build lists a file outside its build folder, so this sync removed nothing. Export it again from StoryFlow Editor."
	return "The build is older than the last one synced, so this sync removed nothing."


## Put back the record the output folder held before the import, which the importer rewrites for a
## build it can read: a sync that reconciles nothing keeps the record as the last reconciled sync
## wrote it.
func _keep_previous_record(output_dir: String) -> void:
	var meta := ImporterScript._read_import_meta(output_dir)
	var changed := false
	for key in ImporterScript.RECORD_KEYS:
		if not _previous_meta.has(key):
			changed = meta.erase(key) or changed
		elif not meta.has(key) or typeof(meta[key]) != typeof(_previous_meta[key]) or meta[key] != _previous_meta[key]:
			meta[key] = _previous_meta[key]
			changed = true
	if changed:
		ImporterScript.write_import_meta(output_dir, meta)


## Where [param entry]'s file is now. A character has none: it is data inside characters.json, always
## in place. Godot finds a file by its path, so one moved by hand is MISSING at its recorded path.
static func _location_of(entry: Dictionary, output_dir: String) -> int:
	var file: String = entry["file"]
	if file.is_empty():
		return PlannerScript.Location.INSIDE
	if not _is_inside(file, output_dir):
		return PlannerScript.Location.OUTSIDE
	if not FileAccess.file_exists(file):
		return PlannerScript.Location.MISSING
	return PlannerScript.Location.INSIDE


## The MD5 of each media file the build lists and holds, by its contents.media path. A path outside
## the build is never read: the planner refuses the build for it.
func _media_hashes(build_dir: String) -> Dictionary:
	var hashes := {}
	for path in _build["media"]:
		var file := build_dir.path_join(path)
		if ImporterScript._stays_inside(path) and FileAccess.file_exists(file):
			var md5 := FileAccess.get_md5(file)
			if not md5.is_empty():
				hashes[path] = md5
	return hashes


## The first script the contents list that the import did not read and parse, or an empty string.
func _first_unread_script(project) -> String:
	for listed_script in _build["scripts"]:
		if not project.scripts.has(listed_script["path"].trim_suffix(".json")):
			return listed_script["path"]
	return ""


## The content folder of the StoryFlow Editor project [param build_dir] was exported from, found as
## the importer finds the images it uses in place, or an empty string.
static func _content_folder_beside(build_dir: String) -> String:
	var project_dir := ProjectSettings.globalize_path(build_dir).replace("\\", "/").simplify_path().get_base_dir()
	var content := ImporterScript._find_entry(project_dir, "content")
	return "" if content.is_empty() else project_dir.path_join(content)


static func _key(kind: String, identity: String) -> String:
	return kind + "|" + identity.to_lower()


## Each item's file as the import's own record lists it: a script's by its id and a media copy's by
## its media path, under [method _key].
static func _written_files(meta: Dictionary) -> Dictionary:
	var written := {}
	var owned = meta.get("owned_files")
	if owned is Array:
		for entry in owned:
			if entry is Dictionary and entry.get("kind") is String and entry.get("identity") is String \
					and entry.get("file") is String and not entry["file"].is_empty():
				written[_key(entry["kind"], entry["identity"])] = entry["file"]
	return written


## The plan's record with each item's file as the import left it: the file it wrote for a script or a
## medium, none for a character. An item the import wrote nothing for, such as an image used in place,
## is not recorded. Media held and gone from the build keep their entries as they are.
func _record_entries(plan: Dictionary, written: Dictionary) -> Array:
	var entries: Array = []
	for planned: Dictionary in plan["new_owned"]:
		var entry := planned.duplicate()
		var key := _key(entry["kind"], entry["identity"])
		if entry["kind"] == KIND_CHARACTER:
			entry["file"] = ""
		elif _in_build.has(key) and not entry["pending"]:
			if not written.has(key):
				continue
			entry["file"] = written[key]
		entries.append(entry)
	return entries


## What may go: [code]{ entry, why }[/code] for each file of an item gone from the build and of a kept
## copy, and for each old file a moved item left where the import did not write it again.
func _candidates(plan: Dictionary, written: Dictionary) -> Array:
	var candidates: Array = []
	for entry: Dictionary in plan["removals"]:
		if entry["file"].is_empty():
			continue
		var why := "%s was deleted in StoryFlow Editor" % entry["source_path"]
		if _in_build.has(_key(entry["kind"], entry["identity"])):
			why = "it is an older copy of an item the build has elsewhere"
		candidates.append({"entry": entry, "why": why})
	for move: Dictionary in plan["moves"]:
		var entry: Dictionary = move["entry"]
		if entry["file"].is_empty():
			continue
		var media: bool = entry["kind"] == KIND_MEDIA
		var now = written.get(_key(entry["kind"], move["to"] if media else entry["identity"]))
		if now == null or _canonical(now) != _canonical(entry["file"]):
			var why := "%s %s %s in StoryFlow Editor" % [entry["source_path"], "was renamed to" if media else "moved to", move["to"]]
			candidates.append({"entry": entry, "why": why})
	return candidates


## The files a sync never removes, canonical: the new record's, every file the import wrote (a current
## item's, and every copy a current media path flattens to) and every image used in place, before the
## import and after it.
func _protected_files(entries: Array, written: Dictionary, meta: Dictionary) -> Dictionary:
	var files := {}
	for entry in entries:
		if not entry["file"].is_empty():
			files[_canonical(entry["file"])] = true
	for file in written.values():
		files[_canonical(file)] = true
	for in_place in [meta.get("in_place_images"), _previous_meta.get("in_place_images")]:
		if in_place is Dictionary:
			for file in in_place.values():
				if file is String:
					files[_canonical(file)] = true
	return files


## Take each candidate's file to the trash, once whichever entries name it, with its .import, then
## prune the folders that emptied. A file another item has, the user's own or one already gone is not
## this sync's to remove, and leaves the record; one where a sync never writes a file of its kind
## leaves it too, listed. A media copy something of the project names, every media copy when one of
## the files that could name it can't be read, and a file the trash refuses are kept. Returns the
## entries of what was kept, pending.
func _remove(candidates: Array, protected: Dictionary, output_dir: String, report: Dictionary) -> Array:
	var by_file := {}
	var left_alone := {}
	for candidate in candidates:
		var entry: Dictionary = candidate["entry"]
		var file: String = entry["file"]
		var key := _canonical(file)
		if protected.has(key) or _in_content_folder(file) or not _is_inside(file, output_dir) or not FileAccess.file_exists(file):
			continue
		if not _is_where_syncs_write(entry, output_dir):
			# A damaged or hand-merged record named it: never a sync's to remove
			if not left_alone.has(key):
				left_alone[key] = true
				report["kept"].append("Kept %s: %s, but a sync never writes a file of its kind there, so it leaves it alone." % [file, candidate["why"]])
			continue
		if by_file.has(key):
			by_file[key]["entries"].append(entry)
		else:
			by_file[key] = {"file": file, "why": candidate["why"], "entries": [entry], "media": false}
		if entry["kind"] == KIND_MEDIA:
			by_file[key]["media"] = true

	# Scripts are found by path strings, which aliases and the launch filter take care of: only media
	# are looked for in the project's files.
	var media: Array = []
	for item in by_file.values():
		if item["media"]:
			media.append(item["file"])
	var scan := _users_of(media) if not media.is_empty() else {"users": {}, "unreadable": ""}
	var unreadable: String = scan["unreadable"]

	var kept: Array = []
	var emptied: Array = []
	for item in by_file.values():
		var file: String = item["file"]
		var blocker := ""
		var using: Array = scan["users"].get(file, [])
		if item["media"] and not unreadable.is_empty():
			blocker = "%s can't be read, so the sync can't tell what uses it" % unreadable
		elif not using.is_empty():
			blocker = _still_use(using)
		else:
			var error: int = trash.call(ProjectSettings.globalize_path(file))
			if error == OK and not FileAccess.file_exists(file):
				_trash_import_file(file)
				report["removed"].append("Moved %s to the trash: %s." % [file, item["why"]])
				emptied.append(file.get_base_dir())
				continue
			blocker = "moving it to the trash failed (%s)" % error_string(FAILED if error == OK else error)
		report["kept"].append("Kept %s: %s, but %s." % [file, item["why"], blocker])
		for entry: Dictionary in item["entries"]:
			var pending := entry.duplicate()
			pending["pending"] = true
			kept.append(pending)
	_prune(emptied, output_dir)
	return kept


## The .import Godot keeps beside an imported file goes to the trash with it.
static func _trash_import_file(file: String) -> void:
	var sidecar := file + ".import"
	if not FileAccess.file_exists(sidecar):
		return
	var error: int = trash.call(ProjectSettings.globalize_path(sidecar))
	if error != OK:
		push_warning("StoryFlow: %s went to the trash but its .import file could not (%s)" % [file, error_string(error)])


## What in the project names each of [param files] by its res:// path or by the uid its .import gives
## it: the scenes, resources and scripts (.tscn, .tres, .gd) and project.godot, outside folders whose
## name starts with a dot, such as Godot's .godot. The output folder is looked in: a scene the user
## keeps there still uses what it names, and with the output folder set to res:// it holds every
## scene. Returns [code]{ users, unreadable }[/code]: file -> the paths naming it, and the first file
## or folder that could not be read, or an empty string. When one could not be read, what uses the
## files can't be told.
static func _users_of(files: Array) -> Dictionary:
	var users := {}
	var paths := {}
	var uids := {}
	for file in files:
		users[file] = []
		paths[file] = ProjectSettings.localize_path(ProjectSettings.globalize_path(file).replace("\\", "/"))
		uids[file] = ""
		var import_file: String = file + ".import"
		if FileAccess.file_exists(import_file):
			var uid = _uid_in(read_text.call(import_file))
			if uid == null:
				return {"users": users, "unreadable": import_file}
			uids[file] = uid
	var unreadable: Array = []
	var candidates := _text_files("res://", unreadable)
	if not unreadable.is_empty():
		return {"users": users, "unreadable": unreadable[0]}
	for path in candidates:
		var text = read_text.call(path)
		if text == null:
			return {"users": users, "unreadable": path}
		for file in files:
			if text.findn(paths[file]) != -1 or (not uids[file].is_empty() and text.find(uids[file]) != -1):
				users[file].append(path)
	return {"users": users, "unreadable": ""}


## The uid an .import file's [param text] gives, an empty string when it gives none, or null when the
## file could not be read or parsed.
static func _uid_in(text) -> Variant:
	if text == null:
		return null
	var config := ConfigFile.new()
	if config.parse(text) != OK:
		return null
	var uid = config.get_value("remap", "uid", "")
	return uid if uid is String else ""


## Every file in [param folder] and the folders in it that could name a media copy: scenes, resources
## and scripts (.tscn, .tres, .gd) and project.godot, but none in a folder whose name starts with a
## dot. A folder that can't be opened is added to [param unreadable].
static func _text_files(folder: String, unreadable: Array) -> Array:
	var found: Array = []
	var dir := DirAccess.open(folder)
	if dir == null or dir.list_dir_begin() != OK:
		unreadable.append(folder)
		return found
	var name := dir.get_next()
	while name != "":
		if not name.begins_with("."):
			var path := folder.path_join(name)
			if dir.current_is_dir():
				found.append_array(_text_files(path, unreadable))
			elif name.get_extension().to_lower() in ["tscn", "tres", "gd"] or name == "project.godot":
				found.append(path)
		name = dir.get_next()
	dir.list_dir_end()
	return found


## The text of the file at [param path], or null when it can't be read.
static func _read_text(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	var error := file.get_error()
	file.close()
	return text if error == OK or error == ERR_FILE_EOF else null


## True when [param entry]'s file is where a sync writes a file of its kind: a script's is a .json in
## [param output_dir] whose name is no sidecar's, and a media copy's sits in the output folder's
## images, audio or media folder. Nothing else a record names is ever removed.
static func _is_where_syncs_write(entry: Dictionary, output_dir: String) -> bool:
	var file: String = entry["file"]
	if entry["kind"] == KIND_SCRIPT:
		return _is_inside(file, output_dir) and file.get_extension().to_lower() == "json" \
			and not (file.get_file().to_lower() in SIDECARS)
	if entry["kind"] == KIND_MEDIA:
		var folder := _canonical(file.get_base_dir())
		return ["images", "audio", "media"].any(func(kind_folder): return folder == _canonical(output_dir.path_join(kind_folder)))
	return false


## "A still uses it", "A and B still use it", "A, B and C still use it".
static func _still_use(users: Array) -> String:
	if users.size() == 1:
		return "%s still uses it" % users[0]
	return "%s and %s still use it" % [", ".join(PackedStringArray(users.slice(0, -1))), users[-1]]


## Remove each of [param folders] that is empty now, deepest first, and each emptied folder above it,
## inside [param output_dir] and never the output folder itself.
static func _prune(folders: Array, output_dir: String) -> void:
	var starts := folders.duplicate()
	starts.sort_custom(func(a, b): return _canonical(a).length() > _canonical(b).length())
	for start in starts:
		var folder := ProjectSettings.globalize_path(start).replace("\\", "/").simplify_path()
		while _is_inside(folder, output_dir) and _is_empty_folder(folder):
			if DirAccess.remove_absolute(folder) != OK:
				break
			folder = folder.get_base_dir()


static func _is_empty_folder(folder: String) -> bool:
	var dir := DirAccess.open(folder)
	if dir == null:
		return false
	dir.include_hidden = true
	dir.list_dir_begin()
	var empty := dir.get_next() == ""
	dir.list_dir_end()
	return empty


func _in_content_folder(file: String) -> bool:
	return not _content_dir.is_empty() and _is_inside(file, _content_dir)


## True when [param path] is inside [param folder], never the folder itself, compared as the
## localization step compares folders: after globalize_path and simplify_path, ignoring case.
static func _is_inside(path: String, folder: String) -> bool:
	var prefix := _canonical(folder)
	if not prefix.ends_with("/"):
		prefix += "/"
	return _canonical(path).begins_with(prefix)


## [param path] spelled one way for comparing: absolute, forward slashes, simplified and in lower
## case. The slashes are turned before simplify_path, which leaves a drive's own backslash as it is
## (C:\Games\out/scripts would keep "C:\").
static func _canonical(path: String) -> String:
	return ProjectSettings.globalize_path(path).replace("\\", "/").simplify_path().to_lower()


## A line for each alias this sync added or changed.
static func _add_alias_lines(report: Dictionary, aliases: Dictionary, previous, what: String, item: String) -> void:
	for from in aliases:
		var before = previous.get(from) if previous is Dictionary else null
		if not (before is String and before == aliases[from]):
			report["aliased"].append("Aliased the old %s %s to %s, so anything still naming it finds the moved %s. Update those names when you can." % [what, from, aliases[from], item])


## Log the report, the plugin's way: what was kept as a warning, the rest as lines of the Output log.
static func _log(report: Dictionary) -> void:
	if not report["not_reconciled"].is_empty():
		print("StoryFlow: " + report["not_reconciled"])
	for key in ["removed", "released", "aliased"]:
		for line in report[key]:
			print("StoryFlow: " + line)
	for line in report["kept"]:
		push_warning("StoryFlow: " + line)
