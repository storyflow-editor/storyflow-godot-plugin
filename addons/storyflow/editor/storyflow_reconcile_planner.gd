class_name StoryFlowReconcilePlanner
extends RefCounted
## What a sync does with the files earlier syncs made, planned from the ownership record and the
## build. The Unreal plugin's planner, rule for rule, as the Unity plugin's is: see [method plan].
##
## Paths are in the form the record keeps each kind in: a script's is its contents path without
## .json (scripts/main, the key the runtime looks scripts up by), a character's is its record key
## from character-index.json (characters\hero.sfc), a Data Asset's is its id, and a media file's is
## its contents.media path (images/bg.png). A media entry's identity is its path too.
##
## An entry is [code]{ kind, identity, source_path, file, content_hash, pending }[/code], as
## storyflow_import_meta.json keeps it; [code]file[/code] is the file a sync wrote for it, empty for
## a fresh entry and for a character, which is data inside characters.json.

const ImporterScript := preload("res://addons/storyflow/editor/storyflow_importer.gd")

# Why a build reconciles nothing: the values of the plan's skip.

## project.json has no projectId or no contents list: a build from an older StoryFlow Editor.
const SKIP_NO_MANIFEST := "noManifest"
## A contents.scripts id is not 32 lowercase hex characters, or two scripts share one.
const SKIP_INVALID_IDS := "invalidIds"
## A contents path, a script's or a media file's, is absolute or climbs out of the build.
const SKIP_PATH_OUTSIDE_BUILD := "pathOutsideBuild"
## metadata.modified is older than the last build reconciled.
const SKIP_OLDER_BUILD := "olderBuild"

# The kinds of the record's entries, as storyflow_import_meta.json spells them.

const KIND_SCRIPT := "script"
const KIND_CHARACTER := "character"
const KIND_DATA_ASSET := "data_asset"
const KIND_MEDIA := "media"
const KINDS: Array[String] = [KIND_SCRIPT, KIND_CHARACTER, KIND_DATA_ASSET, KIND_MEDIA]

## Where a record entry's file is now, as the caller finds it.
enum Location {
	## In the output folder, where the sync put it for its path.
	INSIDE,
	## In the output folder, somewhere else: moved there by hand.
	INSIDE_ELSEWHERE,
	## Outside the output folder: moved out by hand.
	OUTSIDE,
	## Gone: deleted by hand.
	MISSING,
}


