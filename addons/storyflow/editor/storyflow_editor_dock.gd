@tool
class_name StoryFlowEditorDock
extends Control

signal connection_state_changed(is_connected: bool)

const SETTINGS_PATH := "res://addons/storyflow/.storyflow_settings.cfg"
const DEFAULT_OUTPUT_DIR := "res://storyflow"

# Preloaded by path: a class added by a plugin update may not be in the global class cache yet when
# the dock first loads.
const StoryFlowReconcileScript := preload("res://addons/storyflow/editor/storyflow_reconcile.gd")

var _project_path_edit: LineEdit
var _output_path_edit: LineEdit
var _import_button: Button
var _status_label: Label
## What the last import's cleanup did, see [method _show_report].
var _report_label: Label
var _sync_port_edit: SpinBox
var _connect_button: Button
var _disconnect_button: Button
var _sync_button: Button
var _sync_status_label: Label
var _file_dialog: FileDialog
var _ws_sync: StoryFlowWebSocketSync = null
var _poll_timer: Timer = null
var _header_icon: TextureRect = null
## Clean Up Leftovers: its button, and its preview of what earlier syncs left in the output folder.
var _cleanup_button: Button
var _leftovers_dialog: ConfirmationDialog
var _leftovers_intro: Label
var _leftovers_tree: Tree
## The output folder the preview shows.
var _leftovers_output: String = ""
## Why Clean Up Leftovers waits, or an empty string when it can run: [method _editor_busy_reason],
## which tests stand in for.
var _busy_reason: Callable = _editor_busy_reason


func _ready() -> void:
	_build_ui()
	_load_settings()


func _exit_tree() -> void:
	_save_settings()


