extends SceneTree
## Headless tests for using images in place.
##
## When the StoryFlow Editor project sits inside the Godot project, an image the
## story uses is already a file under res://. The importer then points the story
## at that file instead of copying it into the output directory, so the game and
## the story share one file. Anywhere else, images are copied exactly as before.
##
## Run from the repository root (import first to build the class cache):
##   godot --headless --import
##   godot --headless --script res://tests/test_in_place_images.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const ImporterScript := preload("res://addons/storyflow/editor/storyflow_importer.gd")

const META_NAME := "storyflow_import_meta.json"
## The image as the editor's content folder spells it, and as the export writes it.
const CONTENT_IMAGE := "Characters/Hero.png"
const BUILD_IMAGE := "characters/hero.png"

var _checks: int = 0
var _failures: int = 0
## Scratch space inside the Godot project, where in-place use applies.
var _inside_root: String = ""
## Scratch space outside the Godot project, where images are always copied.
var _outside_root: String = ""


func _initialize() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	_inside_root = "res://tests/_in_place_tmp_%d" % stamp
	_outside_root = OS.get_user_data_dir().path_join("sf_in_place_%d" % stamp)
	DirAccess.make_dir_recursive_absolute(_inside_root)
	DirAccess.make_dir_recursive_absolute(_outside_root)

	_test_image_inside_the_project_is_used_in_place()
	_test_reload_resolves_the_in_place_image()
	_test_an_edited_image_comes_through()
	_test_copies_left_by_an_older_sync_are_removed()
	_test_data_only_sync_keeps_the_in_place_image()
	_test_content_folder_in_any_letter_case()
	_test_build_path_in_other_letter_case_on_windows()
	_test_data_only_sync_after_moving_out_records_nothing()
	_test_folder_spelling_is_taken_from_disk_on_windows()
	_test_a_copy_another_image_falls_back_to_is_kept()
	_test_output_over_the_content_folder_keeps_the_original()
	_test_project_outside_the_godot_project_still_copies()
	_test_image_that_differs_from_the_build_is_copied()
	_test_ignored_folder_is_copied()
	_test_audio_is_still_copied()
	_test_escaping_path_is_never_used_in_place()
	_test_editor_project_file_is_not_a_build()

	_rm_rf(_inside_root)
	_rm_rf(_outside_root)

	if _failures == 0:
		print("ALL %d CHECKS PASSED" % _checks)
	else:
		print("%d OF %d CHECKS FAILED" % [_failures, _checks])
	print("%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


# =============================================================================
# Inside the Godot project
# =============================================================================

## The sync hands the importer an absolute build path, as the WebSocket sync does.
func _test_image_inside_the_project_is_used_in_place() -> void:
	var root := _inside("in_place")
	_write_project(root, Color.RED)
	var out := root.path_join("out")

	var importer := ImporterScript.new()
	var project := importer.import_project(ProjectSettings.globalize_path(root.path_join("sf/build")), out)
	_check("import succeeds", project != null)
	_check("import reports no errors (got %d)" % importer.get_error_count(), importer.get_error_count() == 0)
	_check("no copy of the image is written to the output directory (got %d)" % _count_files(out, "hero.png"),
		_count_files(out, "hero.png") == 0)
	_check("the story's image resolves to a texture", _pixel(_main_asset(project, "pic")) == Color.RED)

	var mapped := _in_place_map(out)
	_check("the metadata records the file the image is used from",
		mapped.get(BUILD_IMAGE, "") == root.path_join("sf/content").path_join(CONTENT_IMAGE))


## A launched game reloads the output directory; it must still find the image.
func _test_reload_resolves_the_in_place_image() -> void:
	var root := _inside("reload")
	_write_project(root, Color.RED)
	var out := root.path_join("out")
	ImporterScript.new().import_project(root.path_join("sf/build"), out)

	var reloader := ImporterScript.new()
	var reloaded := reloader.load_project_local(out)
	_check("reloading the output directory succeeds", reloaded != null)
	_check("reloading reports no errors (got %d)" % reloader.get_error_count(), reloader.get_error_count() == 0)
	_check("after a reload the image still resolves from the content folder",
		_pixel(_main_asset(reloaded, "pic")) == Color.RED)
	_check("the reload writes no copy either", _count_files(out, "hero.png") == 0)


## Editing the image in StoryFlow Editor and syncing again shows the new pixels.
func _test_an_edited_image_comes_through() -> void:
	var root := _inside("edited")
	_write_project(root, Color.RED)
	var out := root.path_join("out")
	ImporterScript.new().import_project(root.path_join("sf/build"), out)

	_write_project(root, Color.BLUE)
	var project := ImporterScript.new().import_project(root.path_join("sf/build"), out)
	_check("the edited image is picked up on the next sync", _pixel(_main_asset(project, "pic")) == Color.BLUE)
	_check("and on the next launch",
		_pixel(_main_asset(ImporterScript.new().load_project_local(out), "pic")) == Color.BLUE)


## A project synced before in-place use existed has copies in the output
## directory. They go, so a stale copy can never be shown instead of the file.
func _test_copies_left_by_an_older_sync_are_removed() -> void:
	var root := _inside("leftovers")
	_write_project(root, Color.RED)
	var out := root.path_join("out")
	_write_png(out.path_join("images/hero.png"), Color.GREEN)
	_write_text(out.path_join("images/hero.png.import"), "[remap]\n")
	_write_png(out.path_join(BUILD_IMAGE), Color.GREEN)

	var importer := ImporterScript.new()
	var project := importer.import_project(root.path_join("sf/build"), out)
	_check("import over leftovers reports no errors (got %d)" % importer.get_error_count(), importer.get_error_count() == 0)
	_check("the copy an older sync left is removed (got %d)" % _count_files(out, "hero.png"),
		_count_files(out, "hero.png") == 0)
	_check("its .import sidecar goes with it", not FileAccess.file_exists(out.path_join("images/hero.png.import")))
	_check("the story uses the content file, not the stale copy", _pixel(_main_asset(project, "pic")) == Color.RED)


## "Sync data only" exports no media, so the build has nothing to compare with.
## The image the last full sync used in place must stay in use, and recorded.
func _test_data_only_sync_keeps_the_in_place_image() -> void:
	var root := _inside("data_only")
	_write_project(root, Color.RED)
	var out := root.path_join("out")
	ImporterScript.new().import_project(root.path_join("sf/build"), out)

	DirAccess.remove_absolute(root.path_join("sf/build").path_join(BUILD_IMAGE))
	var importer := ImporterScript.new()
	var project := importer.import_project(root.path_join("sf/build"), out)
	_check("a data-only sync reports no errors (got %d)" % importer.get_error_count(), importer.get_error_count() == 0)
	_check("a data-only sync still shows the image", _pixel(_main_asset(project, "pic")) == Color.RED)
	_check("a data-only sync keeps the image recorded", _in_place_map(out).has(BUILD_IMAGE))
	_check("and the next launch still finds it",
		_pixel(_main_asset(ImporterScript.new().load_project_local(out), "pic")) == Color.RED)


## The editor accepts its content folder in any letter case.
func _test_content_folder_in_any_letter_case() -> void:
	var root := _inside("content_case")
	_write_project(root, Color.RED)
	DirAccess.rename_absolute(root.path_join("sf/content"), root.path_join("sf/Content_tmp"))
	DirAccess.rename_absolute(root.path_join("sf/Content_tmp"), root.path_join("sf/Content"))
	var out := root.path_join("out")

	ImporterScript.new().import_project(root.path_join("sf/build"), out)
	_check("a Content folder is used in place",
		_in_place_map(out).get(BUILD_IMAGE, "") == root.path_join("sf/Content").path_join(CONTENT_IMAGE))
	_check("the editor's project file next to Content is recognised",
		ImporterScript.is_editor_project_file(root.path_join("sf/Story.storyflow")))


## On Windows the editor may send the project path with other letter case than
## Godot uses for the same folder, a lowercase drive letter most often.
func _test_build_path_in_other_letter_case_on_windows() -> void:
	if OS.get_name() != "Windows":
		return
	var root := _inside("drive_case")
	_write_project(root, Color.RED)
	var out := root.path_join("out")
	var build := ProjectSettings.globalize_path(root.path_join("sf/build"))
	build = build.substr(0, 1).to_lower() + build.substr(1)

	ImporterScript.new().import_project(build, out)
	_check("a lowercase drive letter is still inside the project", _in_place_map(out).has(BUILD_IMAGE))
	_check("no copy is written for it", _count_files(out, "hero.png") == 0)


## A data-only sync after the project left res:// must not carry the dead path on.
func _test_data_only_sync_after_moving_out_records_nothing() -> void:
	var root := _inside("moved_out")
	_write_project(root, Color.RED)
	var out := root.path_join("out")
	_write_text(out.path_join(META_NAME), JSON.stringify({
		"output_dir": out,
		"in_place_images": {BUILD_IMAGE: root.path_join("gone/content/Characters/Hero.png")},
	}))
	DirAccess.remove_absolute(root.path_join("sf/build").path_join(BUILD_IMAGE))

	ImporterScript.new().import_project(root.path_join("sf/build"), out)
	_check("a path that no longer loads is not recorded again", not _in_place_map(out).has(BUILD_IMAGE))


## The editor may spell the folders above content/ in other letter case than
## they have on disk. Windows opens either, but an exported game looks files up
## by exact name, so the recorded path must be the real spelling.
func _test_folder_spelling_is_taken_from_disk_on_windows() -> void:
	if OS.get_name() != "Windows":
		return
	var root := _inside("folder_case")
	_write_project(root, Color.RED)
	var out := root.path_join("out")
	var build := ProjectSettings.globalize_path(root.path_join("sf/build")).replace("/folder_case/sf/", "/FOLDER_CASE/SF/")

	ImporterScript.new().import_project(build, out)
	_check("the recorded path is spelled as on disk",
		_in_place_map(out).get(BUILD_IMAGE, "") == root.path_join("sf/content").path_join(CONTENT_IMAGE))


## An image missing from the build falls back to the copy an older sync left. The
## clean-up of in-place images must not delete it from under that image.
func _test_a_copy_another_image_falls_back_to_is_kept() -> void:
	var root := _inside("fallback_kept")
	_write_project(root, Color.RED)
	_add_asset(root, "other", "image", "other/hero.png")
	var out := root.path_join("out")
	_write_png(out.path_join("images/hero.png"), Color.GREEN)

	var project := ImporterScript.new().import_project(root.path_join("sf/build"), out)
	_check("the copy the other image uses is kept", FileAccess.file_exists(out.path_join("images/hero.png")))
	_check("the other image still resolves", _pixel(_main_asset(project, "other")) == Color.GREEN)
	_check("the first image is still used in place", _pixel(_main_asset(project, "pic")) == Color.RED)


## Should the output directory be the content folder itself, the clean-up must
## never delete the authored original it is using.
func _test_output_over_the_content_folder_keeps_the_original() -> void:
	var root := _inside("output_over_content")
	var original := root.path_join("sf/content/images/hero.png")
	_write_png(original, Color.RED)
	DirAccess.make_dir_recursive_absolute(root.path_join("sf/build/images"))
	DirAccess.copy_absolute(original, root.path_join("sf/build/images/hero.png"))
	_write_project_file(root.path_join("sf/build"), {"pic": {"type": "image", "path": "images/hero.png"}})

	ImporterScript.new().import_project(root.path_join("sf/build"), root.path_join("sf/content"))
	_check("the authored original survives", FileAccess.file_exists(original))


# =============================================================================
# Where images are still copied
# =============================================================================

## A StoryFlow Editor project outside the Godot project behaves exactly as before.
func _test_project_outside_the_godot_project_still_copies() -> void:
	var root := _outside_root.path_join("outside")
	_write_project(root, Color.RED)
	var out := _inside("outside_out")

	var importer := ImporterScript.new()
	var project := importer.import_project(root.path_join("sf/build"), out)
	_check("outside import reports no errors (got %d)" % importer.get_error_count(), importer.get_error_count() == 0)
	_check("the image is copied into the output directory",
		FileAccess.file_exists(out.path_join("images/hero.png")))
	_check("the copied image resolves", _pixel(_main_asset(project, "pic")) == Color.RED)
	_check("nothing is recorded as used in place", _in_place_map(out).is_empty())
	var meta = JSON.parse_string(_read_text(out.path_join(META_NAME)))
	_check("the metadata has no in-place entry at all", meta is Dictionary and not meta.has("in_place_images"))


## The build is what was exported. A content file changed since then is not
## what the story was exported with, so the exported copy is used.
func _test_image_that_differs_from_the_build_is_copied() -> void:
	var root := _inside("differs")
	_write_project(root, Color.RED)
	_write_png(root.path_join("sf/content").path_join(CONTENT_IMAGE), Color.BLUE)
	var out := root.path_join("out")

	var project := ImporterScript.new().import_project(root.path_join("sf/build"), out)
	_check("a content file that differs from the build is not used in place", _in_place_map(out).is_empty())
	_check("the exported image is copied instead", FileAccess.file_exists(out.path_join("images/hero.png")))
	_check("and the story shows what was exported", _pixel(_main_asset(project, "pic")) == Color.RED)


## Godot neither imports nor exports a folder holding .gdignore, so a file there
## would be missing from a shipped game. Such images are copied.
func _test_ignored_folder_is_copied() -> void:
	var root := _inside("ignored")
	_write_project(root, Color.RED)
	_write_text(root.path_join("sf/.gdignore"), "")
	var out := root.path_join("out")

	ImporterScript.new().import_project(root.path_join("sf/build"), out)
	_check("an image under a .gdignore folder is not used in place", _in_place_map(out).is_empty())
	_check("it is copied instead", FileAccess.file_exists(out.path_join("images/hero.png")))


## Only images are used in place for now. Audio is copied as before.
func _test_audio_is_still_copied() -> void:
	var root := _inside("audio")
	_write_project(root, Color.RED)
	var content_audio := root.path_join("sf/content/Sounds/Hit.wav")
	_write_text(content_audio, "RIFF-not-really-audio")
	DirAccess.make_dir_recursive_absolute(root.path_join("sf/build/sounds"))
	DirAccess.copy_absolute(content_audio, root.path_join("sf/build/sounds/hit.wav"))
	_add_asset(root, "hit", "audio", "sounds/hit.wav")
	var out := root.path_join("out")

	ImporterScript.new().import_project(root.path_join("sf/build"), out)
	_check("audio is copied", FileAccess.file_exists(out.path_join("audio/hit.wav")))
	_check("only the image is recorded as used in place", _in_place_map(out).keys() == [BUILD_IMAGE])


## A path that climbs out of the build is never resolved against the content folder.
func _test_escaping_path_is_never_used_in_place() -> void:
	var root := _inside("escape")
	_write_project(root, Color.RED)
	_write_png(root.path_join("sf/content/../escaped.png"), Color.RED)
	_add_asset(root, "escaped", "image", "../escaped.png")
	var out := root.path_join("out")

	ImporterScript.new().import_project(root.path_join("sf/build"), out)
	_check("a path that climbs out is not used in place", not _in_place_map(out).has("../escaped.png"))


## Inside res:// Godot hands the StoryFlow Editor project's own project file to
## the import plugin. It is not an export and must not be imported as one.
func _test_editor_project_file_is_not_a_build() -> void:
	var root := _inside("project_file")
	_write_project(root, Color.RED)
	_write_text(root.path_join("sf/Story.storyflow"), "{}")
	_check("the editor's project file is recognised",
		ImporterScript.is_editor_project_file(root.path_join("sf/Story.storyflow")))

	var legacy := _inside("project_file_legacy")
	_write_text(legacy.path_join("project.storyflow"), "{}")
	_check("a build's project.storyflow is still imported",
		not ImporterScript.is_editor_project_file(legacy.path_join("project.storyflow")))

	_write_text(root.path_join("sf/build/project.json"), "{}")
	_write_text(root.path_join("sf/build/project.storyflow"), "{}")
	_check("a .storyflow beside project.json is still imported",
		not ImporterScript.is_editor_project_file(root.path_join("sf/build/project.storyflow")))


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


func _inside(relative: String) -> String:
	var path := _inside_root.path_join(relative)
	DirAccess.make_dir_recursive_absolute(path)
	return path


## Write a StoryFlow Editor project under [param root]/sf as the editor leaves it
## after an export: the image in content/ with its authored spelling, and the
## exported build with its lowercased copy and a project file using it.
func _write_project(root: String, color: Color) -> void:
	var sf := root.path_join("sf")
	var content_image := sf.path_join("content").path_join(CONTENT_IMAGE)
	var build_image := sf.path_join("build").path_join(BUILD_IMAGE)
	_write_png(content_image, color)
	DirAccess.make_dir_recursive_absolute(build_image.get_base_dir())
	DirAccess.copy_absolute(content_image, build_image)
	_write_project_file(sf.path_join("build"), {"pic": {"type": "image", "path": BUILD_IMAGE}})


## Add one asset to the exported project's Main script.
func _add_asset(root: String, asset_id: String, asset_type: String, asset_path: String) -> void:
	var build := root.path_join("sf/build")
	var project = JSON.parse_string(_read_text(build.path_join("project.storyflow")))
	var assets: Dictionary = project["scripts"]["Main"]["assets"]
	assets[asset_id] = {"type": asset_type, "path": asset_path}
	_write_project_file(build, assets)


func _write_project_file(build_dir: String, assets: Dictionary) -> void:
	_write_text(build_dir.path_join("project.storyflow"), JSON.stringify({
		"version": "1.0",
		"metadata": {"title": "InPlaceTest"},
		"startupScript": "Main",
		"scripts": {"Main": {"nodes": {"0": {"type": "start"}}, "connections": [], "assets": assets}},
	}, "\t"))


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


func _main_asset(project, asset_id: String):
	if project == null or not project.scripts.has("Main"):
		return null
	return project.scripts["Main"].resolved_assets.get(asset_id)


## The colour of the top-left pixel, or transparent black when it is no texture.
static func _pixel(resource) -> Color:
	if not resource is Texture2D:
		return Color(0, 0, 0, 0)
	var image: Image = resource.get_image()
	return image.get_pixel(0, 0) if image else Color(0, 0, 0, 0)


## The in-place map the import metadata records, empty when there is none.
func _in_place_map(out: String) -> Dictionary:
	var meta = JSON.parse_string(_read_text(out.path_join(META_NAME)))
	if not meta is Dictionary:
		return {}
	var mapped = meta.get("in_place_images", {})
	return mapped if mapped is Dictionary else {}


## Number of files named [param file_name] anywhere below [param dir_path].
static func _count_files(dir_path: String, file_name: String) -> int:
	var count := 0
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if dir.current_is_dir():
			if name != "." and name != "..":
				count += _count_files(dir_path.path_join(name), file_name)
		elif name == file_name:
			count += 1
		name = dir.get_next()
	dir.list_dir_end()
	return count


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
