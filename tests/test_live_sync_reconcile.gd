extends SceneTree
## What Live Sync leaves in the output folder: the launch filter and the ownership record kept in
## storyflow_import_meta.json.
##
## A launched game reloads the output folder, so a script an earlier sync left there must not come
## back at the next launch. The reload loads only the scripts project.json's contents list names,
## else those the last sync recorded in the metadata, else every script file there as before. The
## metadata is written only after an import with no errors, and a sync of a build that lists its
## contents records what it wrote there, so a later sync can tell its own files from anything else.
##
##   L1 A stale script in the output is not loaded at launch when project.json lists its contents.
##   L2 Nor when only the metadata lists the scripts (a build from an older StoryFlow Editor).
##   L3 With neither list the launch sweeps the folder as before.
##   L4 Scripts inline in project.json still load beside either list.
##   L5 A listed script missing at launch is reported and counted, never replaced by a sweep.
##   L6 A contents list that can't be read falls back to the metadata's list.
##   M1 The metadata is not written after an import with errors.
##   M2 A clean sync of a build with contents records what it wrote: the record keys, each listed
##      script and each media copy, no sidecar and no .import file.
##   M3 An image used in place is never recorded.
##   M4 An older StoryFlow Editor's build, one whose contents can't be read and one with no project
##      id keep the previous record, and the import goes on.
##   M5 Reading a contents list never fails, whatever its shape.
##   M6 The dock writes the metadata only after a sync with no errors, and keeps the record.
##
## Run from the repository root (import first to build the class cache):
##   godot --headless --import
##   godot --headless --script res://tests/test_live_sync_reconcile.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const ImporterScript := preload("res://addons/storyflow/editor/storyflow_importer.gd")
const DockScript := preload("res://addons/storyflow/editor/storyflow_editor_dock.gd")

const META_NAME := "storyflow_import_meta.json"
const SETTINGS_PATH := "res://addons/storyflow/.storyflow_settings.cfg"
const RECORD_KEYS := ["record_version", "project_id", "last_reconciled_export", "owned_files",
	"script_aliases", "character_aliases"]
const PROJECT_ID := "5d0f8a52-3c1e-4b7a-9f26-0c4d8e1b7a93"
const EXPORTED_AT := "2026-11-19T10:00:00.000Z"
const MAIN_ID := "0f1e2d3c4b5a69788796a5b4c3d2e1f0"
const INTRO_ID := "a1b2c3d4e5f60718293a4b5c6d7e8f90"
const OLD_ID := "11112222333344445555666677778888"

var _checks: int = 0
var _failures: int = 0
## Scratch space outside the Godot project.
var _temp_root: String = ""
## Scratch space inside the Godot project, where images are used in place.
var _inside_root: String = ""


