class_name StoryFlowDialogueLog
extends RefCounted

## The dialogue log: each line as shown and each reply chosen, oldest first.
##
## A port of StoryFlow Editor's runtime-dialogue-log.js, without its save and load. Engine state with
## no dependencies: StoryFlowComponent feeds it and UIs only read it, through
## [method StoryFlowComponent.get_dialogue_log].
##
## A line entry is [code]{"seq", "kind": "line", "node_id", "speaker", "text", "blocks"}[/code], its
## blocks a [PackedStringArray]; a reply is [code]{"seq", "kind": "reply", "text"}[/code]. Each entry
## gets the next [code]seq[/code], which only [method clear] starts again.

## Emitted once for each change to the entries.
signal changed

const DEFAULT_LIMIT := 200

var _limit: int = DEFAULT_LIMIT
var _entries: Array = []
## The newest seq handed out.
var _seq: int = 0
## The seq of the entry that follows the line on screen, or null.
var _live = null
## The next present() is a fresh entry into a line.
var _armed: bool = false


func _init(limit: int = DEFAULT_LIMIT) -> void:
	_limit = limit if limit > 0 else DEFAULT_LIMIT


## A fresh entry into a line. It leaves the previous one, even with no [method leave] first: its entry freezes.
func enter() -> void:
	_live = null
	_armed = true


## The line on screen as shown. After [method enter] it adds an entry, when it shows text or blocks; after
## that the entry follows its own line, so a redraw that changes what the line shows changes the entry.
func present(node_id: String, speaker: String, text: String, blocks: PackedStringArray) -> void:
	if _armed:
		_armed = false
		if not text.is_empty() or not blocks.is_empty():
			_seq += 1
			_live = _seq
			_add({"seq": _seq, "kind": "line", "node_id": node_id, "speaker": speaker, "text": text, "blocks": blocks.duplicate()})
		return
	var entry := _find(_live)
	if entry.is_empty() or entry.node_id != node_id or (entry.speaker == speaker and entry.text == text and entry.blocks == blocks):
		return
	entry.speaker = speaker
	entry.text = text
	entry.blocks = blocks.duplicate()
	changed.emit()


## The story takes a wire off the line on screen: its entry keeps what it showed from here on.
func leave() -> void:
	_live = null
	_armed = false


## A chosen option's text. An empty one adds nothing.
func reply(text: String) -> void:
	if text.is_empty():
		return
	_seq += 1
	_add({"seq": _seq, "kind": "reply", "text": text})


## Empties the log and starts seq again.
func clear() -> void:
	var had := not _entries.is_empty()
	_entries = []
	_seq = 0
	_live = null
	_armed = false
	if had:
		changed.emit()


## How far the log reached: [code]{"seq": int, "live": int or null}[/code], for [method restore].
func mark() -> Dictionary:
	return {"seq": _seq, "live": _live}


## Back to a [method mark]: drops the entries made after it and follows its line again. seq never rewinds.
func restore(mark: Dictionary) -> void:
	var kept := []
	for entry in _entries:
		if entry.seq <= mark.seq:
			kept.append(entry)
	var dropped := kept.size() < _entries.size()
	_entries = kept
	_live = null if _find(mark.live).is_empty() else mark.live
	# A restored line whose entry the cap dropped enters anew; one that showed nothing had none to lose.
	_armed = _live == null and mark.live is int
	if dropped:
		changed.emit()


## Copies of the entries, oldest first.
func entries() -> Array:
	var copies := []
	for entry in _entries:
		if entry.kind == "line":
			copies.append({"seq": entry.seq, "kind": "line", "node_id": entry.node_id, "speaker": entry.speaker, "text": entry.text, "blocks": entry.blocks.duplicate()})
		else:
			copies.append({"seq": entry.seq, "kind": "reply", "text": entry.text})
	return copies


func _add(entry: Dictionary) -> void:
	_entries.append(entry)
	if _entries.size() > _limit:
		_entries.pop_front()
	changed.emit()


## The entry with this seq, or an empty Dictionary.
func _find(seq) -> Dictionary:
	if seq is int:
		for i in range(_entries.size() - 1, -1, -1):
			if _entries[i].seq == seq:
				return _entries[i]
	return {}
