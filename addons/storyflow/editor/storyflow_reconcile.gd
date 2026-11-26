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
##
## Syncs from before the ownership record left files no sync can attribute. Each reconciling sync
## counts them ([method find_leftovers]) and names the dock's Clean Up Leftovers, which previews them
## ([method preview_leftovers]), cleans up those the user ticks the way a sync removes its own files
## ([method clean_up_leftovers]) and leaves the rest alone from then on
## ([method leave_leftovers_alone]).

const ImporterScript := preload("res://addons/storyflow/editor/storyflow_importer.gd")
const PlannerScript := preload("res://addons/storyflow/editor/storyflow_reconcile_planner.gd")

const KIND_SCRIPT := PlannerScript.KIND_SCRIPT
const KIND_CHARACTER := PlannerScript.KIND_CHARACTER
const KIND_MEDIA := PlannerScript.KIND_MEDIA

const OLDER_EDITOR_NOTE := "This build comes from an older StoryFlow Editor, so syncs only add and update files. A newer StoryFlow Editor enables cleanup: syncs then also remove files that were moved or deleted."

## The dock's command for the leftovers, as its button shows it.
const CLEAN_UP_COMMAND := "Clean Up Leftovers..."

## Why a leftover is one, in the clean up's lines.
const LEFT_BEHIND := "an earlier sync left it behind"

## The folders of the output folder a sync copies media into, each kind's flattened to its file name.
const MEDIA_FOLDERS: Array[String] = ["images", "audio", "media"]

## The folders Clean Up Leftovers never searches, whatever the output folder: the project's add-ons,
## StoryFlow Editor's plugin among them, and Godot's own .godot.
const NEVER_SEARCHED: Array[String] = ["res://addons", "res://.godot"]

## Moves the file at an absolute path to the system's trash and answers OK when it did:
## OS.move_to_trash, which tests stand in for.
static var trash: Callable = OS.move_to_trash

## Answers the text of a file of the project, or null when it can't be read, for the check of what
## uses a media copy and for telling and pairing leftover scripts: FileAccess, which tests stand in
## for.
static var read_text: Callable = _read_text

## Set once this editor session has said that a newer StoryFlow Editor enables cleanup.
static var _older_editor_noted := false

## The metadata the output folder held before the import.
var _previous_meta: Dictionary = {}
## The build, as the planner reads it.
var _build: Dictionary = {}
## The media paths the build lists that it holds no readable file for, in its order.
var _missing_media: Array = []
## Each item of the build by [method _key], used as a set.
var _in_build: Dictionary = {}
## The content folder of the StoryFlow Editor project beside the build, or an empty string.
var _content_dir: String = ""


## Plan the cleanup after [param importer] imported [param build_dir] into [param output_dir] as
## [param project], then carry it out with [method apply]. Returns the report:
## [code]{ moved, removed, kept, released, aliased, not_reconciled, media_held, leftovers }[/code],
## each a list of sentences but [code]not_reconciled[/code], why this sync removed nothing (empty when
## it reconciled, or when it said so before), [code]media_held[/code], why it neither moved nor
## removed media while it reconciled the rest (empty when media were not held), and
## [code]leftovers[/code], a count.
##
## Nothing runs when the build and output folders are the same folder, as on every launch, and the
## record stays as it was. An import with errors removes nothing and leaves the record as the
## importer kept it. A build the planner skips, one that lists its contents without
## character-index.json or data-assets.json, one whose skippedSources lists files StoryFlow Editor
## could not read and one lacking a script its contents list remove nothing and keep the record as
## the last reconciled sync wrote it.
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
	if contents["has_contents"]:
		# Every export that lists its contents writes both before project.json: without one the build
		# would read as having no characters or no Data Assets
		var missing := PackedStringArray()
		for sidecar in ["character-index.json", "data-assets.json"]:
			if not FileAccess.file_exists(build_dir.path_join(sidecar)):
				missing.append(sidecar)
		if not missing.is_empty():
			_keep_previous_record(output_dir)
			return _not_reconciled(report, "The build is incomplete, so this sync removed nothing: %s %s missing. Export again from StoryFlow Editor." % [
				" and ".join(missing), "is" if missing.size() == 1 else "are"])
		# What StoryFlow Editor could not read is missing from the build, so its items would read as deleted
		var skipped: Array = contents["skipped_sources"]
		if not skipped.is_empty():
			_keep_previous_record(output_dir)
			if skipped.size() == 1:
				return _not_reconciled(report, "StoryFlow Editor skipped %s because it could not read it, so this sync removed nothing. Fix that file in StoryFlow Editor, then sync again." % skipped[0])
			return _not_reconciled(report, "StoryFlow Editor skipped %s and %s because it could not read them, so this sync removed nothing. Fix them in StoryFlow Editor, then sync again." % [
				skipped[0], _more_files(skipped.size() - 1, "file")])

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
	var hashes := _media_hashes(build_dir)
	_missing_media = _build["media"].filter(func(path): return not hashes.has(path))
	var plan := PlannerScript.plan(_previous_meta, _build, _location_of.bind(output_dir), hashes)
	if plan["skip"].is_empty():
		var unread := _first_unread_script(project)
		if not unread.is_empty():
			_keep_previous_record(output_dir)
			return _not_reconciled(report, "The build is incomplete, so this sync removed nothing: %s is missing or can't be read. Sync again once StoryFlow Editor has finished exporting." % unread)
	return apply(plan, output_dir)