func refresh_logo() -> void:
	# Called from _build_ui and again by the plugin after the editor's first import scan:
	# on a fresh project's first open the dock is built before the logo's imported texture
	# exists, so the initial load comes back empty (see storyflow_plugin.gd).
	if _header_icon == null or _header_icon.texture != null:
		return
	if not ResourceLoader.exists("res://addons/storyflow/icons/storyflow_logo.svg", "Texture2D"):
		return
	var logo_tex: Texture2D = load("res://addons/storyflow/icons/storyflow_logo.svg") as Texture2D
	if logo_tex:
		var img: Image = logo_tex.get_image()
		img.resize(24, 24, Image.INTERPOLATE_LANCZOS)
		_header_icon.texture = ImageTexture.create_from_image(img)


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	# === Header ===
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 6)
	_header_icon = TextureRect.new()
	_header_icon.custom_minimum_size = Vector2(24, 24)
	_header_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_header_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	refresh_logo()
	header_row.add_child(_header_icon)
	var header := Label.new()
	header.text = "StoryFlow"
	header.add_theme_font_size_override("font_size", 18)
	header_row.add_child(header)
	var version_label := Label.new()
	version_label.text = "v" + StoryFlowWebSocketSync._get_plugin_version()
	version_label.add_theme_font_size_override("font_size", 11)
	version_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	header_row.add_child(version_label)
	root.add_child(header_row)

	root.add_child(HSeparator.new())

	# === Live Sync Section ===
	var sync_header := Label.new()
	sync_header.text = "Live Sync"
	sync_header.add_theme_font_size_override("font_size", 14)
	root.add_child(sync_header)

	var port_row := HBoxContainer.new()
	var port_label := Label.new()
	port_label.text = "Port:"
	port_label.custom_minimum_size.x = 70
	port_row.add_child(port_label)
	_sync_port_edit = SpinBox.new()
	_sync_port_edit.min_value = 1
	_sync_port_edit.max_value = 65535
	_sync_port_edit.value = 9000
	_sync_port_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_row.add_child(_sync_port_edit)
	root.add_child(port_row)

	var btn_row := HBoxContainer.new()
	_connect_button = Button.new()
	_connect_button.text = "Connect"
	_connect_button.pressed.connect(_on_connect_pressed)
	btn_row.add_child(_connect_button)
	_disconnect_button = Button.new()
	_disconnect_button.text = "Disconnect"
	_disconnect_button.pressed.connect(_on_disconnect_pressed)
	_disconnect_button.disabled = true
	btn_row.add_child(_disconnect_button)
	_sync_button = Button.new()
	_sync_button.text = "Sync"
	_sync_button.pressed.connect(_on_sync_pressed)
	_sync_button.disabled = true
	btn_row.add_child(_sync_button)
	root.add_child(btn_row)

	_sync_status_label = Label.new()
	_sync_status_label.text = "Status: Disconnected"
	root.add_child(_sync_status_label)

	# Status
	_status_label = Label.new()
	_status_label.text = ""
	_status_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	root.add_child(_status_label)

	root.add_child(HSeparator.new())

	# === Import Section ===
	var import_header := Label.new()
	import_header.text = "Import"
	import_header.add_theme_font_size_override("font_size", 14)
	root.add_child(import_header)

	# Build directory
	var proj_row := HBoxContainer.new()
	var proj_label := Label.new()
	proj_label.text = "Build Dir:"
	proj_label.custom_minimum_size.x = 70
	proj_row.add_child(proj_label)
	_project_path_edit = LineEdit.new()
	_project_path_edit.placeholder_text = "Path to build/ directory"
	_project_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	proj_row.add_child(_project_path_edit)
	var browse_btn := Button.new()
	browse_btn.text = "Browse"
	browse_btn.pressed.connect(_on_browse_build_dir)
	proj_row.add_child(browse_btn)
	root.add_child(proj_row)

	# Output directory
	var out_row := HBoxContainer.new()
	var out_label := Label.new()
	out_label.text = "Output:"
	out_label.custom_minimum_size.x = 70
	out_row.add_child(out_label)
	_output_path_edit = LineEdit.new()
	_output_path_edit.text = DEFAULT_OUTPUT_DIR
	_output_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out_row.add_child(_output_path_edit)
	root.add_child(out_row)

	# Import button
	_import_button = Button.new()
	_import_button.text = "Import Project"
	_import_button.pressed.connect(_on_import_pressed)
	root.add_child(_import_button)

	# What syncs from before the ownership record left in the output folder
	_cleanup_button = Button.new()
	_cleanup_button.text = StoryFlowReconcileScript.CLEAN_UP_COMMAND
	_cleanup_button.tooltip_text = "Review the files earlier syncs left in the output folder that no sync tracks, and move those you choose to the trash."
	_cleanup_button.pressed.connect(_on_clean_up_pressed)
	root.add_child(_cleanup_button)

	# What the last import, sync or clean up did. Last, in a scroll that takes the room the rest leaves,
	# so however long it runs it never pushes the buttons above out of view.
	var report_scroll := ScrollContainer.new()
	report_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	report_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(report_scroll)
	_report_label = Label.new()
	_report_label.text = ""
	_report_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_report_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	report_scroll.add_child(_report_label)

	# Reusable file dialog (created once, shown on demand)
	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.dir_selected.connect(func(dir: String): _project_path_edit.text = dir)
	add_child(_file_dialog)

	# Clean Up Leftovers' preview (created once, filled and shown on demand)
	_leftovers_dialog = ConfirmationDialog.new()
	_leftovers_dialog.title = "Clean Up Leftovers"
	_leftovers_dialog.ok_button_text = "Move to Trash"
	_leftovers_dialog.confirmed.connect(_on_leftovers_confirmed)
	var leftovers_box := VBoxContainer.new()
	_leftovers_intro = Label.new()
	_leftovers_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_leftovers_intro.custom_minimum_size.x = 640
	leftovers_box.add_child(_leftovers_intro)
	_leftovers_tree = Tree.new()
	_leftovers_tree.columns = 4
	_leftovers_tree.column_titles_visible = true
	_leftovers_tree.hide_root = true
	_leftovers_tree.custom_minimum_size = Vector2(640, 240)
	_leftovers_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for column in 4:
		_leftovers_tree.set_column_title(column, ["File", "Kind", "Used by", "Pairs with"][column])
	_leftovers_tree.set_column_expand_ratio(0, 3)
	leftovers_box.add_child(_leftovers_tree)
	_leftovers_dialog.add_child(leftovers_box)
	add_child(_leftovers_dialog)

	# Timer for polling WebSocket sync
	_poll_timer = Timer.new()
	_poll_timer.wait_time = 0.1
	_poll_timer.autostart = false
	_poll_timer.timeout.connect(_on_poll_timer)
	add_child(_poll_timer)