func _initialize() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	_temp_root = OS.get_user_data_dir().path_join("sf_live_sync_reconcile_%d" % stamp)
	_inside_root = "res://tests/_live_sync_reconcile_tmp_%d" % stamp
	DirAccess.make_dir_recursive_absolute(_temp_root)

	_test_stale_script_is_not_loaded_with_contents()
	_test_stale_script_is_not_loaded_with_meta_script_paths()
	_test_launch_without_either_list_sweeps()
	_test_inline_scripts_still_load()
	_test_listed_script_missing_at_launch_is_reported()
	_test_unreadable_contents_falls_back_to_the_meta_list()
	_test_meta_is_not_written_after_an_import_with_errors()
	_test_clean_sync_records_what_it_wrote()
	_test_image_used_in_place_is_never_recorded()
	_test_other_builds_keep_the_previous_record()
	_test_reading_contents_never_fails()
	_test_dock_writes_the_meta_only_after_a_clean_sync()

	_rm_rf(_temp_root)
	_rm_rf(_inside_root)

	if _failures == 0:
		print("ALL %d CHECKS PASSED" % _checks)
	else:
		print("%d OF %d CHECKS FAILED" % [_failures, _checks])
	print("Live sync reconcile: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


# =============================================================================
# The launch filter
# =============================================================================

## L1: StoryFlow Editor clears its build before every export, but nothing clears the output, so a
## script deleted in the editor stays there after the next sync.
func _test_stale_script_is_not_loaded_with_contents() -> void:
	var build := _temp("l1/build")
	var out := _temp("l1/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID})
	_sync(build, out)
	_export(build, {"scripts/main.json": MAIN_ID})
	_sync(build, out)
	_check("L1 [setup] the deleted script's file is still in the output",
		FileAccess.file_exists(out.path_join("scripts/old.json")))

	var reloader := ImporterScript.new()
	var project = reloader.load_project_local(out)
	_check("L1 the launch loads only the listed script (got %s)" % [_script_names(project)],
		_script_names(project) == ["scripts/main"])
	_check("L1 the launch reports no errors (got %d)" % reloader.get_error_count(), reloader.get_error_count() == 0)


## L2: a build from an older StoryFlow Editor lists nothing, so the launch takes the list the last
## sync recorded in the metadata.
func _test_stale_script_is_not_loaded_with_meta_script_paths() -> void:
	var build := _temp("l2/build")
	var out := _temp("l2/out")
	_export(build, {"scripts/main.json": "", "scripts/old.json": ""}, [], false)
	_sync(build, out)
	_export(build, {"scripts/main.json": ""}, [], false)
	_sync(build, out)
	_check("L2 [setup] the metadata lists only the current script",
		_read_meta(out).get("script_paths") == ["scripts/main"])

	var reloader := ImporterScript.new()
	var project = reloader.load_project_local(out)
	_check("L2 the launch loads only the script the metadata lists (got %s)" % [_script_names(project)],
		_script_names(project) == ["scripts/main"])
	_check("L2 the launch reports no errors (got %d)" % reloader.get_error_count(), reloader.get_error_count() == 0)


## L3: an output folder with neither list (a build dropped in by hand, or synced before the
## metadata recorded its scripts) loads every script file in it, as before.
func _test_launch_without_either_list_sweeps() -> void:
	var build := _temp("l3/build")
	var out := _temp("l3/out")
	_export(build, {"scripts/main.json": "", "scripts/old.json": ""}, [], false)
	_sync(build, out)
	_export(build, {"scripts/main.json": ""}, [], false)
	_sync(build, out)

	DirAccess.remove_absolute(out.path_join(META_NAME))
	var project = ImporterScript.new().load_project_local(out)
	_check("L3 with no metadata the launch sweeps the folder (got %s)" % [_script_names(project)],
		_script_names(project) == ["scripts/main", "scripts/old"])

	_write_text(out.path_join(META_NAME), JSON.stringify({"output_dir": out}))
	project = ImporterScript.new().load_project_local(out)
	_check("L3 with metadata that lists no scripts the launch sweeps the folder (got %s)" % [_script_names(project)],
		_script_names(project) == ["scripts/main", "scripts/old"])


## L4: project.json can carry scripts inline; they load whichever list names the script files.
func _test_inline_scripts_still_load() -> void:
	var inline := {"scripts": {"Inline": {"nodes": {"0": {"type": "start"}}, "connections": []}}}
	for manifest in [true, false]:
		var label := "with contents" if manifest else "with the metadata's list"
		var build := _temp("l4_%s/build" % manifest)
		var out := _temp("l4_%s/out" % manifest)
		_export(build, {"scripts/main.json": MAIN_ID}, [], manifest, inline)
		_check("L4 [setup] %s the sync loads both scripts" % label,
			_script_names(_sync(build, out)) == ["Inline", "scripts/main"])

		var reloader := ImporterScript.new()
		var project = reloader.load_project_local(out)
		_check("L4 %s the launch still loads the inline script (got %s)" % [label, _script_names(project)],
			_script_names(project) == ["Inline", "scripts/main"])
		_check("L4 %s the launch reports no errors (got %d)" % [label, reloader.get_error_count()],
			reloader.get_error_count() == 0)


## L5: a script a list names that is not there is reported, and the launch never goes looking for
## other script files in its place.
func _test_listed_script_missing_at_launch_is_reported() -> void:
	for manifest in [true, false]:
		var label := "listed in project.json" if manifest else "listed in the metadata"
		var build := _temp("l5_%s/build" % manifest)
		var out := _temp("l5_%s/out" % manifest)
		_export(build, {"scripts/gone.json": OLD_ID, "scripts/main.json": MAIN_ID}, [], manifest)
		_sync(build, out)
		DirAccess.remove_absolute(out.path_join("scripts/gone.json"))
		_write_text(out.path_join("scripts/stray.json"), JSON.stringify(_script_json("")))

		var reloader := ImporterScript.new()
		var project = reloader.load_project_local(out)
		_check("L5 %s the launch loads the scripts that are there and nothing else (got %s)" % [label, _script_names(project)],
			_script_names(project) == ["scripts/main"])
		_check("L5 %s the missing script is counted (got %d)" % [label, reloader.get_error_count()],
			reloader.get_error_count() == 1)


## L6: a contents list that can't be read is not used, so the launch takes the metadata's list,
## which the sync of that build still wrote.
func _test_unreadable_contents_falls_back_to_the_meta_list() -> void:
	var build := _temp("l6/build")
	var out := _temp("l6/out")
	_export(build, {"scripts/main.json": MAIN_ID}, [], true, {"contents": {"scripts": "scripts/main.json", "media": []}})
	_sync(build, out)
	_write_text(out.path_join("scripts/stray.json"), JSON.stringify(_script_json("")))

	var reloader := ImporterScript.new()
	var project = reloader.load_project_local(out)
	_check("L6 the launch loads the script the metadata lists (got %s)" % [_script_names(project)],
		_script_names(project) == ["scripts/main"])
	_check("L6 the launch reports no errors (got %d)" % reloader.get_error_count(), reloader.get_error_count() == 0)


# =============================================================================
# The metadata and its record
# =============================================================================

## M1: an import with errors leaves the metadata of the last clean import as it was, or none.
func _test_meta_is_not_written_after_an_import_with_errors() -> void:
	var build := _temp("m1/build")
	var out := _temp("m1/out")
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png"])
	# A folder where the media copy goes, so it can't be written
	DirAccess.make_dir_recursive_absolute(out.path_join("images/bg.png"))
	var failing := ImporterScript.new()
	var project = failing.import_project(build, out)
	_check("M1 [setup] the import goes on with errors (got %d)" % failing.get_error_count(),
		project != null and failing.get_error_count() > 0)
	_check("M1 an import with errors writes no metadata", not FileAccess.file_exists(out.path_join(META_NAME)))

	var synced := _temp("m1/synced")
	_sync(build, synced)
	var published := _read_text(synced.path_join(META_NAME))
	_check("M1 [setup] the clean sync wrote a record", _record_of(_read_meta(synced)).size() == RECORD_KEYS.size())
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/next.json": INTRO_ID}, ["images/bg.png", "images/other.png"])
	DirAccess.make_dir_recursive_absolute(synced.path_join("images/other.png"))
	var failing_again := ImporterScript.new()
	failing_again.import_project(build, synced)
	_check("M1 [setup] the next import has errors (got %d)" % failing_again.get_error_count(),
		failing_again.get_error_count() > 0)
	_check("M1 an import with errors leaves the previous metadata byte for byte",
		_read_text(synced.path_join(META_NAME)) == published)


## M2: what a clean sync of a build with contents records.
func _test_clean_sync_records_what_it_wrote() -> void:
	var build := _temp("m2/build")
	var out := _temp("m2/out")
	_export(build, {"act1/intro.json": INTRO_ID, "scripts/main.json": MAIN_ID},
		["images/bg.png", "images/people/hero.png"])
	# Godot's .import sidecar beside the copy an earlier sync made
	_write_text(out.path_join("images/bg.png.import"), "[remap]\n")
	_sync(build, out)

	var meta := _read_meta(out)
	_check("M2 the record version is 1 (got %s)" % meta.get("record_version"), meta.get("record_version") == 1)
	_check("M2 the project id is the build's (got %s)" % meta.get("project_id"), meta.get("project_id") == PROJECT_ID)
	_check("M2 the export time is the build's (got %s)" % meta.get("last_reconciled_export"),
		meta.get("last_reconciled_export") == EXPORTED_AT)
	_check("M2 no script aliases yet (got %s)" % meta.get("script_aliases"), meta.get("script_aliases") == {})
	_check("M2 no character aliases yet (got %s)" % meta.get("character_aliases"), meta.get("character_aliases") == {})
	var expected := [
		_entry("script", INTRO_ID, "act1/intro", out.path_join("act1/intro.json"), ""),
		_entry("script", MAIN_ID, "scripts/main", out.path_join("scripts/main.json"), ""),
		_entry("media", "images/bg.png", "images/bg.png", out.path_join("images/bg.png"),
			FileAccess.get_md5(build.path_join("images/bg.png"))),
		_entry("media", "images/people/hero.png", "images/people/hero.png", out.path_join("images/hero.png"),
			FileAccess.get_md5(build.path_join("images/people/hero.png"))),
	]
	var owned = meta.get("owned_files")
	_check("M2 the record owns each listed script and each media copy", owned == expected)
	if owned != expected:
		printerr("  expected %s\n  got      %s" % [expected, owned])
	var files := []
	if owned is Array:
		for entry in owned:
			files.append(str(entry.get("file", "")) if entry is Dictionary else "")
	_check("M2 no .import sidecar is an entry of its own", not files.any(func(file): return file.ends_with(".import")))
	_check("M2 no sidecar or project file is recorded",
		not files.any(func(file): return file.get_file() in ["project.json", "characters.json", "data-assets.json", META_NAME]))
	_check("M2 the metadata still lists the scripts", _sorted(meta.get("script_paths", [])) == ["act1/intro", "scripts/main"])
	_check("M2 the metadata still names the output folder", meta.get("output_dir") == out)


## M3: an image used in place is the user's own file in StoryFlow Editor's content folder.
func _test_image_used_in_place_is_never_recorded() -> void:
	var root := _inside("m3")
	var build := root.path_join("sf/build")
	var out := root.path_join("out")
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/hero.png"])
	var original := root.path_join("sf/content/images/hero.png")
	DirAccess.make_dir_recursive_absolute(original.get_base_dir())
	DirAccess.copy_absolute(build.path_join("images/hero.png"), original)
	_sync(build, out)

	var meta := _read_meta(out)
	_check("M3 [setup] the image is used in place", meta.get("in_place_images") == {"images/hero.png": original})
	_check("M3 the record owns the script and not the image (got %s)" % [meta.get("owned_files")],
		meta.get("owned_files") == [_entry("script", MAIN_ID, "scripts/main", out.path_join("scripts/main.json"), "")])


## M4: only a build that lists its contents and names its project is recorded. Any other keeps the
## record as the last such sync left it, and imports as before.
func _test_other_builds_keep_the_previous_record() -> void:
	var build := _temp("m4/build")
	var out := _temp("m4/out")
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png"])
	_sync(build, out)
	var record := _record_of(_read_meta(out))
	_check("M4 [setup] the first sync wrote a record", record.size() == RECORD_KEYS.size())

	_export(build, {"scripts/main.json": "", "scripts/next.json": ""}, ["images/bg.png"], false)
	_check("M4 [setup] an older StoryFlow Editor's build imports both scripts",
		_script_names(_sync(build, out)) == ["scripts/main", "scripts/next"])
	var meta := _read_meta(out)
	_check("M4 an older StoryFlow Editor's build still updates the script list",
		_sorted(meta.get("script_paths", [])) == ["scripts/main", "scripts/next"])
	_check("M4 an older StoryFlow Editor's build keeps the record", _record_of(meta) == record)

	_export(build, {"scripts/main.json": MAIN_ID, "scripts/next.json": INTRO_ID}, ["images/bg.png"], true,
		{"contents": {"scripts": [{"id": MAIN_ID}], "media": ["images/bg.png"]}})
	_check("M4 a build whose contents can't be read still imports both scripts",
		_script_names(_sync(build, out)) == ["scripts/main", "scripts/next"])
	_check("M4 a build whose contents can't be read keeps the record", _record_of(_read_meta(out)) == record)

	_export(build, {"scripts/main.json": MAIN_ID, "scripts/next.json": INTRO_ID}, ["images/bg.png"])
	var project_file := build.path_join("project.json")
	var project_json: Dictionary = JSON.parse_string(_read_text(project_file))
	project_json.erase("projectId")
	_write_text(project_file, JSON.stringify(project_json, "\t"))
	_check("M4 a build with no project id still imports both scripts",
		_script_names(_sync(build, out)) == ["scripts/main", "scripts/next"])
	_check("M4 a build with no project id keeps the record", _record_of(_read_meta(out)) == record)


## M5: a build without a contents list reads as old whatever else it lacks; one with a list reads
## it whole or not at all, and reading never fails.
func _test_reading_contents_never_fails() -> void:
	var old := ImporterScript.read_build_contents({"projectId": PROJECT_ID, "metadata": {"modified": EXPORTED_AT}})
	_check("M5 a project file with no contents list reads as old", not old["has_contents"] and old["error"] == "")
	_check("M5 and its project id and export time are still read",
		old["project_id"] == PROJECT_ID and old["modified"] == EXPORTED_AT)
	var empty := ImporterScript.read_build_contents({})
	_check("M5 an empty project file reads as old",
		not empty["has_contents"] and empty["error"] == "" and empty["project_id"] == "" and empty["modified"] == "")

	var listed := ImporterScript.read_build_contents({"projectId": PROJECT_ID, "contents": {
		"scripts": [{"path": "scripts/main.json", "id": MAIN_ID}, {"path": "act1/intro.json"},
			{"path": "act1/next.json", "id": 7}],
		"media": ["images/bg.png"],
	}})
	_check("M5 a list in the export's shape reads whole", listed["has_contents"] and listed["error"] == "")
	_check("M5 its scripts keep their paths and ids as written, an id that is not text read as none (got %s)" % [listed["scripts"]],
		listed["scripts"] == [{"path": "scripts/main.json", "id": MAIN_ID}, {"path": "act1/intro.json", "id": ""},
			{"path": "act1/next.json", "id": ""}])
	_check("M5 its media keep their paths (got %s)" % [listed["media"]], listed["media"] == ["images/bg.png"])

	var mistyped := ImporterScript.read_build_contents({"projectId": 7, "metadata": "today",
		"contents": {"scripts": [], "media": []}})
	_check("M5 a project id or export time that is not text reads as none",
		mistyped["project_id"] == "" and mistyped["modified"] == "" and mistyped["error"] == "")

	for broken in [
		{"contents": null},
		{"contents": 5},
		{"contents": []},
		{"contents": {"media": []}},
		{"contents": {"scripts": []}},
		{"contents": {"scripts": {}, "media": []}},
		{"contents": {"scripts": [], "media": "images/bg.png"}},
		{"contents": {"scripts": [5], "media": []}},
		{"contents": {"scripts": [{"id": MAIN_ID}], "media": []}},
		{"contents": {"scripts": [{"path": "", "id": MAIN_ID}], "media": []}},
		{"contents": {"scripts": [{"path": 3, "id": MAIN_ID}], "media": []}},
		{"contents": {"scripts": [], "media": [""]}},
		{"contents": {"scripts": [], "media": [null]}},
	]:
		var read := ImporterScript.read_build_contents(broken)
		_check("M5 %s can't be read whole" % JSON.stringify(broken),
			read["has_contents"] and read["error"] != "" and read["scripts"].is_empty() and read["media"].is_empty())


## M6: the dock rewrites the metadata after a sync to add its own fields, keeping every other key.
## The real dock is driven; leaving the tree saves its settings, so the saved file is put back.
func _test_dock_writes_the_meta_only_after_a_clean_sync() -> void:
	var build := _temp("m6/build")
	var out := _temp("m6/out")
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png"])
	var project = _sync(build, out)
	var record := _record_of(_read_meta(out))
	_check("M6 [setup] the sync wrote a record", record.size() == RECORD_KEYS.size())

	var had_settings := FileAccess.file_exists(SETTINGS_PATH)
	var saved_settings := FileAccess.get_file_as_string(SETTINGS_PATH) if had_settings else ""
	var dock = DockScript.new()
	root.add_child(dock)
	dock._output_path_edit.text = out

	var before := _read_text(out.path_join(META_NAME))
	dock._on_ws_sync_complete(project, 1)
	_check("M6 after a sync with errors the dock leaves the metadata alone",
		_read_text(out.path_join(META_NAME)) == before)

	dock._on_ws_sync_complete(project, 0)
	var meta := _read_meta(out)
	_check("M6 after a clean sync the dock saves the metadata", meta.has("synced_at"))
	_check("M6 and keeps the record as the sync wrote it", _record_of(meta) == record)

	root.remove_child(dock)
	dock.free()
	if had_settings:
		var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
		file.store_string(saved_settings)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))