## Carry out [param plan], made by [method after_import] from what the import read, in
## [param output_dir]: remove what it removes and the folders that emptied, keep what can't go and
## write the record, the plan's with the files the import wrote and every file kept, pending, and
## what Clean Up Leftovers leaves alone ([method _left_alone_after]). A sync that reconciled counts
## the leftovers it leaves ([method find_leftovers]). A skipped plan puts back the record the output
## folder held before the import. Returns the report.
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
		if plan["media_held"]:
			report["media_held"] = _media_held_sentence()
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
	_set_left_alone(meta, _still_left_alone(_left_alone_after(plan), _entry_files(entries)))
	ImporterScript.write_import_meta(output_dir, meta)
	_add_alias_lines(report, plan["script_aliases"], _previous_meta.get("script_aliases"), "script path", "script")
	_add_alias_lines(report, plan["character_aliases"], _previous_meta.get("character_aliases"), "character key", "character")
	if not plan["switched_project"]:
		# Once the record lists what this sync keeps
		report["leftovers"] = find_leftovers(output_dir).size()
	_log(report)
	return report


static func _new_report() -> Dictionary:
	return {"moved": [], "removed": [], "kept": [], "released": [], "aliased": [], "not_reconciled": "",
		"media_held": "", "leftovers": 0}


## Why this sync neither moved nor removed media: the build holds none, or a media file it lists is
## not in it. StoryFlow Editor lists a medium whose file is missing from its project, so one broken
## reference holds every media cleanup, and the sentence names it.
func _media_held_sentence() -> String:
	if _build["data_only"]:
		return "Media were neither moved nor removed: the build was exported with Data Only (Skip Assets), so it holds no media."
	if _missing_media.size() == 1:
		return "Media were neither moved nor removed: %s is listed in the build but isn't in it, as happens when its file is missing from the StoryFlow Editor project. Fix that reference in StoryFlow Editor, then sync again." % _missing_media[0]
	return "Media were neither moved nor removed: %s and %s are listed in the build but aren't in it, as happens when their files are missing from the StoryFlow Editor project. Fix those references in StoryFlow Editor, then sync again." % [
		_missing_media[0], _more_files(_missing_media.size() - 1, "media file")]