func _on_browse_build_dir() -> void:
	_file_dialog.popup_centered(Vector2i(600, 400))


func _on_import_pressed() -> void:
	var build_dir := _project_path_edit.text.strip_edges()

	if build_dir.is_empty():
		_status_label.text = "Error: No build directory specified"
		return

	_status_label.text = "Importing..."
	_import_button.disabled = true

	_save_settings()

	var importer := StoryFlowImporter.new()
	var output_dir := _get_output_dir()
	var project := importer.import_project(build_dir, output_dir)

	if project:
		var report := StoryFlowReconcileScript.new().after_import(importer, project, build_dir, output_dir)
		_scan_file_system()
		_set_project_on_manager(project)
		var errors := importer.get_error_count()
		if errors > 0:
			_status_label.text = "Import complete: %s, %d errors. Check Output log." % [
				project.title, errors]
		else:
			_status_label.text = "Import complete: %s" % project.title
		_show_report(report)
	else:
		_status_label.text = "Import failed. Check Output log."
		_show_report({})

	_import_button.disabled = false


## Clean Up Leftovers: preview what syncs from before the ownership record left in the output folder,
## each with its path, kind, what uses it and its pair, ticked to go. Nothing is removed until the
## preview is confirmed ([method _on_leftovers_confirmed]). Waits while a game runs from the editor or
## Godot imports files, and says when the last sync can't tell its files from leftovers.
func _on_clean_up_pressed() -> void:
	var busy: String = _busy_reason.call()
	if not busy.is_empty():
		_report_label.text = busy
		return
	_leftovers_output = _get_output_dir()
	var unknown := StoryFlowReconcileScript.why_leftovers_are_unknown(_leftovers_output)
	if not unknown.is_empty():
		_report_label.text = unknown
		return
	var leftovers := StoryFlowReconcileScript.preview_leftovers(_leftovers_output)
	if leftovers.is_empty():
		_report_label.text = "Clean Up Leftovers found nothing to clean up in %s." % _leftovers_output
		return
	_leftovers_tree.clear()
	var tree_root := _leftovers_tree.create_item()
	for leftover in leftovers:
		var item := _leftovers_tree.create_item(tree_root)
		item.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
		item.set_editable(0, true)
		item.set_checked(0, true)
		item.set_text(0, leftover["file"])
		item.set_tooltip_text(0, leftover["file"])
		item.set_metadata(0, leftover)
		item.set_text(1, "Script" if leftover["kind"] == StoryFlowReconcileScript.KIND_SCRIPT else "Media")
		item.set_text(2, _used_by_text(leftover))
		item.set_text(3, "None" if leftover["paired_with"].is_empty() else leftover["paired_with"])
	_leftovers_intro.text = "Earlier syncs left these files in %s, and no sync tracks them. A game no longer loads the scripts among them. %s takes each ticked file to the system's trash with its .import, unless something in the project still uses it. A script that pairs with a current one gets an alias, so its old path finds the current script. Unticked files stay where they are, and syncs stop counting them." % [
		_leftovers_output, _leftovers_dialog.ok_button_text]
	_leftovers_dialog.popup_centered_clamped(Vector2i(760, 440), 0.8)