## Plan what a sync does with the files [param previous_meta]'s ownership record lists, from the
## record and [param build]. Pure: it reads the record, the build, where each entry's file is
## ([param location_of], given an entry and answering a [enum Location], asked once per entry and
## never on a skip or a switch) and the content hash of each media file the build holds
## ([param build_media_hashes], by contents.media path, absent for a file not in the build). It
## changes none of them, and the plan shares nothing with them.
##
## [param build] is [code]{ project_id, modified, has_contents, data_only, scripts, characters,
## data_assets, media }[/code]: scripts as [code]{ path, id }[/code] with their contents paths,
## characters as id -> record key from character-index.json, Data Asset ids, media paths.
##
## The plan is [code]{ skip, switched_project, moves, vacate, removals, releases, script_aliases,
## character_aliases, media_held, new_owned }[/code]:
## - [code]moves[/code]: [code]{ entry, to }[/code] for each entry whose file moves to the path
##   [code]to[/code]: its item's path changed, or its file is INSIDE_ELSEWHERE.
## - [code]vacate[/code]: [code]{ entry, for }[/code] for each entry of an item gone from the build,
##   or a kept copy, whose file is INSIDE at the path [code]for[/code] an item of the build now takes.
## - [code]removals[/code]: entries of items gone from the build, and kept copies, holding no path
##   the build takes.
## - [code]releases[/code]: entries whose file was moved out of the output folder: dropped from the
##   record and never touched again.
## - [code]script_aliases[/code] and [code]character_aliases[/code]: an old path to its path now.
## - [code]media_held[/code]: media are neither moved nor removed, in a data-only sync or when a media
##   file the build lists is not in it.
## - [code]new_owned[/code]: the record once every move, vacate and removal is carried out: one entry
##   for each item of the build at its path now, plus the media entries held. A new entry has no file
##   yet: the import makes it. Every file the caller keeps goes back in, pending, at its file now: a
##   removal refused, a vacate it could not carry out. One that shares its item with an entry of the
##   build is a kept copy to the next plan.
##
## Skip: a build reconciles only when it has a project id and a contents list (else noManifest), its
## scripts' ids are 32 lowercase hex characters and unique (invalidIds), every contents path stays
## inside it (pathOutsideBuild, as the launch filter judges a listed path) and its metadata.modified
## is not older than the record's last_reconciled_export (olderBuild; both ISO 8601 UTC times, which
## sort as text), checked in that order. A skipped plan plans nothing and gives back the record's
## entries and aliases as they are.
##
## Project: a record with no project_id adopts the build's project. A record of another project
## switches: the plan starts the record over with the build's items, forgets the previous project's
## entries and aliases and leaves their files as they are.
##
## Otherwise each entry is looked for in the build by its identity: a script by its id, a character by
## its id through character-index.json, a Data Asset by its id, a media file by its path or, failing
## that, by its content hash when no other media entry of the record and no other media file of the
## build has that hash and no entry carries that file on by its path.
## - An entry whose file is MISSING is dropped, and one whose file is OUTSIDE is released. Neither is
##   moved, vacated or removed. An item of theirs still in the build is carried on by another of its
##   entries, or gets a new entry.
## - One entry carries each item on, chosen first among the entries whose file is still in the output
##   folder (INSIDE or INSIDE_ELSEWHERE): the first that is not pending, else the first pending one
##   whose path is the item's path in this build, else the first in record order. An entry whose file
##   is MISSING or OUTSIDE carries only when none of the item's files is in the folder, and is then
##   dropped or released as above, the item getting a new entry. Any other entry is a kept copy: it
##   goes as an item gone from the build would, so it is never moved, carried on or made not pending,
##   and a media copy is never taken for a renamed file.
## - An item still in the build is carried on at its path now, no longer pending, a media file with
##   the hash its file has now. Its file moves there when its path changed or the file is
##   INSIDE_ELSEWHERE.
## - An item gone from the build is vacated when its file is INSIDE at a path an item of the build now
##   takes, and removed otherwise. A kept copy is vacated from a path its own item takes too, a media
##   copy included.
## - Media held: none is moved, vacated or removed, an entry gone from the build and a media copy are
##   kept as they are, and only the media files in the build get new entries.
## - Aliases, for scripts and characters: an item whose path changed gets an alias from its old path
##   to its path now, wherever its file is. An alias the record has follows the item it led to, the
##   one whose entry was at its path and not pending (a pending entry's item had already left the
##   build): to that item's path now when the item moved again (A to B, then B to C, gives A to C and
##   B to C), and gone when the item left the build. An alias goes as well when its old path, free in
##   the previous build, is a real item's again, since a lookup finds the real item first. The aliases
##   of a swap or a rotation stay in the sync that makes them, inert while a real item holds each old
##   path. At a later sync an alias the record has goes when another item held its old path in the
##   previous build: once that item is deleted, the alias would make its path find the item it once
##   named.
##
## Identities, paths and hashes match ignoring case, as the Unreal planner's maps do, while whether a
## path changed, an entry is at its item's path and an alias leads to its own path are decided case
## included. Every build writes its paths and ids in lowercase, so case matters only for hand-made
## input. Scripts and media come in the build's order, characters and Data Assets in id order.
##
## The caller acts on the plan: when skip is empty it records the build's project_id and modified, and
## it carries out removals only after an import that read every script the contents list and
## finished with no errors.
static func plan(previous_meta: Dictionary, build: Dictionary, location_of: Callable, build_media_hashes: Dictionary) -> Dictionary:
	var record := _record_of(previous_meta)
	var result := {
		"skip": _skip_reason(record, build),
		"switched_project": false,
		"moves": [],
		"vacate": [],
		"removals": [],
		"releases": [],
		"script_aliases": {},
		"character_aliases": {},
		"media_held": false,
		"new_owned": [],
	}
	if not result["skip"].is_empty():
		result["new_owned"] = record["owned"]
		result["script_aliases"] = record["script_aliases"]
		result["character_aliases"] = record["character_aliases"]
		return result

	var project_id := _text(build.get("project_id"))
	var switched: bool = not record["project_id"].is_empty() and record["project_id"].nocasecmp_to(project_id) != 0
	result["switched_project"] = switched
	var media: Array = build.get("media", [])
	var media_held: bool = build.get("data_only", false) == true \
		or media.any(func(path): return not build_media_hashes.has(path))
	result["media_held"] = media_held

	# A switch starts the record over: the previous project's entries and aliases are forgotten, its
	# files left alone.
	var old_entries: Array = [] if switched else record["owned"]
	var items := _items_of(build)

	# A media file's content hash recognizes it renamed only when no other media entry of the record
	# and no other media file of the build has it.
	var record_hash_counts := {}
	for entry in old_entries:
		if entry["kind"] == KIND_MEDIA and not entry["content_hash"].is_empty():
			var key: String = entry["content_hash"].to_lower()
			record_hash_counts[key] = record_hash_counts.get(key, 0) + 1
	var build_hash_counts := {}
	var build_path_by_hash := {}
	for path in items.media.paths.values():
		if build_media_hashes.has(path):
			var key: String = str(build_media_hashes[path]).to_lower()
			build_hash_counts[key] = build_hash_counts.get(key, 0) + 1
			build_path_by_hash[key] = path

	# Where each entry's file is, asked once per entry.
	var locations: Array = []
	for entry in old_entries:
		locations.append(location_of.call(entry))

	# One entry carries each item on, the first by this rank: a file still in the output folder
	# (INSIDE or INSIDE_ELSEWHERE) before one MISSING or OUTSIDE, then an entry that is not pending,
	# then a pending one already at the item's path in this build, so a restored item keeps the file at
	# its path. A MISSING or OUTSIDE entry carries only when none of the item's files is in the folder,
	# and is then dropped or released, the item recorded fresh. Any other entry is a kept copy, a file
	# the caller kept for that item, and goes as an item gone from the build.
	for index in old_entries.size():
		var entry: Dictionary = old_entries[index]
		var carriers: Dictionary = items.of(entry["kind"]).carriers
		var key: String = entry["identity"].to_lower()
		if not carriers.has(key):
			carriers[key] = index
		elif _carry_rank(entry, locations[index], items) > _carry_rank(old_entries[carriers[key]], locations[carriers[key]], items):
			carriers[key] = index

	var media_not_listed: Array = []
	for index in old_entries.size():
		var entry: Dictionary = old_entries[index]
		var location: int = locations[index]
		if location == Location.MISSING:
			# Deleted by hand: nothing is left to move or remove.
			continue
		if location == Location.OUTSIDE:
			result["releases"].append(entry.duplicate())
			continue

		var kind: KindItems = items.of(entry["kind"])
		var is_media: bool = entry["kind"] == KIND_MEDIA
		var kept_copy: bool = kind.carriers[entry["identity"].to_lower()] != index
		var path = null if kept_copy else kind.path_of(entry["identity"])
		if path != null:
			# Still in the build: carried on at its path now, its file moved there when it isn't.
			kind.carried[entry["identity"].to_lower()] = true
			if (path != entry["source_path"] or location == Location.INSIDE_ELSEWHERE) and not (is_media and media_held):
				result["moves"].append({"entry": entry.duplicate(), "to": path})
			var next := entry.duplicate()
			next["source_path"] = path
			next["pending"] = false
			if is_media:
				next["identity"] = path
				if build_media_hashes.has(path):
					next["content_hash"] = str(build_media_hashes[path])
			result["new_owned"].append(next)
		elif is_media and not kept_copy:
			# Renamed, removed or held: decided once every media file of the build has been matched by
			# its path.
			media_not_listed.append(entry)
		elif is_media and media_held:
			# A media copy stays as it is while media are held.
			result["new_owned"].append(entry.duplicate())
		elif location == Location.INSIDE and kind.paths.has(entry["source_path"].to_lower()):
			result["vacate"].append({"entry": entry.duplicate(), "for": entry["source_path"]})
		else:
			result["removals"].append(entry.duplicate())

	for entry: Dictionary in media_not_listed:
		if media_held:
			result["new_owned"].append(entry.duplicate())
			continue
		var key: String = entry["content_hash"].to_lower()
		var renamed = null
		if not key.is_empty() and record_hash_counts.get(key, 0) == 1 and build_hash_counts.get(key, 0) == 1:
			renamed = build_path_by_hash[key]
		if renamed != null and not items.media.carried.has(renamed.to_lower()):
			items.media.carried[renamed.to_lower()] = true
			result["moves"].append({"entry": entry.duplicate(), "to": renamed})
			var next := entry.duplicate()
			next["identity"] = renamed
			next["source_path"] = renamed
			next["pending"] = false
			result["new_owned"].append(next)
		else:
			result["removals"].append(entry.duplicate())

	# Every item of the build no entry carries on is new to the record: the import makes its file. A
	# media file not in the build gets no entry: the import makes no copy of it.
	for item in items.listed:
		var hash := ""
		if item["kind"] == KIND_MEDIA:
			if not build_media_hashes.has(item["path"]):
				continue
			hash = str(build_media_hashes[item["path"]])
		var carried: Dictionary = items.of(item["kind"]).carried
		if not carried.has(item["identity"].to_lower()):
			carried[item["identity"].to_lower()] = true
			result["new_owned"].append({"kind": item["kind"], "identity": item["identity"], "source_path": item["path"],
				"file": "", "content_hash": hash, "pending": false})

	if not switched:
		result["script_aliases"] = _plan_aliases(record["script_aliases"], old_entries, KIND_SCRIPT, items.scripts)
		result["character_aliases"] = _plan_aliases(record["character_aliases"], old_entries, KIND_CHARACTER, items.characters)
	return result