## "1 more file", "2 more files": [param count] more of [param noun].
static func _more_files(count: int, noun: String) -> String:
	return "%d more %s" % [count, noun if count == 1 else noun + "s"]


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
		elif entry["kind"] == KIND_MEDIA:
			# A medium leaves the build when nothing uses it, though its file may still be in the project
			why = "nothing in StoryFlow Editor uses %s any more" % entry["source_path"]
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
## it: the scenes, resources and scripts (.tscn, .tres, .gd, .cs) and project.godot, outside folders
## whose name starts with a dot, such as Godot's .godot. The output folder is looked in: a scene the
## user keeps there still uses what it names, and with the output folder set to res:// it holds
## every scene. Returns [code]{ users, unreadable }[/code]: file -> the paths naming it, and the first
## file or folder that could not be read, or an empty string. When one could not be read, what uses
## the files can't be told.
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
## and scripts (.tscn, .tres, .gd, .cs) and project.godot, but none in a folder whose name starts with
## a dot. A folder that can't be opened is added to [param unreadable].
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
			elif name.get_extension().to_lower() in ["tscn", "tres", "gd", "cs"] or name == "project.godot":
				found.append(path)
		name = dir.get_next()
	dir.list_dir_end()
	return found


## The text of the file at [param path], or null when it can't be read. get_as_text answers no text
## for a read cut short, and its seek back clears the error, so a file that holds bytes but gives no
## text can't be read, unless all it holds is the UTF-8 byte order mark an editor saves an empty file
## with.
static func _read_text(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	var length := file.get_length()
	var unread := text.is_empty() and length > 0 \
		and not (length == 3 and file.get_buffer(3) == PackedByteArray([0xEF, 0xBB, 0xBF]))
	file.close()
	return null if unread else text


## True when [param entry]'s file is where a sync writes a file of its kind: a script's is a .json in
## [param output_dir] that is no sidecar at its root, told as the importer's sweep tells one
## (StoryFlowImporter.is_sidecar), and a media copy's sits in the output folder's images, audio or
## media folder. Nothing else a record names is ever removed.
static func _is_where_syncs_write(entry: Dictionary, output_dir: String) -> bool:
	var file: String = entry["file"]
	if entry["kind"] == KIND_SCRIPT:
		var at_root := _canonical(file.get_base_dir()) == _canonical(output_dir)
		return _is_inside(file, output_dir) and file.get_extension().to_lower() == "json" \
			and not (at_root and ImporterScript.is_sidecar(file.get_file()))
	if entry["kind"] == KIND_MEDIA:
		var folder := _canonical(file.get_base_dir())
		return MEDIA_FOLDERS.any(func(kind_folder): return folder == _canonical(output_dir.path_join(kind_folder)))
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
	for key in ["not_reconciled", "media_held"]:
		if not report[key].is_empty():
			print("StoryFlow: " + report[key])
	for key in ["removed", "released", "aliased"]:
		for line in report[key]:
			print("StoryFlow: " + line)
	for line in report["kept"]:
		push_warning("StoryFlow: " + line)
	if report["leftovers"] > 0:
		print("StoryFlow: " + leftovers_note(report["leftovers"]))


# =============================================================================
# Leftovers of syncs from before the ownership record
# =============================================================================

## What a reconciling sync says of the [param count] leftovers it counts, naming the command that
## cleans them up as the dock shows it, and the dock as its tab reads.
static func leftovers_note(count: int) -> String:
	if count == 1:
		return "Earlier syncs left 1 file that no sync tracks. To review it, press %s in the StoryFlow dock." % CLEAN_UP_COMMAND
	return "Earlier syncs left %d files that no sync tracks. To review them, press %s in the StoryFlow dock." % [count, CLEAN_UP_COMMAND]


## What syncs from before the ownership record left in [param output_dir], which no sync can
## attribute: every StoryFlow Editor script file anywhere in it ([method _script_in]) that is no sidecar at
## its root and that the contents list of the build the last sync published does not name, then,
## when the output folder is a dedicated one, every file in its images, audio and media folders that
## no current media path flattens to. Neither is a file the record holds or leaves alone or an image
## used in place, and none is ever where a sync never writes a file of its kind.
##
## An output folder that is res://, holds res:// or holds StoryFlow Editor's project, its content
## folder with it, is no dedicated one: its images, audio and media folders can be the user's own art,
## which nothing tells from a sync's copies, so no media there is ever a leftover.
##
## Each is [code]{ kind, file, path, paired_with, used_by, unreadable }[/code], scripts then media,
## each kind by [code]path[/code], the file's path in the output folder. The last three are left empty
## here: see [method preview_leftovers].
##
## Never any other JSON, a hidden file, Godot's .import and .uid files, anything in res://addons or
## .godot or in StoryFlow Editor's content folder, nor anything in a folder below the output folder
## that holds project.json, the metadata or a .storyflow file: another sync's output folder, a build
## folder or a StoryFlow Editor project. None when the output folder has no metadata or no contents
## list that can be read: nothing then tells what is current ([method why_leftovers_are_unknown]).
## Every reconciling sync counts them: it reads the metadata, project.json and the text of each .json
## it would list, never a current script and never a resource.
static func find_leftovers(output_dir: String) -> Array[Dictionary]:
	var leftovers: Array[Dictionary] = []
	var meta := ImporterScript._read_import_meta(output_dir)
	var contents := _published_contents(output_dir)
	if meta.is_empty() or not contents["has_contents"] or not contents["error"].is_empty() or _never_searched(output_dir):
		return leftovers
	# What a sync accounts for, by file: the current scripts and what the record holds or leaves alone
	var held := _held_files(meta)
	for listed_script in contents["scripts"]:
		held[_canonical(output_dir.path_join(listed_script["path"]))] = true
	# The file name of each copy a current media path flattens to, those used in place included
	var flattened := {}
	var media_paths: Array = contents["media"].duplicate()
	var in_place = meta.get("in_place_images")
	if in_place is Dictionary:
		media_paths.append_array(in_place.keys())
	for media_path in media_paths:
		if media_path is String:
			flattened[media_path.replace("\\", "/").get_file().to_lower()] = true

	var scripts: Array = []
	var projects: Array = []
	_walk(output_dir, "", scripts, projects)
	var media: Array = []
	if projects.is_empty() and not _holds_the_project(output_dir):
		for kind_folder in MEDIA_FOLDERS:
			for name in _media_files(output_dir.path_join(kind_folder)):
				if not flattened.has(name.to_lower()):
					media.append(kind_folder.path_join(name))
	for found in [[KIND_SCRIPT, scripts], [KIND_MEDIA, media]]:
		var relatives: Array = found[1]
		relatives.sort()
		for relative in relatives:
			var file: String = output_dir.path_join(relative)
			if held.has(_canonical(file)) or not _is_where_syncs_write({"kind": found[0], "file": file}, output_dir):
				continue
			if found[0] == KIND_SCRIPT and _script_in(read_text.call(file)).is_empty():
				continue
			leftovers.append({"kind": found[0], "file": file, "path": relative, "paired_with": "", "used_by": [], "unreadable": ""})
	return leftovers


## Why Clean Up Leftovers can't tell what in [param output_dir] is a leftover, or an empty string
## when it can or no sync wrote there: the last sync came from an older StoryFlow Editor, whose build
## lists no contents, or its contents list can't be read. Either way nothing tells the current files
## from the rest until a sync from a newer StoryFlow Editor.
static func why_leftovers_are_unknown(output_dir: String) -> String:
	if ImporterScript._read_import_meta(output_dir).is_empty():
		return ""
	var contents := _published_contents(output_dir)
	if not contents["has_contents"]:
		return "The last sync to %s came from an older StoryFlow Editor, so its files can't be told from leftovers. Sync once from a newer StoryFlow Editor, then press %s again." % [output_dir, CLEAN_UP_COMMAND]
	if not contents["error"].is_empty():
		return "The contents list the last sync to %s published can't be read (%s), so its files can't be told from leftovers. Sync again from StoryFlow Editor, then press %s again." % [output_dir, contents["error"], CLEAN_UP_COMMAND]
	return ""


## What Clean Up Leftovers shows before it removes anything: the leftovers in [param output_dir]
## ([method find_leftovers]), each script with the current script it pairs with
## ([code]paired_with[/code], see [method _pair_scripts]) and each media copy with what in the project
## names it ([code]used_by[/code]), or the file that could not be read when that can't be told
## ([code]unreadable[/code]). It reads the leftovers and the project's files, so only the command runs
## it, never a sync.
static func preview_leftovers(output_dir: String) -> Array[Dictionary]:
	var leftovers := find_leftovers(output_dir)
	_pair_scripts(leftovers, output_dir)
	var media: Array = []
	for leftover in leftovers:
		if leftover["kind"] == KIND_MEDIA:
			media.append(leftover["file"])
	if not media.is_empty():
		var scan := _users_of(media)
		for leftover in leftovers:
			if leftover["kind"] == KIND_MEDIA:
				leftover["used_by"] = scan["users"].get(leftover["file"], [])
				leftover["unreadable"] = scan["unreadable"]
	return leftovers


## Clean up the leftovers [param chosen] in [param output_dir], as Clean Up Leftovers does once the
## user confirms. Each that is still a leftover ([method find_leftovers]) goes the way a sync removes a
## file it owns ([method _remove]): to the trash with its .import, a media copy something in the
## project names kept and listed, a file the trash refuses kept and listed, then the folders emptied
## pruned. A removed script that pairs with a current one ([method _pair_scripts]) gets an alias from
## its old path to that script's, in the record's script aliases, so what still names the old path
## finds the current script. One gone since it was found, or no longer a leftover, is left as it is.
## Logs the report and returns it, in a sync's report's shape.
func clean_up_leftovers(chosen: Array, output_dir: String) -> Dictionary:
	var report := _new_report()
	var now := {}
	for leftover in find_leftovers(output_dir):
		now[_key(leftover["kind"], _canonical(leftover["file"]))] = leftover
	var targets: Array = []
	var candidates: Array = []
	for leftover in chosen:
		var key := _key(str(leftover.get("kind")), _canonical(str(leftover.get("file"))))
		if now.has(key):
			targets.append(now[key])
			candidates.append({"entry": {"kind": now[key]["kind"], "file": now[key]["file"]}, "why": LEFT_BEHIND})
			now.erase(key)
	if targets.is_empty():
		_log(report)
		return report

	_pair_scripts(targets, output_dir)
	var meta := ImporterScript._read_import_meta(output_dir)
	_remove(candidates, _held_files(meta), output_dir, report)
	var current := {}
	for listed_script in _published_contents(output_dir)["scripts"]:
		current[listed_script["path"].trim_suffix(".json").to_lower()] = true
	var before := PlannerScript._aliases_of(meta.get("script_aliases"))
	var aliases := before.duplicate()
	for target in targets:
		if target["kind"] == KIND_SCRIPT and not target["paired_with"].is_empty() and not FileAccess.file_exists(target["file"]):
			_alias_to(aliases, target["path"].trim_suffix(".json"), target["paired_with"], current)
	if aliases != before:
		meta["script_aliases"] = aliases
		if ImporterScript.write_import_meta(output_dir, meta) == OK:
			_add_alias_lines(report, aliases, before, "script path", "script")
		else:
			report["aliased"].append("Could not write %s, so the old paths of the removed scripts find nothing. Update what names them to the paths they have now." % output_dir.path_join(ImporterScript.IMPORT_META_FILENAME))
	_log(report)
	return report


## Leave the leftovers [param left_alone] in [param output_dir] alone from now on, as the user chose
## in Clean Up Leftovers: the record lists them, so neither a sync's count nor the command offers them
## again. The list lets go of each file the record owns again or that is gone. Written with the
## record, when the list changed and the output folder has one. False when it could not be written.
static func leave_leftovers_alone(left_alone: Array, output_dir: String) -> bool:
	var meta := ImporterScript._read_import_meta(output_dir)
	if meta.is_empty():
		return true
	var before := _left_alone_in(meta)
	var ignored := before.duplicate()
	for leftover in left_alone:
		if leftover.get("file") is String:
			ignored.append(leftover["file"])
	ignored = _still_left_alone(ignored, _entry_files(meta.get("owned_files")))
	if ignored == before:
		return true
	_set_left_alone(meta, ignored)
	return ImporterScript.write_import_meta(output_dir, meta) == OK


## Record in [param aliases] that the old script path [param from] leads to [param to] now, as a sync
## records a move: an alias that led to [param from] follows it to [param to], a path a current script
## has ([param current], folded) never leads elsewhere, since a lookup finds the real script first,
## and no alias leads to its own path.
static func _alias_to(aliases: Dictionary, from: String, to: String, current: Dictionary) -> void:
	if current.has(from.to_lower()):
		return
	for old_path in aliases:
		if aliases[old_path].to_lower() == from.to_lower():
			aliases[old_path] = to
	aliases[from] = to
	for old_path in aliases.keys():
		if aliases[old_path] == old_path:
			aliases.erase(old_path)


## Pair each leftover script of [param leftovers] with the current script it is an older copy of:
## the one current script it shares a node id other than the start's "0" with, as a script moved in
## StoryFlow Editor keeps its node ids. None when it shares node ids with two or more, which tells
## neither apart, or when it can't be read. The current scripts are those the contents list names,
## read in [param output_dir]; [code]paired_with[/code] is the key the runtime finds one by.
static func _pair_scripts(leftovers: Array, output_dir: String) -> void:
	if not leftovers.any(func(leftover): return leftover["kind"] == KIND_SCRIPT):
		return
	# Node id -> the current scripts holding it, used as a set
	var holders := {}
	for listed_script in _published_contents(output_dir)["scripts"]:
		for id in _node_ids(output_dir.path_join(listed_script["path"])):
			if not holders.has(id):
				holders[id] = {}
			holders[id][listed_script["path"].trim_suffix(".json")] = true
	for leftover in leftovers:
		if leftover["kind"] != KIND_SCRIPT:
			continue
		var pairs := {}
		for id in _node_ids(leftover["file"]):
			pairs.merge(holders.get(id, {}))
		leftover["paired_with"] = pairs.keys()[0] if pairs.size() == 1 else ""


## The ids of the nodes of the script file [param file], but the start's "0": none when it can't be
## read or is no StoryFlow Editor script.
static func _node_ids(file: String) -> Array:
	var ids: Array = []
	for id in _script_in(read_text.call(file)).get("nodes", {}):
		if str(id) != "0":
			ids.append(str(id))
	return ids


## The StoryFlow Editor script the file text [param text] holds, as StoryFlow Editor exports one: a JSON
## object whose nodes are an object holding node "0", the start. Empty for any other JSON, for text
## that is no JSON and for null, a file that could not be read. The importer itself takes any JSON
## object for a script file, so this is what tells a leftover script from the user's own JSON.
static func _script_in(text) -> Dictionary:
	var json := JSON.new()
	if not text is String or json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var nodes = json.data.get("nodes")
	if not nodes is Dictionary or not nodes.get("0") is Dictionary or nodes["0"].get("type") != "start":
		return {}
	return json.data


## The contents list of the build the last sync published into [param output_dir], its project.json,
## as the importer reads one ([method StoryFlowImporter.read_build_contents]).
static func _published_contents(output_dir: String) -> Dictionary:
	var file := output_dir.path_join("project.json")
	var json := JSON.new()
	if FileAccess.file_exists(file) and json.parse(FileAccess.get_file_as_string(file)) == OK and json.data is Dictionary:
		return ImporterScript.read_build_contents(json.data)
	return ImporterScript.read_build_contents({})


## The files [param meta]'s record holds or leaves alone and the images used in place, canonical,
## used as a set.
static func _held_files(meta: Dictionary) -> Dictionary:
	var files := {}
	for file in _entry_files(meta.get("owned_files")) + _left_alone_in(meta):
		files[_canonical(file)] = true
	var in_place = meta.get("in_place_images")
	if in_place is Dictionary:
		for file in in_place.values():
			if file is String:
				files[_canonical(file)] = true
	return files


## Walk the folder [param relative] of [param output_dir] (empty for the output folder) and below:
## the path in the output folder of every .json file goes into [param scripts], and every folder that
## is StoryFlow Editor's project, its .storyflow file beside its content folder, into
## [param projects]. Nothing in a hidden folder or one never searched ([constant NEVER_SEARCHED]),
## in a project's content folder, or in a folder below the output folder that holds project.json, the
## metadata or a .storyflow file, which is another sync's output folder, a build folder or a StoryFlow
## Editor project.
static func _walk(output_dir: String, relative: String, scripts: Array, projects: Array) -> void:
	var folder_path := output_dir if relative.is_empty() else output_dir.path_join(relative)
	if _never_searched(folder_path):
		return
	var dir := DirAccess.open(folder_path)
	if dir == null:
		return
	var files: Array = []
	var folders: Array = []
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not name.begins_with("."):
			if dir.current_is_dir():
				folders.append(name)
			else:
				files.append(name)
		name = dir.get_next()
	dir.list_dir_end()
	var editor_project := files.any(func(file_name): return file_name.get_extension().to_lower() == "storyflow") \
		and folders.any(func(folder): return folder.to_lower() == "content")
	if editor_project:
		projects.append(folder_path)
	if not relative.is_empty() and files.any(_marks_a_project):
		return
	for file_name in files:
		if file_name.get_extension().to_lower() == "json":
			scripts.append(relative.path_join(file_name))
	for folder in folders:
		if not (editor_project and folder.to_lower() == "content"):
			_walk(output_dir, relative.path_join(folder), scripts, projects)


## True when [param output_dir] is res:// or holds it: the whole Godot project, the user's own art
## with it.
static func _holds_the_project(output_dir: String) -> bool:
	return _canonical(output_dir) == _canonical("res://") or _is_inside("res://", output_dir)


## True when [param folder] is one Clean Up Leftovers never searches ([constant NEVER_SEARCHED]) or is
## inside one, however it is spelled.
static func _never_searched(folder: String) -> bool:
	return NEVER_SEARCHED.any(func(place): return _canonical(folder) == _canonical(place) or _is_inside(folder, place))


## True for the name of a file only a sync's output folder, a build folder or a StoryFlow Editor
## project holds: project.json, the metadata or a .storyflow file.
static func _marks_a_project(file_name: String) -> bool:
	return file_name.to_lower() in ["project.json", ImporterScript.IMPORT_META_FILENAME] \
		or file_name.get_extension().to_lower() == "storyflow"


## The names of the files in [param folder] a sync may have copied there: none hidden, no script file,
## and not Godot's .import and .uid files, which follow their file.
static func _media_files(folder: String) -> Array:
	var names: Array = []
	var dir := DirAccess.open(folder)
	if dir == null:
		return names
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and not name.begins_with(".") \
				and not (name.get_extension().to_lower() in ["json", "import", "uid"]):
			names.append(name)
		name = dir.get_next()
	dir.list_dir_end()
	return names


## What Clean Up Leftovers leaves alone after this sync: what it left alone before and, when the folder
## switched projects, every file the previous project's record held, which stays where it is and is
## never this project's leftover.
func _left_alone_after(plan: Dictionary) -> Array:
	var ignored := _left_alone_in(_previous_meta)
	if plan["switched_project"]:
		ignored.append_array(_entry_files(_previous_meta.get("owned_files")))
	return ignored


## [param ignored] without the files the record owns ([param owned]), files that are gone and second
## spellings of one file.
static func _still_left_alone(ignored: Array, owned: Array) -> Array:
	var skip := {}
	for file in owned:
		skip[_canonical(file)] = true
	var still: Array = []
	for file in ignored:
		if not skip.has(_canonical(file)) and FileAccess.file_exists(file):
			skip[_canonical(file)] = true
			still.append(file)
	return still


## The file of each of a record's [param entries] that has one, read without ever failing.
static func _entry_files(entries) -> Array:
	var files: Array = []
	if entries is Array:
		for entry in entries:
			if entry is Dictionary and entry.get("file") is String and not entry["file"].is_empty():
				files.append(entry["file"])
	return files


## The files [param meta] says Clean Up Leftovers leaves alone.
static func _left_alone_in(meta: Dictionary) -> Array:
	var ignored: Array = []
	var listed = meta.get("ignored_leftovers")
	if listed is Array:
		for file in listed:
			if file is String and not file.is_empty():
				ignored.append(file)
	return ignored


static func _set_left_alone(meta: Dictionary, ignored: Array) -> void:
	if ignored.is_empty():
		meta.erase("ignored_leftovers")
	else:
		meta["ignored_leftovers"] = ignored
