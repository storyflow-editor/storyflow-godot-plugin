extends SceneTree
## A live sync that fails tells the dock, so its status does not stay on "Syncing...".
##
##   S1 A project-updated message whose build folder cannot be imported reports a failed sync.
##   S2 A project-updated message with no project path reports a failed sync.
##   S3 The dock shows the failure and goes back to Connected.
##   S4 A sync-failed message from StoryFlow Editor, a sync that did not run there, reports a failed sync.
##
## S3 drives the real dock. Connect saves the dock settings, so the saved file is put back after,
## and the port is one nothing listens on. Nothing polls the socket, so no message is ever sent.

const SETTINGS_PATH := StoryFlowEditorDock.SETTINGS_PATH
const NO_SUCH_PROJECT := "res://tests/no-such-storyflow-project"

var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	_test_sync_reports_failures()
	_test_dock_shows_a_failed_sync()
	_test_editor_reports_a_failed_sync()
	print("Live sync status: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _expect(label: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("FAIL: %s\n  expected %s\n  got      %s" % [label, expected, actual])


func _test_sync_reports_failures() -> void:
	for case in [["S1 a build folder that cannot be imported", {"payload": {"projectPath": NO_SUCH_PROJECT}}],
			["S2 a message with no project path", {"payload": {}}]]:
		var sync := StoryFlowWebSocketSync.new()
		var outcomes := []
		sync.sync_complete.connect(func(_project, _errors): outcomes.append("complete"))
		sync.sync_failed.connect(func(): outcomes.append("failed"))
		sync._handle_project_updated(case[1])
		_expect("%s reports a failed sync" % case[0], outcomes, ["failed"])


func _test_editor_reports_a_failed_sync() -> void:
	var sync := StoryFlowWebSocketSync.new()
	var outcomes := []
	sync.sync_complete.connect(func(_project, _errors): outcomes.append("complete"))
	sync.sync_failed.connect(func(): outcomes.append("failed"))
	sync._handle_message(JSON.stringify({"type": "sync-failed", "payload": {"message": "The build folder is read-only"}}))
	_expect("S4 a sync-failed message reports a failed sync", outcomes, ["failed"])


func _test_dock_shows_a_failed_sync() -> void:
	var had_settings := FileAccess.file_exists(SETTINGS_PATH)
	var saved_settings := FileAccess.get_file_as_string(SETTINGS_PATH) if had_settings else ""
	var dock := StoryFlowEditorDock.new()
	root.add_child(dock)
	dock._sync_port_edit.value = 1
	dock._on_connect_pressed()
	# Connected, as far as the dock can tell, with no socket to send the request on
	dock._ws_sync._is_connected = true
	dock._ws_sync._socket = null
	dock._on_sync_pressed()
	_expect("S3 a requested sync shows Syncing", dock._sync_status_label.text, "Status: Syncing...")
	dock._ws_sync._handle_project_updated({"payload": {"projectPath": NO_SUCH_PROJECT}})
	_expect("S3 a failed sync shows the failure and goes back to Connected",
		[dock._sync_status_label.text, dock._status_label.text], ["Status: Connected", "Sync failed. Check Output log."])
	dock._on_disconnect_pressed()
	root.remove_child(dock)
	dock.free()
	if had_settings:
		var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
		file.store_string(saved_settings)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