## The preview confirmed: clean up the ticked leftovers, leave the unticked ones alone from now on, let
## the editor see what went and show what was done. Waits, as the press does, while a game runs from
## the editor or Godot imports files.
func _on_leftovers_confirmed() -> void:
	var busy: String = _busy_reason.call()
	if not busy.is_empty():
		_report_label.text = busy
		return
	var ticked: Array = []
	var unticked: Array = []
	var tree_root := _leftovers_tree.get_root()
	if tree_root:
		for item in tree_root.get_children():
			if item.is_checked(0):
				ticked.append(item.get_metadata(0))
			else:
				unticked.append(item.get_metadata(0))
	_leftovers_tree.clear()
	_leftovers_dialog.hide()
	var report := StoryFlowReconcileScript.new().clean_up_leftovers(ticked, _leftovers_output)
	var recorded := StoryFlowReconcileScript.leave_leftovers_alone(unticked, _leftovers_output)
	if not report["removed"].is_empty():
		_scan_file_system()
	_show_report(report)
	if not unticked.is_empty():
		var left := "Left 1 file alone, and syncs no longer count it." if unticked.size() == 1 \
			else "Left %d files alone, and syncs no longer count them." % unticked.size()
		if not recorded:
			left = "Could not write %s, so syncs still count the files left unticked." % \
				_leftovers_output.path_join(StoryFlowImporter.IMPORT_META_FILENAME)
		_report_label.text = left if _report_label.text.is_empty() else _report_label.text + "\n" + left


## What uses a leftover, as the preview shows it. Scripts are found by their path, so nothing is
## checked for one, and what names a media copy is what the project's scenes, resources and scripts
## name.
static func _used_by_text(leftover: Dictionary) -> String:
	if leftover["kind"] == StoryFlowReconcileScript.KIND_SCRIPT:
		return "Not checked: scripts are found by path"
	if not leftover["unreadable"].is_empty():
		return "Can't tell: %s can't be read" % leftover["unreadable"]
	if leftover["used_by"].is_empty():
		return "Nothing"
	return ", ".join(PackedStringArray(leftover["used_by"]))


## Why Clean Up Leftovers waits: a game running from the editor, whose files must not go from under
## it, or Godot importing files. Empty when it can run, as outside the editor.
func _editor_busy_reason() -> String:
	if not Engine.is_editor_hint():
		return ""
	if EditorInterface.is_playing_scene():
		return "A game is running from the editor. Stop it, then press %s again." % StoryFlowReconcileScript.CLEAN_UP_COMMAND
	if EditorInterface.get_resource_filesystem().is_scanning():
		return "Godot is importing files. Press %s again once it is done." % StoryFlowReconcileScript.CLEAN_UP_COMMAND
	return ""


func _on_connect_pressed() -> void:
	_sync_status_label.text = "Status: Connecting..."
	_connect_button.disabled = true
	_disconnect_button.disabled = false

	_save_settings()

	_ws_sync = StoryFlowWebSocketSync.new()
	_ws_sync.set_output_dir(_get_output_dir())
	_ws_sync.connected.connect(_on_ws_connected)
	_ws_sync.disconnected.connect(_on_ws_disconnected)
	_ws_sync.sync_complete.connect(_on_ws_sync_complete)
	_ws_sync.sync_failed.connect(_on_ws_sync_failed)
	_ws_sync.connect_to_editor(int(_sync_port_edit.value))
	_poll_timer.start()


func _on_disconnect_pressed() -> void:
	_poll_timer.stop()
	if _ws_sync:
		_ws_sync.disconnect_from_editor()
		_ws_sync = null
	_connect_button.disabled = false
	_disconnect_button.disabled = true
	_sync_button.disabled = true
	_sync_status_label.text = "Status: Disconnected"
	connection_state_changed.emit(false)


func _on_sync_pressed() -> void:
	if _ws_sync and _ws_sync.is_connected_to_editor():
		_ws_sync.set_output_dir(_get_output_dir())
		_save_settings()
		_sync_status_label.text = "Status: Syncing..."
		_ws_sync.request_sync()


func _on_ws_connected() -> void:
	_sync_status_label.text = "Status: Connected"
	_sync_button.disabled = false
	connection_state_changed.emit(true)


func _on_ws_disconnected() -> void:
	_sync_status_label.text = "Status: Disconnected"
	_sync_button.disabled = true
	connection_state_changed.emit(false)


## Returns true if currently connected to the StoryFlow editor.
func is_connected_to_editor() -> bool:
	return _ws_sync != null and _ws_sync.is_connected_to_editor()


## Trigger a connect from external UI (e.g. toolbar button).
func connect_to_editor() -> void:
	if not is_connected_to_editor():
		_on_connect_pressed()