# =============================================================================
# Helpers
# =============================================================================

func _check(label: String, ok: bool) -> void:
	_checks += 1
	if ok:
		print("  PASS: %s" % label)
	else:
		_failures += 1
		printerr("  FAIL: %s" % label)


func _temp(relative: String) -> String:
	var path := _temp_root.path_join(relative)
	DirAccess.make_dir_recursive_absolute(path)
	return path


func _inside(relative: String) -> String:
	var path := _inside_root.path_join(relative)
	DirAccess.make_dir_recursive_absolute(path)
	return path


## Export a build into [param build] as StoryFlow Editor does: the folder cleared first, a file
## per script of [param scripts] (build path -> id) with the first one using each path of
## [param media], each media file, the sidecars and project.json last, with the project id and the
## contents list. [param manifest] false writes what an older StoryFlow Editor exported: no ids,
## no project id and no contents list. [param extra] is merged into project.json.
func _export(build: String, scripts: Dictionary, media: Array = [], manifest: bool = true, extra: Dictionary = {}) -> void:
	_rm_rf(build)
	DirAccess.make_dir_recursive_absolute(build)
	var listed := []
	for path in scripts:
		var script := _script_json(scripts[path] if manifest else "")
		if listed.is_empty():
			var assets := {}
			for i in media.size():
				var asset_id := "asset_image_%d" % (i + 1)
				assets[asset_id] = {"id": asset_id, "type": "image", "path": media[i]}
			script["assets"] = assets
		_write_text(build.path_join(path), JSON.stringify(script, "\t"))
		listed.append({"path": path, "id": scripts[path]})
	for i in media.size():
		_write_png(build.path_join(media[i]), Color(0.2 * (i + 1), 0.4, 0.6))
	_write_text(build.path_join("characters.json"), JSON.stringify({"characters": {}, "strings": {}}))
	_write_text(build.path_join("data-assets.json"), JSON.stringify({"dataAssets": {}}))

	var project := {
		"version": "1.8.3",
		"apiVersion": "1.0",
		"metadata": {"title": "ReconcileTest", "created": EXPORTED_AT, "modified": EXPORTED_AT},
		"startupScript": listed[0]["path"] if not listed.is_empty() else "",
	}
	if manifest:
		project["projectId"] = PROJECT_ID
		project["dataOnly"] = false
		project["contents"] = {"scripts": listed, "media": media.duplicate()}
	project.merge(extra, true)
	_write_text(build.path_join("project.json"), JSON.stringify(project, "\t"))