## The items of one kind in the build: each one's path by identity, every path taken and those an
## entry carries on, with the record entry chosen to carry each item, by its index in the record. The
## keys are folded to lower case.
class KindItems:
	## Identity -> the item's path, as the build spells it.
	var path_by_id := {}
	## Every path the build takes -> that path, as the build spells it.
	var paths := {}
	## Identities an entry carries on, used as a set.
	var carried := {}
	## Identity -> the index in the record of the entry chosen to carry the item.
	var carriers := {}

	func add(identity: String, path: String) -> void:
		path_by_id[identity.to_lower()] = path
		if not paths.has(path.to_lower()):
			paths[path.to_lower()] = path

	## The item's path in the build, or null when it is not in the build.
	func path_of(identity: String) -> Variant:
		return path_by_id.get(identity.to_lower())


## The build's items by kind, and every item in one list, in the order [method _items_of] adds them.
class BuildItems:
	var scripts := KindItems.new()
	var characters := KindItems.new()
	var data_assets := KindItems.new()
	var media := KindItems.new()
	## [code]{ kind, identity, path }[/code] for each item.
	var listed: Array = []

	func of(kind: String) -> KindItems:
		match kind:
			KIND_SCRIPT:
				return scripts
			KIND_CHARACTER:
				return characters
			KIND_DATA_ASSET:
				return data_assets
		return media

	func add(kind: String, identity: String, path: String) -> void:
		of(kind).add(identity, path)
		listed.append({"kind": kind, "identity": identity, "path": path})