## Trigger a sync from external UI (e.g. toolbar button).
func request_sync() -> void:
	_on_sync_pressed()


func _on_ws_sync_complete(project: StoryFlowProject, error_count: int) -> void:
	_set_project_on_manager(project)
	var errors := error_count + _update_import_meta(project)
	if errors > 0:
		_status_label.text = "Sync: %s (%d scripts), %d errors. Check Output log." % [
			project.title, project.scripts.size(), errors]
	else:
		_status_label.text = "Sync: %s (%d scripts)" % [project.title, project.scripts.size()]
	_sync_status_label.text = "Status: Connected"
	_show_report(_ws_sync.get_reconcile_report() if _ws_sync else {})


func _on_ws_sync_failed() -> void:
	_status_label.text = "Sync failed. Check Output log."
	_sync_status_label.text = "Status: Connected"
	_show_report({})


## Show what the last import's cleanup did: why it removed nothing or why it held media, then what it
## removed, kept, released and aliased, and the leftovers it counted. See
## StoryFlowReconcile.after_import.
func _show_report(report: Dictionary) -> void:
	var lines := PackedStringArray()
	for key in ["not_reconciled", "media_held"]:
		var why: String = report.get(key, "")
		if not why.is_empty():
			lines.append(why)
	for key in ["moved", "removed", "kept", "released", "aliased"]:
		lines.append_array(PackedStringArray(report.get(key, [])))
	if report.get("leftovers", 0) > 0:
		lines.append(StoryFlowReconcileScript.leftovers_note(report["leftovers"]))
	_report_label.text = "\n".join(lines)


## Let the editor see what the import wrote and its cleanup removed.
func _scan_file_system() -> void:
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()


func _set_project_on_manager(project: StoryFlowProject) -> void:
	var tree := get_tree()
	if not tree:
		return
	var mgr := tree.root.get_node_or_null("/root/StoryFlowRuntime")
	if mgr and mgr.has_method("set_project"):
		mgr.set_project(project)
		print("[StoryFlow] Project set on manager: %s" % project.title)


## Refresh the sync fields of the import metadata, preserving whatever the
## importer wrote. A metadata file that can't be read, as a merge conflict leaves
## one, is left as it is: rewritten from scratch it would lose the ownership record.
## Returns the number of failures (0 or 1), a write that failed or a file left as
## it is, so the caller can fold them into the status it reports.
func _update_import_meta(project: StoryFlowProject) -> int:
	var output_dir := _get_output_dir()

	var meta_path := output_dir.path_join(StoryFlowImporter.IMPORT_META_FILENAME)
	var meta := {}

	# Preserve existing meta fields
	if FileAccess.file_exists(meta_path):
		var existing := FileAccess.open(meta_path, FileAccess.READ)
		var json := JSON.new()
		if existing == null or json.parse(existing.get_as_text()) != OK or not json.data is Dictionary:
			push_error("StoryFlow: %s can't be read, so the dock left it as it is. Fix the file or delete it, then sync again." % meta_path)
			return 1
		meta = json.data

	meta["script_paths"] = Array(project.get_all_script_paths())
	meta["synced_at"] = Time.get_datetime_string_from_system()
	if not meta.has("output_dir"):
		meta["output_dir"] = output_dir

	if StoryFlowImporter.write_import_meta(output_dir, meta) != OK:
		return 1
	return 0


func _on_poll_timer() -> void:
	if _ws_sync:
		_ws_sync.poll()


func _get_output_dir() -> String:
	var dir := _output_path_edit.text.strip_edges()
	return dir if not dir.is_empty() else DEFAULT_OUTPUT_DIR


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("dock", "port", int(_sync_port_edit.value))
	cfg.set_value("dock", "output_dir", _output_path_edit.text)
	cfg.set_value("dock", "build_dir", _project_path_edit.text)
	cfg.save(SETTINGS_PATH)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	_sync_port_edit.value = cfg.get_value("dock", "port", 9000)
	_output_path_edit.text = cfg.get_value("dock", "output_dir", DEFAULT_OUTPUT_DIR)
	_project_path_edit.text = cfg.get_value("dock", "build_dir", "")