## A one-node script file, with its id when [param id] is not empty.
static func _script_json(id: String) -> Dictionary:
	var script := {"nodes": {"0": {"type": "start"}}, "connections": []}
	if not id.is_empty():
		script["id"] = id
	return script


## Import [param build] into [param out] as a sync does, which must report no errors.
func _sync(build: String, out: String):
	var importer := ImporterScript.new()
	var project = importer.import_project(build, out)
	_check("[setup] a sync into %s imports with no errors (got %d)" % [out.trim_prefix(_temp_root), importer.get_error_count()],
		project != null and importer.get_error_count() == 0)
	return project


static func _entry(kind: String, identity: String, source_path: String, file: String, content_hash: String) -> Dictionary:
	return {
		"kind": kind,
		"identity": identity,
		"source_path": source_path,
		"file": file,
		"content_hash": content_hash,
		"pending": false,
	}


## The record keys [param meta] holds.
static func _record_of(meta: Dictionary) -> Dictionary:
	var record := {}
	for key in RECORD_KEYS:
		if meta.has(key):
			record[key] = meta[key]
	return record


func _read_meta(out: String) -> Dictionary:
	var meta = JSON.parse_string(_read_text(out.path_join(META_NAME))) if FileAccess.file_exists(out.path_join(META_NAME)) else null
	return meta if meta is Dictionary else {}


static func _script_names(project) -> Array:
	if project == null:
		return []
	return _sorted(project.scripts.keys())


static func _sorted(values) -> Array:
	if not values is Array:
		return []
	var sorted: Array = values.duplicate()
	sorted.sort()
	return sorted


func _write_png(path: String, color: Color) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var image := Image.create_empty(2, 2, false, Image.FORMAT_RGB8)
	image.fill(color)
	image.save_png(path)


func _write_text(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("  SETUP FAILURE: cannot write %s" % path)
		return
	file.store_string(text)
	file.close()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	return text


static func _rm_rf(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name != "." and name != "..":
			var child := path.path_join(name)
			if dir.current_is_dir():
				_rm_rf(child)
			else:
				DirAccess.remove_absolute(child)
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)