## The items of [param build], with identities and paths in the form the record keeps them: scripts
## and media in the build's order, characters and Data Assets in id order.
static func _items_of(build: Dictionary) -> BuildItems:
	var items := BuildItems.new()
	for listed_script in build.get("scripts", []):
		items.add(KIND_SCRIPT, _text(listed_script.get("id")), _text(listed_script.get("path")).trim_suffix(".json"))
	var characters: Dictionary = build.get("characters", {})
	for id in _in_id_order(characters.keys()):
		items.add(KIND_CHARACTER, id, _text(characters[id]))
	for id in _in_id_order(build.get("data_assets", [])):
		items.add(KIND_DATA_ASSET, id, id)
	for path in build.get("media", []):
		items.add(KIND_MEDIA, _text(path), _text(path))
	return items


static func _in_id_order(ids: Array) -> Array:
	var ordered: Array = []
	for id in ids:
		ordered.append(_text(id))
	ordered.sort()
	return ordered


## The ownership record [param meta] holds, read without ever failing: entries as fresh copies, an
## entry that is not an object or of no kind this planner knows left out, a field that is not text
## read as empty and an alias that is not text dropped.
static func _record_of(meta: Dictionary) -> Dictionary:
	var owned: Array = []
	var entries = meta.get("owned_files")
	if entries is Array:
		for entry in entries:
			if entry is Dictionary and _text(entry.get("kind")) in KINDS:
				var pending = entry.get("pending")
				owned.append({
					"kind": entry["kind"],
					"identity": _text(entry.get("identity")),
					"source_path": _text(entry.get("source_path")),
					"file": _text(entry.get("file")),
					"content_hash": _text(entry.get("content_hash")),
					"pending": pending is bool and pending,
				})
	return {
		"project_id": _text(meta.get("project_id")),
		"last_reconciled_export": _text(meta.get("last_reconciled_export")),
		"owned": owned,
		"script_aliases": _aliases_of(meta.get("script_aliases")),
		"character_aliases": _aliases_of(meta.get("character_aliases")),
	}


