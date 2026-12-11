class_name StoryFlowWebSocketSync
extends RefCounted

signal connected()
signal disconnected()
## Emitted after a sync finished importing. [param error_count] is the number of
## non-fatal write failures the import recorded, so the dock can report a
## partially failed sync instead of an unconditional success.
signal sync_complete(project: StoryFlowProject, error_count: int)
## Emitted when a sync did not happen, so the dock does not keep showing it as in progress: one
## the editor announced could not be imported, or the editor could not run it (its reason is logged).
signal sync_failed()

var _socket: WebSocketPeer = null
var _port: int = 9000
var _is_connected: bool = false
var _reconnect_attempts: int = 0
var _output_dir: String = StoryFlowEditorDock.DEFAULT_OUTPUT_DIR
## What the cleanup after the last sync's import did, see [method get_reconcile_report].
var _reconcile_report: Dictionary = {}

const MAX_RECONNECT_ATTEMPTS := 5

# Preloaded by path: a class added by a plugin update may not be in the global class cache yet when
# this script first loads.
const StoryFlowReconcileScript := preload("res://addons/storyflow/editor/storyflow_reconcile.gd")


func connect_to_editor(port: int = 9000) -> void:
	_port = port
	_reconnect_attempts = 0

	_socket = WebSocketPeer.new()
	var url := "ws://localhost:%d" % _port
	var err := _socket.connect_to_url(url)
	if err != OK:
		push_error("[StoryFlow] WebSocket connection failed: %s" % error_string(err))
		return


func disconnect_from_editor() -> void:
	if _socket:
		_socket.close()
		_socket = null
	_is_connected = false
	disconnected.emit()


func is_connected_to_editor() -> bool:
	return _is_connected


func request_sync() -> void:
	_send_message("request-sync")


func set_output_dir(dir: String) -> void:
	_output_dir = dir


## What the cleanup after the last sync's import did: the report of
## StoryFlowReconcile.after_import, read by the dock on [signal sync_complete].
func get_reconcile_report() -> Dictionary:
	return _reconcile_report


func poll() -> void:
	if _socket == null:
		return

	_socket.poll()

	var state := _socket.get_ready_state()
	match state:
		WebSocketPeer.STATE_OPEN:
			if not _is_connected:
				_is_connected = true
				_reconnect_attempts = 0
				_send_handshake()
				connected.emit()

			while _socket.get_available_packet_count() > 0:
				var packet := _socket.get_packet()
				var text := packet.get_string_from_utf8()
				_handle_message(text)

		WebSocketPeer.STATE_CLOSING:
			pass

		WebSocketPeer.STATE_CLOSED:
			if _is_connected:
				_is_connected = false
				disconnected.emit()

			# Auto-reconnect
			if _reconnect_attempts < MAX_RECONNECT_ATTEMPTS:
				_reconnect_attempts += 1
				var url := "ws://localhost:%d" % _port
				_socket.connect_to_url(url)


func _send_message(type: String, payload: Dictionary = {}) -> void:
	if not _is_connected or _socket == null:
		return
	var msg := { "type": type, "payload": payload }
	_socket.send_text(JSON.stringify(msg))


func _send_handshake() -> void:
	_send_message("connect", {
		"engine": "godot",
		"version": Engine.get_version_info().get("string", ""),
		"pluginVersion": _get_plugin_version(),
	})


static func _get_plugin_version() -> String:
	var cfg := ConfigFile.new()
	if cfg.load("res://addons/storyflow/plugin.cfg") == OK:
		return cfg.get_value("plugin", "version", "unknown")
	return "unknown"


func _handle_message(text: String) -> void:
	var parsed = JSON.parse_string(text)
	if parsed == null or not parsed is Dictionary:
		return

	var msg_type: String = parsed.get("type", "")
	match msg_type:
		"project-updated":
			_handle_project_updated(parsed)
		"sync-failed":
			var payload = parsed.get("payload", {})
			push_error("[StoryFlow] Sync failed in StoryFlow Editor: %s" % (payload.get("message", "") if payload is Dictionary else ""))
			sync_failed.emit()
		"pong":
			pass


func _handle_project_updated(data: Dictionary) -> void:
	# The editor sends { type: "project-updated", payload: { projectPath: "..." } }
	# The projectPath is the absolute path to the StoryFlow project directory.
	# The build files are in projectPath/build/
	_reconcile_report = {}
	var payload: Dictionary = data.get("payload", {})
	var project_path: String = payload.get("projectPath", "")

	if project_path.is_empty():
		push_warning("[StoryFlow] project-updated message missing projectPath")
		sync_failed.emit()
		return

	# Build directory is projectPath/build
	var build_dir: String = project_path.replace("\\", "/") + "/build"

	print("[StoryFlow] Syncing from build directory: %s" % build_dir)

	var importer := StoryFlowImporter.new()
	var project := importer.import_project(build_dir, _output_dir)
	if project:
		_reconcile_report = StoryFlowReconcileScript.new().after_import(importer, project, build_dir, _output_dir)
		# Let the editor see what the import wrote and its cleanup removed
		if Engine.is_editor_hint():
			EditorInterface.get_resource_filesystem().scan()
		sync_complete.emit(project, importer.get_error_count())
	else:
		push_error("[StoryFlow] Failed to import project from sync")
		sync_failed.emit()