static func _aliases_of(value) -> Dictionary:
	var aliases := {}
	if value is Dictionary:
		for from in value:
			if from is String and value[from] is String:
				aliases[from] = value[from]
	return aliases


static func _text(value) -> String:
	return value if value is String else ""


## Why the build reconciles nothing, or empty when it reconciles. The reasons are checked in this
## order.
static func _skip_reason(record: Dictionary, build: Dictionary) -> String:
	if _text(build.get("project_id")).is_empty() or build.get("has_contents") != true:
		return SKIP_NO_MANIFEST

	# A script with no id, a malformed one or another script's would match no entry and read as
	# deleted.
	var scripts: Array = build.get("scripts", [])
	var ids := {}
	for listed_script in scripts:
		var id := _text(listed_script.get("id"))
		if not _is_script_id(id) or ids.has(id.to_lower()):
			return SKIP_INVALID_IDS
		ids[id.to_lower()] = true

	# The launch filter's rule, so a path it would refuse to load never reconciles.
	for listed_script in scripts:
		if not ImporterScript._stays_inside(_text(listed_script.get("path"))):
			return SKIP_PATH_OUTSIDE_BUILD
	for path in build.get("media", []):
		if not ImporterScript._stays_inside(_text(path)):
			return SKIP_PATH_OUTSIDE_BUILD

	# ISO 8601 UTC times, as StoryFlow Editor writes them, sort as text.
	var last: String = record["last_reconciled_export"]
	if not last.is_empty() and _text(build.get("modified")) < last:
		return SKIP_OLDER_BUILD
	return ""


## True for a script id as StoryFlow Editor gives one: 32 lowercase hex characters.
static func _is_script_id(id: String) -> bool:
	if id.length() != 32:
		return false
	for index in id.length():
		var code := id.unicode_at(index)
		if not ((code >= 0x30 and code <= 0x39) or (code >= 0x61 and code <= 0x66)):
			return false
	return true


## How strongly [param entry] claims to carry its item on: 3 for a file still in the output folder,
## plus 2 for an entry that is not pending, or 1 for a pending one already at the item's path in this
## build. The path compares case included, as a move is decided.
static func _carry_rank(entry: Dictionary, location: int, items: BuildItems) -> int:
	var in_folder := location == Location.INSIDE or location == Location.INSIDE_ELSEWHERE
	var path = items.of(entry["kind"]).path_of(entry["identity"])
	var standing := 2 if not entry["pending"] else (1 if path != null and path == entry["source_path"] else 0)
	return (3 if in_folder else 0) + standing


## One kind's aliases after this build: the record's own, each following the item it leads to, but
## those whose old path another item held in the previous build, plus one from the old path of each
## item whose path changed, less those leading to their own path and those whose old path, free in
## the previous build, is a real item's again.
static func _plan_aliases(old_aliases: Dictionary, old_entries: Array, kind: String, now: KindItems) -> Dictionary:
	# The item at each path of the previous build. A pending entry's item had already left it.
	var previous_at := {}
	for entry in old_entries:
		if entry["kind"] == kind and not entry["pending"] and not previous_at.has(entry["source_path"].to_lower()):
			previous_at[entry["source_path"].to_lower()] = entry["identity"]

	# Old path, folded -> [old path, path now], in the order they are added, a later alias from a path
	# taking the place of an earlier one from it.
	var leads := {}
	for from in old_aliases:
		var identity = previous_at.get(old_aliases[from].to_lower())
		var path = now.path_of(identity) if identity != null else null
		# A swap's or a rotation's alias, inert while another item held its old path, is not carried:
		# once that item goes it would make the path find the item it once named
		var held_by = previous_at.get(from.to_lower())
		if path != null and (held_by == null or held_by.to_lower() == identity.to_lower()):
			leads[from.to_lower()] = [from, path]
	for entry in old_entries:
		if entry["kind"] != kind:
			continue
		var path = now.path_of(entry["identity"])
		if path != null and path != entry["source_path"]:
			leads[entry["source_path"].to_lower()] = [entry["source_path"], path]

	var aliases := {}
	for key in leads:
		var from: String = leads[key][0]
		var to: String = leads[key][1]
		if from != to and not (now.paths.has(key) and not previous_at.has(key)):
			aliases[from] = to
	return aliases
