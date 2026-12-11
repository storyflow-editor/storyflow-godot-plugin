extends SceneTree
## What Live Sync leaves in the output folder: the launch filter, the ownership record kept in
## storyflow_import_meta.json, the reconcile planner, the cleanup after each import and the aliases a
## launched game finds moved scripts and characters by.
##
## A launched game reloads the output folder, so a script an earlier sync left there must not come
## back at the next launch. The reload loads only the scripts project.json's contents list names,
## else those the last sync recorded in the metadata, else every script file there as before. Every
## import writes what the game needs to find and load its project, and a clean sync of a build that
## lists its contents records what it wrote there, so a later sync can tell its own files from
## anything else.
##
## The planner (StoryFlowReconcilePlanner) is the Unreal plugin's, rule for rule, and so are its
## tests: P1 to P23 of the planner table the three plugins share, the kept copy and carrier cases,
## the aliases a swap leaves, one test per skip reason, then what GDScript adds as Unity's C# does
## (the planner leaves the record as it was and reads a damaged one). Each writes a record and a
## build by hand, says where each entry's file is (Inside unless placed) and reads the plan. Paths
## are in the form the plan uses: a script's contents path without .json, a character's record key,
## a Data Asset's id and a media path.
##
## The cleanup (StoryFlowReconcile) runs after each import from the dock and Live Sync. The trash
## is stood in for in every test, so no file ever reaches the system's trash:
##   R1  Files of items deleted in StoryFlow Editor go to the trash with their .import, and leave
##       the record. A medium goes because nothing in StoryFlow Editor uses it any more.
##   R2  A file the trash refuses is kept, listed and recorded pending, and goes at a later sync.
##   R3  A copy another current media path still flattens to is never removed, nor is a renamed
##       medium's copy that the new path flattens to as well.
##   R4  A .tscn, .tres or .gd naming a copy's res:// path or uid keeps it, and lists what uses it,
##       a scene inside the output folder too; a script needs no such check.
##   R5  Folders the removals emptied are pruned bottom-up, never the output root.
##   R6  Nothing runs when the build and output folders are the same, however they are spelled, and
##       the record stays as it was even when the importer rewrote it.
##   R7  Paths are compared after globalize_path, simplify_path and case folding, and an output
##       folder typed with backslashes is the same folder.
##   R8  In-place images, originals in StoryFlow Editor's content folder, are never touched.
##   R9  A build without contents changes nothing, and the dock says once that a newer StoryFlow
##       Editor enables cleanup.
##   R10 With the output folder holding the content folder or set to res://, only recorded files
##       are ever touched.
##   R11 An import with errors reconciles nothing and leaves the record as the importer kept it.
##   R12 A skipped build, and one that lacks a listed script, keep the previous record exactly.
##   R13 A moved script's old file goes and its alias is recorded; a moved character is aliased.
##   R14 A build of another project switches the folder: its own items recorded, nothing removed.
##   R15 Media are held in a data-only sync: neither removed nor recorded as gone, and the report
##       says why.
##   R16 A deleted script's path taken by a new one: the file is the new script's, nothing goes.
##   R17 A Live Sync shows its report in the dock.
##   R18 What names a copy is read through a seam: project.godot naming a copy keeps it, and a file
##       or folder that can't be read keeps every media file the sync would remove.
##   R19 A recorded file goes only where a sync writes a file of its kind; anything else a record
##       names is listed and never touched.
##   R20 A script named like a sidecar in a folder below the root is a script: synced, recorded,
##       loaded at launch and removed once deleted. Sidecars are only at the root.
##   R21 A build that lists its contents without character-index.json or data-assets.json is torn:
##       it imports, reconciles nothing, keeps the record and names the missing file.
##   R22 A build whose skippedSources lists files StoryFlow Editor could not read reconciles nothing,
##       naming the first and how many more; an empty list skips nothing.
##   R23 A full sync whose build lacks a media file it lists holds media and names the file.
##   R24 A file that holds bytes but reads as no text keeps every media file the sync would remove.
##   R25 A C# file naming a copy keeps it.
##   R26 A long report never pushes the dock's Import Project and Clean Up Leftovers out of view.
##
## Syncs from before the ownership record left files no sync can tell apart by itself. The editor's
## Clean Up Leftovers finds them, previews them and cleans up those the user ticks:
##   C1 Leftovers are found anywhere in the output folder: StoryFlow script files that neither the
##      contents list nor the record names, and copies in its images, audio and media folders that no
##      current media path flattens to.
##   C2 Never a leftover: sidecars, the metadata, project.json, Godot's .import and .uid files, hidden
##      files, files outside those shapes, a .json that is no StoryFlow script, what the record holds,
##      another sync's output folder or a build folder inside the output folder, anything outside it.
##      Sidecar names compare as the importer's sweep compares them, so the two never disagree.
##   C3 Each reconciling sync counts the leftovers and names the command, in its report and the
##      dock; a sync that reconciles nothing counts none.
##   C4 A leftover script pairs with the one current script it shares a node id other than "0"
##      with, and only the command pairs: a sync reads the text of what it counts, never a current
##      script.
##   C5 The clean up removes the chosen leftovers through the cleanup's removal path, keeps every
##      copy when a file that could name one can't be read, gives a removed paired script an alias and
##      leaves what is no longer a leftover alone.
##   C6 What the user leaves unticked, and what a project switch forgets, is left alone: neither
##      counted nor listed, through syncs that reconcile nothing, until the record owns it again or
##      the file is gone.
##   C7 The dock previews each leftover ticked and removes nothing until the preview is confirmed,
##      then acts on the ticked ones alone; it waits while a game runs or files are imported.
##   C8 A record that can't be written is reported: the removed scripts' old paths find nothing, and
##      syncs still count the files left unticked.
##   C9 After a sync from an older StoryFlow Editor, or one whose contents list can't be read, the
##      dock says nothing can be told yet and asks for a sync from a newer StoryFlow Editor.
##   C10 With the output folder at res://, res://addons and .godot are never searched and only
##       StoryFlow scripts are leftovers: never an add-on's file, the user's own JSON or any media.
##   C11 Media are leftovers only in a dedicated output folder: never in one holding StoryFlow
##       Editor's project, its content folder with it, or holding res://. Nothing of that project is
##       a leftover.
##
##   L1 A stale script in the output is not loaded at launch when project.json lists its contents.
##   L2 Nor when only the metadata lists the scripts (a build from an older StoryFlow Editor).
##   L3 With neither list the launch sweeps the folder as before.
##   L4 Scripts inline in project.json still load beside either list.
##   L5 A listed script missing at launch is reported and counted, never replaced by a sweep.
##   L6 A contents list that can't be read falls back to the metadata's list.
##   L7 A listed path that is absolute or climbs out of the folder is reported and never loaded.
##   M1 An import with errors still writes what the game needs, an image newly used in place
##      included, and keeps the record the last clean sync wrote.
##   M2 A clean sync of a build with contents records what it wrote: the record keys, each listed
##      script and each media copy, no sidecar and no .import file.
##   M3 An image used in place is never recorded.
##   M4 An older StoryFlow Editor's build, one whose contents can't be read and one with no project
##      id keep the previous record, and the import goes on.
##   M5 Reading a contents list never fails, whatever its shape.
##   M6 The dock's save after a sync, with errors or not, keeps the record.
##   M7 A first sync with one error still leaves metadata the manager loads the project by.
##   M8 An import without the cleanup, as the .storyflow import plugin's, keeps the aliases and the
##      characters of the same project and the files Clean Up Leftovers leaves alone.
##   M9 The dock leaves a metadata file it can't read as it is and reports it.
##
## A launched game reads the aliases the last sync recorded, so what still names the path a script or
## character had before it moved in StoryFlow Editor finds it, with one warning a run naming both
## paths. Each test plays the project as a game does, with the manager where components find it:
##   A1 A component naming a script's old path starts the moved script; the manager reads the aliases
##      from the metadata, warns once a run and again each time it loads the project.
##   A2 A Run Script naming a script's old path reaches the moved script.
##   A3 A character's old path finds the moved character: the component's reads and writes, the
##      manager's and the project's lookups, during a dialogue too.
##   A4 A save holding a character's old key loads its state at the key it has now, and the next save
##      writes the new key in the same format.
##   A5 A real script or character always wins over an alias, and an alias to nothing finds nothing.
##   A6 A save's keys stay where a real character wins and where several lead to one character,
##      whatever the order of the save.
##   A7 A script moved and then deleted fails as a deleted script always has: its alias is gone.
##   A8 The manager takes only aliases from text to text from the metadata.
##   A9 A lookup that finds its item answers before the aliases, however often it is polled.
##   A10 A character variable holding an old path finds the moved character in every node lane that
##       looks a character up by path: Get Character Var, its map read, {who.Coins} and
##       {Character.Coins} in a line, and the line's speaker, recorded under its key now.
##   A11 Going back to a line spoken through an old path restores it, speaker and all.
##   A12 script_started and script_ended carry the path a script has now, however it was reached.
##   A13 A project a game loads itself, with load_project_local, finds old paths too.
##   A14 A script rotated away from a path and then deleted there leaves that path finding nothing.
##
## Run from the repository root (import first to build the class cache):
##   godot --headless --import
##   godot --headless --script res://tests/test_live_sync_reconcile.gd
## Or: powershell -File tests/run_tests.ps1 -GodotExe <path-to-godot>

const ComponentScript := preload("res://addons/storyflow/core/storyflow_component.gd")
const Graph := preload("res://tests/data_asset_test_graph.gd")
const Handles := preload("res://addons/storyflow/core/storyflow_handles.gd")
const ImporterScript := preload("res://addons/storyflow/editor/storyflow_importer.gd")
const DockScript := preload("res://addons/storyflow/editor/storyflow_editor_dock.gd")
const ManagerScript := preload("res://addons/storyflow/core/storyflow_manager.gd")
const PlannerScript := preload("res://addons/storyflow/editor/storyflow_reconcile_planner.gd")
const ReconcileScript := preload("res://addons/storyflow/editor/storyflow_reconcile.gd")
const SaveScript := preload("res://addons/storyflow/core/storyflow_save_data.gd")
const Types := preload("res://addons/storyflow/core/storyflow_types.gd")
const VariantScript := preload("res://addons/storyflow/core/storyflow_variant.gd")

const META_NAME := "storyflow_import_meta.json"
const SETTINGS_PATH := DockScript.SETTINGS_PATH
const RECORD_KEYS := ["record_version", "project_id", "last_reconciled_export", "owned_files",
	"script_aliases", "character_aliases"]
const PROJECT_ID := "5d0f8a52-3c1e-4b7a-9f26-0c4d8e1b7a93"
const OTHER_PROJECT_ID := "0b9e8d7c-6a5f-4e3d-8c2b-1a0f9e8d7c6b"
const EXPORTED_AT := "2026-11-19T10:00:00.000Z"
const MAIN_ID := "0f1e2d3c4b5a69788796a5b4c3d2e1f0"
const INTRO_ID := "a1b2c3d4e5f60718293a4b5c6d7e8f90"
const OLD_ID := "11112222333344445555666677778888"

# The planner tests' record and builds: the export the record last reconciled, and a later one,
# the export time of every build unless set.
const LAST_EXPORT := "2026-11-17T09:00:00.000Z"
const NEXT_EXPORT := "2026-11-18T10:30:00.000Z"

# Script ids, named after the table's scripts a, b, c, d and e.
const ID_A := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const ID_B := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const ID_C := "cccccccccccccccccccccccccccccccc"
const ID_D := "dddddddddddddddddddddddddddddddd"
const ID_E := "eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee"

const HERO := "da_hero0001"
const SWORD := "da_sword0001"
const BLADE := "da_blade0002"
const VILLAIN := "da_villain02"

# The hero's record key before and after it moves in StoryFlow Editor, and the villain's, which never
# moves.
const OLD_HERO := "characters\\hero.sfc"
const NEW_HERO := "characters\\heroes\\hero.sfc"
const VILLAIN_KEY := "characters\\villain.sfc"

# The warnings an old path gives.
const INTRO_MOVED := "StoryFlow: Script 'scripts/intro' moved to 'act1/intro' in StoryFlow Editor. The old path still finds it, but update the reference to the new path."
const HERO_MOVED := "StoryFlow: Character 'characters\\hero.sfc' moved to 'characters\\heroes\\hero.sfc' in StoryFlow Editor. The old path still finds it, but update the reference to the new path."

# The record's kinds, as storyflow_import_meta.json spells them.
const SCRIPT := "script"
const CHARACTER := "character"
const DATA_ASSET := "data_asset"
const MEDIA := "media"

var _checks: int = 0
var _failures: int = 0
## Scratch space outside the Godot project.
var _temp_root: String = ""
## Scratch space inside the Godot project, where images are used in place.
var _inside_root: String = ""
## Every path the reconcile handed the trash, as it handed them.
var _trashed: Array = []
## Paths the trash refuses.
var _trash_refuses: Array = []
## The save slots the alias tests wrote, removed at the end.
var _save_slots: Array = []


func _initialize() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	_temp_root = OS.get_user_data_dir().path_join("sf_live_sync_reconcile_%d" % stamp)
	_inside_root = "res://tests/_live_sync_reconcile_tmp_%d" % stamp
	DirAccess.make_dir_recursive_absolute(_temp_root)
	# Every reconcile this test runs, the dock's and Live Sync's included, uses the stand-in
	var real_trash: Callable = ReconcileScript.trash
	ReconcileScript.trash = _trash
	var had_saves := DirAccess.dir_exists_absolute(SaveScript.SAVE_DIR)

	_test_plan_p1()
	_test_plan_p2()
	_test_plan_p3()
	_test_plan_p4()
	_test_plan_p5()
	_test_plan_p6()
	_test_plan_p7()
	_test_plan_p8()
	_test_plan_p9()
	_test_plan_p10()
	_test_plan_p11()
	_test_plan_p12()
	_test_plan_p13()
	_test_plan_p14()
	_test_plan_p15()
	_test_plan_p16()
	_test_plan_p17()
	_test_plan_p18()
	_test_plan_p19()
	_test_plan_p20()
	_test_plan_p21()
	_test_plan_p22()
	_test_plan_p23()
	_test_plan_kept_copy()
	_test_plan_restored_kept_copies()
	_test_plan_carrier_in_folder()
	_test_plan_carried_swap_aliases_go()
	_test_plan_skip_no_manifest()
	_test_plan_skip_invalid_ids()
	_test_plan_skip_path_outside_build()
	_test_plan_skip_older_build()
	_test_plan_is_pure_and_deterministic()
	_test_plan_reads_a_damaged_record()

	_test_stale_script_is_not_loaded_with_contents()
	_test_stale_script_is_not_loaded_with_meta_script_paths()
	_test_launch_without_either_list_sweeps()
	_test_inline_scripts_still_load()
	_test_listed_script_missing_at_launch_is_reported()
	_test_unreadable_contents_falls_back_to_the_meta_list()
	_test_listed_paths_outside_the_folder_are_never_loaded()
	_test_import_with_errors_writes_what_the_game_needs()
	_test_clean_sync_records_what_it_wrote()
	_test_image_used_in_place_is_never_recorded()
	_test_other_builds_keep_the_previous_record()
	_test_reading_contents_never_fails()
	_test_dock_save_keeps_the_record()
	_test_first_sync_with_an_error_still_loads()
	_test_an_import_without_the_cleanup_keeps_what_only_it_records()
	_test_the_dock_leaves_an_unreadable_metadata_file_alone()

	_test_deleted_files_go_to_the_trash()
	_test_a_refused_trash_keeps_the_file()
	_test_current_flattened_copies_are_never_removed()
	_test_scenes_naming_a_copy_keep_it()
	_test_emptied_folders_are_pruned()
	_test_nothing_runs_in_the_build_folder()
	_test_paths_compare_canonically()
	_test_in_place_images_are_never_touched()
	_test_build_without_contents_changes_nothing()
	_test_only_recorded_files_are_touched()
	_test_import_with_errors_reconciles_nothing()
	_test_skipped_builds_keep_the_record()
	_test_moved_items_are_aliased()
	_test_another_project_switches_the_folder()
	_test_data_only_sync_holds_media()
	_test_reused_path_belongs_to_the_new_script()
	_test_live_sync_shows_its_report()
	_test_unreadable_files_keep_media()
	_test_only_files_where_syncs_write_them_go()
	_test_scripts_named_like_sidecars_are_scripts()
	_test_a_torn_build_reconciles_nothing()
	_test_skipped_sources_reconcile_nothing()
	_test_a_missing_media_file_is_named()
	_test_a_file_read_short_keeps_media()
	_test_csharp_naming_a_copy_keeps_it()
	_test_a_long_report_keeps_the_dock_buttons_in_view()

	_test_leftovers_are_found()
	_test_what_is_never_a_leftover()
	_test_a_sync_counts_the_leftovers()
	_test_leftover_scripts_pair_by_node_ids()
	_test_clean_up_removes_the_chosen_leftovers()
	_test_clean_up_keeps_copies_it_cant_check()
	_test_leftovers_left_alone()
	_test_a_switch_leaves_the_other_projects_files_alone()
	_test_the_dock_previews_before_it_removes()
	_test_a_record_that_cant_be_written_is_reported()
	_test_an_older_sync_asks_for_a_newer_one()
	_test_an_output_at_the_project_root_offers_only_scripts()
	_test_media_only_from_a_dedicated_output()

	_test_old_script_path_starts_the_moved_script()
	_test_run_script_into_a_moved_script()
	_test_old_character_path_finds_the_moved_character()
	_test_save_with_an_old_character_key_loads()
	_test_real_items_win_over_aliases()
	_test_saved_keys_stay_where_a_real_character_wins()
	_test_moved_then_deleted_script_is_not_found()
	_test_the_manager_reads_well_formed_aliases_only()
	_test_lookups_that_find_their_item_skip_the_aliases()
	_test_character_variable_holding_an_old_path()
	_test_going_back_to_a_line_spoken_through_an_old_path()
	_test_script_events_carry_the_path_now()
	_test_a_project_a_game_loads_finds_old_paths()
	_test_rotated_then_deleted_script_is_not_found()

	ReconcileScript.trash = real_trash
	_rm_rf(_temp_root)
	_rm_rf(_inside_root)
	for slot in _save_slots:
		SaveScript.delete_save(slot)
	if not had_saves:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveScript.SAVE_DIR).trim_suffix("/"))

	if _failures == 0:
		print("ALL %d CHECKS PASSED" % _checks)
	else:
		print("%d OF %d CHECKS FAILED" % [_failures, _checks])
	print("Live sync reconcile: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


# =============================================================================
# The planner: P1 to P23 of the table the three plugins share
# =============================================================================

## P1: an empty record and a build with ids: the record adopts the build's project and lists every
## item.
func _test_plan_p1() -> void:
	var build = _plan_build() \
		.with_script("scripts/main.json", ID_A).with_script("act1/intro.json", ID_B) \
		.with_character(HERO, "characters\\hero.sfc") \
		.with_data_asset(SWORD) \
		.with_media("images/bg.png", "hash-bg").with_media("audio/intro/intro_01.mp3", "hash-intro")
	var plan := _plan_for({}, build)

	_reconciles("P1 adopting", plan)
	_nothing_done("P1 adopting", plan)
	_check("P1 no script aliases", plan["script_aliases"].is_empty())
	_check("P1 no character aliases", plan["character_aliases"].is_empty())
	_check("P1 media are not held", not plan["media_held"])
	_check("P1 the record lists every item (got %d)" % plan["new_owned"].size(), plan["new_owned"].size() == 6)
	_recorded("P1 the main script", plan, SCRIPT, ID_A, "scripts/main", null)
	_recorded("P1 the intro script", plan, SCRIPT, ID_B, "act1/intro", null)
	_recorded("P1 the hero", plan, CHARACTER, HERO, "characters\\hero.sfc", null)
	_recorded("P1 the sword", plan, DATA_ASSET, SWORD, SWORD, null)
	_recorded("P1 the background", plan, MEDIA, "images/bg.png", "images/bg.png", null)
	_recorded("P1 the intro line", plan, MEDIA, "audio/intro/intro_01.mp3", "audio/intro/intro_01.mp3", null)
	_check("P1 the background's content hash", _hash_of(plan, "images/bg.png") == "hash-bg")


## P2: script a moved from scripts/x.json to act1/x.json.
func _test_plan_p2() -> void:
	var a := _script_entry(ID_A, "scripts/x")
	var plan := _plan_for(_plan_record([a]), _plan_build().with_script("act1/x.json", ID_A))

	_reconciles("P2 a moved", plan)
	_check("P2 one move", plan["moves"].size() == 1)
	_moves("P2 a", plan, a, "act1/x")
	_check("P2 nothing vacated", plan["vacate"].is_empty())
	_check("P2 nothing removed", plan["removals"].is_empty())
	_check("P2 one script alias, scripts/x to act1/x (got %s)" % [plan["script_aliases"]],
		plan["script_aliases"] == {"scripts/x": "act1/x"})
	_check("P2 the record lists a alone", plan["new_owned"].size() == 1)
	_recorded("P2 a", plan, SCRIPT, ID_A, "act1/x", a)


## P3: a folder of three scripts moved into act1.
func _test_plan_p3() -> void:
	var a := _script_entry(ID_A, "chapter1/a")
	var b := _script_entry(ID_B, "chapter1/b")
	var c := _script_entry(ID_C, "chapter1/c")
	var build = _plan_build().with_script("act1/chapter1/a.json", ID_A) \
		.with_script("act1/chapter1/b.json", ID_B).with_script("act1/chapter1/c.json", ID_C)
	var plan := _plan_for(_plan_record([a, b, c]), build)

	_reconciles("P3 a folder moved", plan)
	_check("P3 three moves", plan["moves"].size() == 3)
	_moves("P3 a", plan, a, "act1/chapter1/a")
	_moves("P3 b", plan, b, "act1/chapter1/b")
	_moves("P3 c", plan, c, "act1/chapter1/c")
	_check("P3 three script aliases, each to its path now (got %s)" % [plan["script_aliases"]],
		plan["script_aliases"] == {"chapter1/a": "act1/chapter1/a", "chapter1/b": "act1/chapter1/b",
			"chapter1/c": "act1/chapter1/c"})
	_check("P3 nothing removed", plan["removals"].is_empty())
	_check("P3 the record lists the three scripts", plan["new_owned"].size() == 3)


## P4: scripts a and b swap paths: two moves and two aliases. The aliases are inert, since a lookup
## tries an alias only for a path no real script has, and they go at the next sync: each old path
## held the other script in the previous build (SwapAliases has why).
func _test_plan_p4() -> void:
	var a := _script_entry(ID_A, "scripts/x")
	var b := _script_entry(ID_B, "scripts/y")
	var build = _plan_build().with_script("scripts/x.json", ID_B).with_script("scripts/y.json", ID_A)
	var plan := _plan_for(_plan_record([a, b]), build)

	_reconciles("P4 a swap", plan)
	_check("P4 two moves", plan["moves"].size() == 2)
	_moves("P4 a", plan, a, "scripts/y")
	_moves("P4 b", plan, b, "scripts/x")
	_check("P4 nothing vacated: both items are still in the build", plan["vacate"].is_empty())
	_check("P4 nothing removed", plan["removals"].is_empty())
	_check("P4 two script aliases (got %s)" % [plan["script_aliases"]],
		plan["script_aliases"] == {"scripts/x": "scripts/y", "scripts/y": "scripts/x"})
	_recorded("P4 a", plan, SCRIPT, ID_A, "scripts/y", a)
	_recorded("P4 b", plan, SCRIPT, ID_B, "scripts/x", b)

	# The next sync of the same build moves and removes nothing, and the swap's aliases go: neither
	# old path was ever free.
	var next := _plan_record(plan["new_owned"])
	next["script_aliases"] = plan["script_aliases"]
	var again := _plan_for(next, build)
	_nothing_done("P4 the same build again", again)
	_check("P4 the same build again drops the swap's aliases (got %s)" % [again["script_aliases"]],
		again["script_aliases"].is_empty())


## P5: script a deleted; b stays.
func _test_plan_p5() -> void:
	var a := _script_entry(ID_A, "scripts/x")
	var b := _script_entry(ID_B, "scripts/y")
	var plan := _plan_for(_plan_record([a, b]), _plan_build().with_script("scripts/y.json", ID_B))

	_reconciles("P5 a deleted", plan)
	_check("P5 one removal", plan["removals"].size() == 1)
	if plan["removals"].size() == 1:
		_check("P5 a is removed", plan["removals"][0]["identity"] == ID_A)
		_check("P5 the removal names a's file", plan["removals"][0]["file"] == a["file"])
	_check("P5 nothing vacated", plan["vacate"].is_empty())
	_check("P5 nothing moves", plan["moves"].is_empty())
	_check("P5 no script aliases", plan["script_aliases"].is_empty())
	_check("P5 the record lists b alone", plan["new_owned"].size() == 1)
	_recorded("P5 b", plan, SCRIPT, ID_B, "scripts/y", b)


## P6: a deleted, and a new script c made at a's path: a's file makes way, c is imported fresh.
func _test_plan_p6() -> void:
	var a := _script_entry(ID_A, "scripts/x")
	var record := _plan_record([a])
	var build = _plan_build().with_script("scripts/x.json", ID_C)
	var plan := _plan_for(record, build)

	_reconciles("P6 a path reused", plan)
	_check("P6 one vacate", plan["vacate"].size() == 1)
	if plan["vacate"].size() == 1:
		_check("P6 a is vacated", plan["vacate"][0]["entry"]["identity"] == ID_A)
		_check("P6 a is vacated for its path", plan["vacate"][0]["for"] == "scripts/x")
		_check("P6 the vacate names a's file", plan["vacate"][0]["entry"]["file"] == a["file"])
	_check("P6 a is vacated, not removed after the import", plan["removals"].is_empty())
	_check("P6 nothing moves", plan["moves"].is_empty())
	_check("P6 the record lists c alone", plan["new_owned"].size() == 1)
	_recorded("P6 c", plan, SCRIPT, ID_C, "scripts/x", null)

	# A file moved elsewhere by hand no longer holds the path: removed after the import like any
	# other, not vacated.
	var moved := _plan_for(record, build, _placed([a], PlannerScript.Location.INSIDE_ELSEWHERE))
	_check("P6 a moved by hand: nothing vacated", moved["vacate"].is_empty())
	_check("P6 a moved by hand: one removal, a",
		moved["removals"].size() == 1 and moved["removals"][0]["identity"] == ID_A)


## P7: a script deleted and made again at the same path gets the same path-derived id: the import
## updates it in place.
func _test_plan_p7() -> void:
	var a := _script_entry(ID_A, "scripts/x")
	var plan := _plan_for(_plan_record([a]), _plan_build().with_script("scripts/x.json", ID_A))

	_reconciles("P7 made again", plan)
	_nothing_done("P7 made again", plan)
	_check("P7 no script aliases", plan["script_aliases"].is_empty())
	_check("P7 the record lists a alone", plan["new_owned"].size() == 1)
	_recorded("P7 a", plan, SCRIPT, ID_A, "scripts/x", a)


## P8: character da_hero0001 moved: it moves and its old record key leads to the new one.
func _test_plan_p8() -> void:
	var hero := _character_entry(HERO, "characters\\hero.sfc")
	var plan := _plan_for(_plan_record([hero]), _plan_build().with_character(HERO, "characters\\heroes\\hero.sfc"))

	_reconciles("P8 a character moved", plan)
	_check("P8 one move", plan["moves"].size() == 1)
	_moves("P8 the hero", plan, hero, "characters\\heroes\\hero.sfc")
	_check("P8 one character alias, the old key to the new key (got %s)" % [plan["character_aliases"]],
		plan["character_aliases"] == {"characters\\hero.sfc": "characters\\heroes\\hero.sfc"})
	_check("P8 no script aliases", plan["script_aliases"].is_empty())
	_check("P8 nothing removed", plan["removals"].is_empty())
	_recorded("P8 the hero", plan, CHARACTER, HERO, "characters\\heroes\\hero.sfc", hero)


## P9: Data Asset da_blade0002 gone from data-assets.json; da_sword0001 stays.
func _test_plan_p9() -> void:
	var sword := _data_asset_entry(SWORD)
	var blade := _data_asset_entry(BLADE)
	var plan := _plan_for(_plan_record([sword, blade]), _plan_build().with_data_asset(SWORD))

	_reconciles("P9 a Data Asset deleted", plan)
	_check("P9 one removal, the blade", plan["removals"].size() == 1 and plan["removals"][0]["identity"] == BLADE)
	_check("P9 nothing moves", plan["moves"].is_empty())
	_check("P9 nothing vacated", plan["vacate"].is_empty())
	_check("P9 the record lists the sword alone", plan["new_owned"].size() == 1)
	_recorded("P9 the sword", plan, DATA_ASSET, SWORD, SWORD, sword)


## P10: a media file renamed, its content hash unique on both sides: it moves. A file whose content
## changed at the same path is the same item: it stays, and the record takes its new hash.
func _test_plan_p10() -> void:
	var old := _media_entry("images/old.png", "hash-bg")
	var edited := _media_entry("images/edited.png", "hash-before")
	var build = _plan_build().with_media("images/new.png", "hash-bg").with_media("images/edited.png", "hash-after")
	var plan := _plan_for(_plan_record([old, edited]), build)

	_reconciles("P10 a media file renamed", plan)
	_check("P10 media are not held", not plan["media_held"])
	_check("P10 one move", plan["moves"].size() == 1)
	_moves("P10 the image", plan, old, "images/new.png")
	_check("P10 nothing removed", plan["removals"].is_empty())
	_check("P10 media get no script aliases", plan["script_aliases"].is_empty())
	_check("P10 media get no character aliases", plan["character_aliases"].is_empty())
	_check("P10 the record lists each image once", plan["new_owned"].size() == 2)
	_recorded("P10 the image", plan, MEDIA, "images/new.png", "images/new.png", old)
	_check("P10 the image keeps its content hash", _hash_of(plan, "images/new.png") == "hash-bg")
	_recorded("P10 the edited image", plan, MEDIA, "images/edited.png", "images/edited.png", edited)
	_check("P10 the edited image takes its new content hash", _hash_of(plan, "images/edited.png") == "hash-after")

	# A gone file's hash, unique on both sides, names a file another entry carries on by its path:
	# bg.png took old.png's content and old.png was deleted. Nothing is renamed onto bg.png.
	var gone := _media_entry("images/old.png", "hash-old")
	var background := _media_entry("images/bg.png", "hash-bg")
	var taken := _plan_for(_plan_record([gone, background]), _plan_build().with_media("images/bg.png", "hash-old"))
	_check("P10 a path already carried: nothing moves", taken["moves"].is_empty())
	_check("P10 a path already carried: old.png is removed",
		taken["removals"].size() == 1 and taken["removals"][0]["file"] == gone["file"])
	_check("P10 a path already carried: one entry for bg.png", _count_entries(taken["new_owned"], "images/bg.png") == 1)
	_recorded("P10 a path already carried", taken, MEDIA, "images/bg.png", "images/bg.png", background)


## P11: two media files with the same hash: no move, the old one follows the removal rules.
func _test_plan_p11() -> void:
	# Two media files of the build share the gone file's hash.
	var plan := _plan_for(_plan_record([_media_entry("images/old.png", "hash-same")]),
		_plan_build().with_media("images/a.png", "hash-same").with_media("images/b.png", "hash-same"))
	_reconciles("P11 two build files share a hash", plan)
	_check("P11 two build files share a hash: nothing moves", plan["moves"].is_empty())
	_check("P11 two build files share a hash: the old image is removed",
		plan["removals"].size() == 1 and plan["removals"][0]["identity"] == "images/old.png")
	_check("P11 two build files share a hash: the record lists both new files", plan["new_owned"].size() == 2)
	_recorded("P11 images/a.png", plan, MEDIA, "images/a.png", "images/a.png", null)
	_recorded("P11 images/b.png", plan, MEDIA, "images/b.png", "images/b.png", null)

	# Two media entries of the record share the hash of the one new file.
	var twins := _plan_for(_plan_record([_media_entry("images/one.png", "hash-twin"), _media_entry("images/two.png", "hash-twin")]),
		_plan_build().with_media("images/three.png", "hash-twin"))
	_reconciles("P11 two record entries share a hash", twins)
	_check("P11 two record entries share a hash: nothing moves", twins["moves"].is_empty())
	_check("P11 two record entries share a hash: both are removed", twins["removals"].size() == 2)
	_check("P11 two record entries share a hash: the record lists the new file", twins["new_owned"].size() == 1)
	_recorded("P11 images/three.png", twins, MEDIA, "images/three.png", "images/three.png", null)


## P12: a data-only sync holds media; scripts, characters and Data Assets still reconcile.
func _test_plan_p12() -> void:
	var a := _script_entry(ID_A, "scripts/x")
	var keep := _media_entry("images/keep.png", "hash-keep")
	var gone := _media_entry("images/gone.png", "hash-gone")
	var record := _plan_record([a, _character_entry(HERO, "characters\\hero.sfc"), _data_asset_entry(SWORD), keep, gone])
	var build = _plan_build().with_script("act1/x.json", ID_A) \
		.with_media("images/keep.png", "").with_media("images/renamed.png", "")
	build.info["data_only"] = true
	var plan := _plan_for(record, build)

	_reconciles("P12 a data-only sync", plan)
	_check("P12 media are held", plan["media_held"])
	_check("P12 the script alone moves", plan["moves"].size() == 1)
	_moves("P12 a", plan, a, "act1/x")
	_check("P12 the script's alias", plan["script_aliases"].get("scripts/x") == "act1/x")
	_check("P12 the character and the Data Asset are removed, no media",
		plan["removals"].size() == 2 and _lists(plan["removals"], HERO) and _lists(plan["removals"], SWORD))
	_check("P12 the record lists the script and both images", plan["new_owned"].size() == 3)
	_recorded("P12 the image still listed", plan, MEDIA, "images/keep.png", "images/keep.png", keep)
	_recorded("P12 the image gone from the list, held", plan, MEDIA, "images/gone.png", "images/gone.png", gone)
	_check("P12 an image with no file in the build keeps its hash", _hash_of(plan, "images/keep.png") == "hash-keep")
	_check("P12 a media path with no file gets no entry", not _lists(plan["new_owned"], "images/renamed.png"))


## P13: a full sync whose build lacks a media file it lists holds media: no rename, no removal, no
## move back.
func _test_plan_p13() -> void:
	var old := _media_entry("images/old.png", "hash-a")
	var gone := _media_entry("images/gone.png", "hash-gone")
	var moved := _media_entry("images/moved.png", "hash-moved")
	var build = _plan_build().with_media("images/a.png", "hash-a").with_media("images/missing.png", "") \
		.with_media("images/moved.png", "hash-moved")
	var plan := _plan_for(_plan_record([old, gone, moved]), build, _placed([moved], PlannerScript.Location.INSIDE_ELSEWHERE))

	_reconciles("P13 a media file missing", plan)
	_check("P13 media are held", plan["media_held"])
	_nothing_done("P13 held media", plan)
	_check("P13 the record lists the three held entries and the file in the build", plan["new_owned"].size() == 4)
	_recorded("P13 the image a rename would have moved", plan, MEDIA, "images/old.png", "images/old.png", old)
	_recorded("P13 the image a removal would have taken", plan, MEDIA, "images/gone.png", "images/gone.png", gone)
	_recorded("P13 the image moved by hand", plan, MEDIA, "images/moved.png", "images/moved.png", moved)
	_recorded("P13 the file in the build", plan, MEDIA, "images/a.png", "images/a.png", null)
	_check("P13 the missing file gets no entry", not _lists(plan["new_owned"], "images/missing.png"))


## P14: another project's build: the folder switches, the record forgets the old entries, nothing
## moves or goes. A script both projects share by its path-derived id is forgotten too.
func _test_plan_p14() -> void:
	var record := _plan_record([_script_entry(ID_A, "scripts/x"), _script_entry(ID_C, "scripts/old"),
		_character_entry(HERO, "characters\\hero.sfc")])
	record["project_id"] = OTHER_PROJECT_ID
	record["script_aliases"] = {"scripts/older": "scripts/old"}
	record["character_aliases"] = {"characters\\old.sfc": "characters\\hero.sfc"}
	var build = _plan_build().with_script("scripts/x.json", ID_A).with_script("scripts/y.json", ID_B) \
		.with_media("images/bg.png", "hash-bg")
	var asked := [0]
	var plan := PlannerScript.plan(record, build.info, _counting_inside(asked), build.media_hashes)

	_check("P14 the build reconciles", plan["skip"] == "")
	_check("P14 the folder switches projects", plan["switched_project"])
	_nothing_done("P14 a project switch", plan)
	_check("P14 a switch never asks where the old project's files are (asked %d)" % asked[0], asked[0] == 0)
	_check("P14 the old project's script aliases are forgotten", plan["script_aliases"].is_empty())
	_check("P14 the old project's character aliases are forgotten", plan["character_aliases"].is_empty())
	_check("P14 the record lists the build's items alone", plan["new_owned"].size() == 3)
	_recorded("P14 the shared script", plan, SCRIPT, ID_A, "scripts/x", null)
	_recorded("P14 b", plan, SCRIPT, ID_B, "scripts/y", null)
	_recorded("P14 the background", plan, MEDIA, "images/bg.png", "images/bg.png", null)
	_check("P14 the old project's script is forgotten", not _lists(plan["new_owned"], ID_C))
	_check("P14 the old project's character is forgotten", not _lists(plan["new_owned"], HERO))


## P15: a build older than the last one reconciled: skipped, though it moves a and deletes b.
func _test_plan_p15() -> void:
	var record := _plan_record([_script_entry(ID_A, "scripts/x"), _script_entry(ID_B, "scripts/y")])
	record["script_aliases"] = {"scripts/old": "scripts/x"}
	var build = _plan_build().with_script("act1/x.json", ID_A)
	build.info["modified"] = "2026-11-17T08:59:59.999Z"
	var asked := [0]
	var plan := PlannerScript.plan(record, build.info, _counting_inside(asked), build.media_hashes)

	_skipped("P15 an older build", plan, record, PlannerScript.SKIP_OLDER_BUILD)
	_check("P15 the reason is olderBuild", plan["skip"] == "olderBuild")
	_check("P15 a skip never asks where a file is (asked %d)" % asked[0], asked[0] == 0)


## P16: no projectId or no contents: noManifest.
func _test_plan_p16() -> void:
	var record := _plan_record([_script_entry(ID_A, "scripts/x"), _media_entry("images/bg.png", "hash-bg")])

	# No projectId: the project has none, so nothing tells this build's project from another's.
	var no_project_id = _plan_build().with_script("act1/x.json", ID_A)
	no_project_id.info["project_id"] = ""
	var without_id := _plan_for(record, no_project_id)
	_skipped("P16 no project id", without_id, record, PlannerScript.SKIP_NO_MANIFEST)
	_check("P16 no project id: the reason is noManifest", without_id["skip"] == "noManifest")

	# No contents: a build from an older StoryFlow Editor lists nothing, so every item would read as
	# deleted.
	var no_contents = _plan_build()
	no_contents.info["has_contents"] = false
	var without_contents := _plan_for(record, no_contents)
	_skipped("P16 no contents", without_contents, record, PlannerScript.SKIP_NO_MANIFEST)
	_check("P16 no contents: the reason is noManifest", without_contents["skip"] == "noManifest")


## P17: an entry an earlier sync kept pending, still not in the build: a removal again. One whose
## item came back is carried on, no longer pending.
func _test_plan_p17() -> void:
	var a := _pending(_script_entry(ID_A, "scripts/x"))
	var b := _pending(_script_entry(ID_B, "scripts/y"))
	var plan := _plan_for(_plan_record([a, b]), _plan_build().with_script("scripts/y.json", ID_B))

	_reconciles("P17 pending entries", plan)
	_check("P17 one removal, the pending a", plan["removals"].size() == 1 and plan["removals"][0]["identity"] == ID_A)
	_check("P17 nothing moves", plan["moves"].is_empty())
	_check("P17 the record lists b alone", plan["new_owned"].size() == 1)
	_recorded("P17 b, back in the build", plan, SCRIPT, ID_B, "scripts/y", b)

	# A pending entry does not stand for the path it was kept at. e was deleted and kept pending, its
	# file moved aside for d, which holds scripts/e now: the alias to scripts/e leads to d and stays,
	# and e is removed.
	var kept_e := _pending(_script_entry(ID_E, "scripts/e"))
	var kept := _plan_record([kept_e, _script_entry(ID_D, "scripts/e")])
	kept["script_aliases"] = {"scripts/old": "scripts/e"}
	var kept_plan := _plan_for(kept, _plan_build().with_script("scripts/e.json", ID_D),
		_placed([kept_e], PlannerScript.Location.INSIDE_ELSEWHERE))
	_check("P17 a kept entry at d's path: the alias to d stays (got %s)" % [kept_plan["script_aliases"]],
		kept_plan["script_aliases"].get("scripts/old") == "scripts/e")
	_check("P17 a kept entry at d's path: e is removed", _lists(kept_plan["removals"], ID_E))


## P18: files moved out of the output folder by hand are released: dropped from the record and left
## alone, whether or not their item is still in the build. The import makes a fresh one for an item
## still there.
func _test_plan_p18() -> void:
	var a := _script_entry(ID_A, "scripts/x")
	var b := _script_entry(ID_B, "scripts/y")
	var hero := _character_entry(HERO, "characters\\hero.sfc")
	var build = _plan_build().with_script("scripts/x.json", ID_A).with_script("scripts/y.json", ID_B)
	var plan := _plan_for(_plan_record([a, hero, b]), build, _placed([a, hero], PlannerScript.Location.OUTSIDE))

	_reconciles("P18 files moved out", plan)
	_check("P18 two releases", plan["releases"].size() == 2)
	_check("P18 a is released", _lists(plan["releases"], ID_A))
	_check("P18 the hero is released, not removed", _lists(plan["releases"], HERO))
	_check("P18 nothing removed", plan["removals"].is_empty())
	_check("P18 nothing moves", plan["moves"].is_empty())
	_check("P18 nothing vacated", plan["vacate"].is_empty())
	_check("P18 the record lists a and b", plan["new_owned"].size() == 2)
	_recorded("P18 a, made fresh", plan, SCRIPT, ID_A, "scripts/x", null)
	_recorded("P18 b", plan, SCRIPT, ID_B, "scripts/y", b)
	_check("P18 the record drops the hero", not _lists(plan["new_owned"], HERO))


## P19: files moved elsewhere inside the output folder by hand move back to their paths: no alias,
## since no path changed.
func _test_plan_p19() -> void:
	var a := _script_entry(ID_A, "scripts/x")
	var background := _media_entry("images/bg.png", "hash-bg")
	var sword := _data_asset_entry(SWORD)
	var build = _plan_build().with_script("scripts/x.json", ID_A).with_media("images/bg.png", "hash-bg") \
		.with_data_asset(SWORD)
	var plan := _plan_for(_plan_record([a, background, sword]), build,
		_placed([a, background, sword], PlannerScript.Location.INSIDE_ELSEWHERE))

	_reconciles("P19 files moved inside", plan)
	_check("P19 three moves back", plan["moves"].size() == 3)
	_moves("P19 a", plan, a, "scripts/x")
	_moves("P19 the background", plan, background, "images/bg.png")
	_moves("P19 the sword", plan, sword, SWORD)
	_check("P19 no script alias", plan["script_aliases"].is_empty())
	_check("P19 nothing removed", plan["removals"].is_empty())
	_check("P19 nothing released", plan["releases"].is_empty())
	_recorded("P19 a", plan, SCRIPT, ID_A, "scripts/x", a)
	_recorded("P19 the background", plan, MEDIA, "images/bg.png", "images/bg.png", background)
	_recorded("P19 the sword", plan, DATA_ASSET, SWORD, SWORD, sword)


## P20: an alias A to B, then the item at B moves to C: A to C and B to C. For a script and for a
## character.
func _test_plan_p20() -> void:
	var record := _plan_record([_script_entry(ID_A, "scripts/b"), _character_entry(HERO, "characters\\b.sfc")])
	record["script_aliases"] = {"scripts/a": "scripts/b"}
	record["character_aliases"] = {"characters\\a.sfc": "characters\\b.sfc"}
	var plan := _plan_for(record, _plan_build().with_script("scripts/c.json", ID_A).with_character(HERO, "characters\\c.sfc"))

	_reconciles("P20 a chain", plan)
	_check("P20 both items move", plan["moves"].size() == 2)
	_check("P20 scripts/a and scripts/b lead to scripts/c (got %s)" % [plan["script_aliases"]],
		plan["script_aliases"] == {"scripts/a": "scripts/c", "scripts/b": "scripts/c"})
	_check("P20 the character keys a and b lead to c (got %s)" % [plan["character_aliases"]],
		plan["character_aliases"] == {"characters\\a.sfc": "characters\\c.sfc", "characters\\b.sfc": "characters\\c.sfc"})


## P21: an alias A to B, and a new script appears at A: the alias goes, a lookup of A finds the new
## script.
func _test_plan_p21() -> void:
	var record := _plan_record([_script_entry(ID_A, "scripts/b")])
	record["script_aliases"] = {"scripts/a": "scripts/b"}
	var plan := _plan_for(record, _plan_build().with_script("scripts/b.json", ID_A).with_script("scripts/a.json", ID_C))
	_reconciles("P21 a new script at an alias's path", plan)
	_nothing_done("P21 a new script at an alias's path", plan)
	_check("P21 the alias from scripts/a goes", plan["script_aliases"].is_empty())
	_recorded("P21 c", plan, SCRIPT, ID_C, "scripts/a", null)

	# The same when a script moves there from elsewhere: its own old path gets the only alias.
	var moved_record := _plan_record([_script_entry(ID_A, "scripts/b"), _script_entry(ID_D, "scripts/d")])
	moved_record["script_aliases"] = {"scripts/a": "scripts/b"}
	var moved := _plan_for(moved_record, _plan_build().with_script("scripts/b.json", ID_A).with_script("scripts/a.json", ID_D))
	_reconciles("P21 a script moved to an alias's path", moved)
	_check("P21 a script moved to an alias's path: scripts/d alone leads to scripts/a (got %s)" % [moved["script_aliases"]],
		moved["script_aliases"] == {"scripts/d": "scripts/a"})


## P22: aliases whose target is removed go: the script at scripts/b is deleted, the character at
## characters\b.sfc too, and the script at scripts/e is deleted while a new one takes its path,
## which leads nowhere the alias meant.
func _test_plan_p22() -> void:
	var record := _plan_record([_script_entry(ID_A, "scripts/b"), _script_entry(ID_E, "scripts/e"),
		_character_entry(HERO, "characters\\b.sfc")])
	record["script_aliases"] = {"scripts/a": "scripts/b", "scripts/f": "scripts/e"}
	record["character_aliases"] = {"characters\\a.sfc": "characters\\b.sfc"}
	var plan := _plan_for(record, _plan_build().with_script("scripts/e.json", ID_C))

	_reconciles("P22 alias targets removed", plan)
	_check("P22 the script and the character are removed",
		plan["removals"].size() == 2 and _lists(plan["removals"], ID_A) and _lists(plan["removals"], HERO))
	_check("P22 e makes way for c", plan["vacate"].size() == 1 and plan["vacate"][0]["entry"]["identity"] == ID_E)
	_check("P22 every script alias goes (got %s)" % [plan["script_aliases"]], plan["script_aliases"].is_empty())
	_check("P22 the character alias goes", plan["character_aliases"].is_empty())


## P23: files deleted by hand: their entries are dropped and no removal is tried. An item still in
## the build gets a fresh entry for the file the import makes again.
func _test_plan_p23() -> void:
	var a := _script_entry(ID_A, "scripts/x")
	var hero := _character_entry(HERO, "characters\\hero.sfc")
	var background := _media_entry("images/bg.png", "hash-bg")
	var plan := _plan_for(_plan_record([a, hero, background]), _plan_build().with_script("scripts/x.json", ID_A),
		_placed([a, hero, background], PlannerScript.Location.MISSING))

	_reconciles("P23 files deleted by hand", plan)
	_nothing_done("P23 files deleted by hand", plan)
	_check("P23 the record lists a alone", plan["new_owned"].size() == 1)
	_recorded("P23 a, made fresh", plan, SCRIPT, ID_A, "scripts/x", null)
	_check("P23 the hero's entry is dropped", not _lists(plan["new_owned"], HERO))
	_check("P23 the background's entry is dropped", not _lists(plan["new_owned"], "images/bg.png"))

	# A script deleted by hand that also moved in StoryFlow Editor: nothing to move, but its old path
	# still leads to it.
	var b := _script_entry(ID_B, "scripts/y")
	var moved := _plan_for(_plan_record([b]), _plan_build().with_script("act1/y.json", ID_B),
		_placed([b], PlannerScript.Location.MISSING))
	_nothing_done("P23 deleted by hand and moved", moved)
	_recorded("P23 deleted by hand and moved: b, made fresh", moved, SCRIPT, ID_B, "act1/y", null)
	_check("P23 deleted by hand and moved: scripts/y leads to act1/y", moved["script_aliases"].get("scripts/y") == "act1/y")


# =============================================================================
# The planner: kept copies, carriers and skip reasons, as the Unreal planner's tests pin them
# =============================================================================

## KeptCopy: a file the caller kept, pending, for an item another entry carries. Here a moved
## script's old file whose trash was refused: a is live at act1/x, its old file stays at scripts/x.
func _test_plan_kept_copy() -> void:
	var live := _script_entry(ID_A, "act1/x")
	var copy := _pending(_with_file(_script_entry(ID_A, "scripts/x"), "res://plan_tests/a_old"))
	var build = _plan_build().with_script("act1/x.json", ID_A)

	# Listed after the live entry or before it, the copy is a removal: never moved, never made not
	# pending, never a second entry for a.
	for order in [[live, copy], [copy, live]]:
		var what := "KeptCopy the copy listed %s" % ("after" if order[0] == live else "before")
		var plan := _plan_for(_plan_record(order), build)
		_reconciles(what, plan)
		_check("%s: nothing moves" % what, plan["moves"].is_empty())
		_check("%s: nothing vacated" % what, plan["vacate"].is_empty())
		_check("%s: the copy is the one removal, still pending" % what, plan["removals"].size() == 1
			and plan["removals"][0]["pending"] and plan["removals"][0]["file"] == copy["file"])
		_check("%s: one entry for a" % what, _count_entries(plan["new_owned"], ID_A) == 1)
		_recorded("%s: a" % what, plan, SCRIPT, ID_A, "act1/x", live)

	# a moves back to scripts/x, where its copy sits: the copy is vacated, so a's path is clear.
	var back := _plan_for(_plan_record([live, copy]), _plan_build().with_script("scripts/x.json", ID_A))
	_check("KeptCopy moving back over the copy: one move", back["moves"].size() == 1)
	_moves("KeptCopy moving back over the copy: a", back, live, "scripts/x")
	_check("KeptCopy moving back over the copy: the copy is vacated from scripts/x", back["vacate"].size() == 1
		and back["vacate"][0]["entry"]["file"] == copy["file"] and back["vacate"][0]["for"] == "scripts/x")
	_check("KeptCopy moving back over the copy: nothing removed", back["removals"].is_empty())
	_check("KeptCopy moving back over the copy: one entry for a", _count_entries(back["new_owned"], ID_A) == 1)
	_recorded("KeptCopy moving back over the copy: a", back, SCRIPT, ID_A, "scripts/x", live)

	# Every kind: the character's copy at a key the build no longer has is a removal, the media
	# file's copy at the path its own item takes is vacated, and the media copy stays as it is while
	# media are held.
	var hero_live := _character_entry(HERO, "characters\\heroes\\hero.sfc")
	var hero_copy := _pending(_with_file(_character_entry(HERO, "characters\\hero.sfc"), "res://plan_tests/hero_old"))
	var image_live := _media_entry("images/bg.png", "hash-bg")
	var image_copy := _pending(_with_file(_media_entry("images/bg.png", "hash-bg"), "res://plan_tests/bg_old"))
	var record := _plan_record([hero_live, hero_copy, image_live, image_copy])
	var what := "KeptCopy a character's and a media file's copies"
	var full := _plan_for(record, _plan_build().with_character(HERO, "characters\\heroes\\hero.sfc") \
		.with_media("images/bg.png", "hash-bg"))
	_check("%s: nothing moves" % what, full["moves"].is_empty())
	_check("%s: the hero's copy is the one removal" % what,
		full["removals"].size() == 1 and full["removals"][0]["file"] == hero_copy["file"])
	_check("%s: the image's copy is vacated from the image's path" % what, full["vacate"].size() == 1
		and full["vacate"][0]["entry"]["file"] == image_copy["file"] and full["vacate"][0]["for"] == "images/bg.png")
	_check("%s: one entry for the hero" % what, _count_entries(full["new_owned"], HERO) == 1)
	_check("%s: one entry for the image" % what, _count_entries(full["new_owned"], "images/bg.png") == 1)
	_recorded("%s: the hero" % what, full, CHARACTER, HERO, "characters\\heroes\\hero.sfc", hero_live)
	_recorded("%s: the image" % what, full, MEDIA, "images/bg.png", "images/bg.png", image_live)

	var data_only = _plan_build().with_character(HERO, "characters\\heroes\\hero.sfc").with_media("images/bg.png", "")
	data_only.info["data_only"] = true
	var held := _plan_for(record, data_only)
	_check("KeptCopy media held: the hero's copy alone is removed",
		held["removals"].size() == 1 and held["removals"][0]["file"] == hero_copy["file"])
	_check("KeptCopy media held: the image's copy stays as it is",
		held["new_owned"].any(func(entry): return entry["pending"] and entry["file"] == image_copy["file"]))


## RestoredKeptCopies: a's move from scripts/x to act1/x left its old file kept; then a was deleted
## while in use and kept too. Every entry for a is pending, the old file's listed first.
func _test_plan_restored_kept_copies() -> void:
	var old := _pending(_with_file(_script_entry(ID_A, "scripts/x"), "res://plan_tests/a_old"))
	var last := _pending(_script_entry(ID_A, "act1/x"))
	var record := _plan_record([old, last])

	# Restored at act1/x: the entry already at a's path carries it, with no move and no vacate, though
	# it is listed second. The other is a removal.
	var what := "RestoredKeptCopies restored at an entry's path"
	var plan := _plan_for(record, _plan_build().with_script("act1/x.json", ID_A))
	_reconciles(what, plan)
	_check("%s: nothing moves" % what, plan["moves"].is_empty())
	_check("%s: nothing vacated" % what, plan["vacate"].is_empty())
	_check("%s: the old file is the one removal" % what,
		plan["removals"].size() == 1 and plan["removals"][0]["file"] == old["file"])
	_check("%s: one entry for a" % what, _count_entries(plan["new_owned"], ID_A) == 1)
	_recorded("%s: a" % what, plan, SCRIPT, ID_A, "act1/x", last)

	# Restored at a path neither entry has: the first in record order carries a there, and the other
	# is a removal.
	what = "RestoredKeptCopies restored at a new path"
	plan = _plan_for(record, _plan_build().with_script("act2/x.json", ID_A))
	_reconciles(what, plan)
	_check("%s: one move" % what, plan["moves"].size() == 1)
	_moves("%s: the first entry" % what, plan, old, "act2/x")
	_check("%s: nothing vacated" % what, plan["vacate"].is_empty())
	_check("%s: the other is the one removal" % what,
		plan["removals"].size() == 1 and plan["removals"][0]["file"] == last["file"])
	_check("%s: one entry for a" % what, _count_entries(plan["new_owned"], ID_A) == 1)
	_recorded("%s: a" % what, plan, SCRIPT, ID_A, "act2/x", old)


## CarrierInFolder: the entry that carries an item is chosen among those whose file is still in
## the output folder.
func _test_plan_carrier_in_folder() -> void:
	# The live image moved elsewhere in the folder by hand, its kept copy Inside at the image's path:
	# the live entry carries the image and moves back, and the copy is vacated.
	var image_live := _media_entry("images/bg.png", "hash-bg")
	var image_copy := _pending(_with_file(_media_entry("images/bg.png", "hash-bg"), "res://plan_tests/bg_old"))
	var what := "CarrierInFolder the live image elsewhere"
	var plan := _plan_for(_plan_record([image_live, image_copy]), _plan_build().with_media("images/bg.png", "hash-bg"),
		_placed([image_live], PlannerScript.Location.INSIDE_ELSEWHERE))
	_reconciles(what, plan)
	_check("%s: one move" % what, plan["moves"].size() == 1)
	_moves("%s: the live image" % what, plan, image_live, "images/bg.png")
	_check("%s: the copy is vacated from the image's path" % what, plan["vacate"].size() == 1
		and plan["vacate"][0]["entry"]["file"] == image_copy["file"] and plan["vacate"][0]["for"] == "images/bg.png")
	_check("%s: nothing removed" % what, plan["removals"].is_empty())
	_check("%s: one entry for the image" % what, _count_entries(plan["new_owned"], "images/bg.png") == 1)
	_recorded("%s: the image" % what, plan, MEDIA, "images/bg.png", "images/bg.png", image_live)

	# a's live file at act1/x, and the old file kept at scripts/x when its trash was refused.
	var live := _script_entry(ID_A, "act1/x")
	var copy := _pending(_with_file(_script_entry(ID_A, "scripts/x"), "res://plan_tests/a_old"))
	var record := _plan_record([live, copy])
	var at_live_path = _plan_build().with_script("act1/x.json", ID_A)

	# The live file deleted by hand and a moved back to scripts/x: the copy, Inside at that path,
	# carries a with no move, instead of being vacated beside a fresh file.
	what = "CarrierInFolder the live file deleted by hand"
	plan = _plan_for(record, _plan_build().with_script("scripts/x.json", ID_A), _placed([live], PlannerScript.Location.MISSING))
	_reconciles(what, plan)
	_nothing_done(what, plan)
	_check("%s: one entry for a" % what, _count_entries(plan["new_owned"], ID_A) == 1)
	_recorded("%s: a, on the copy" % what, plan, SCRIPT, ID_A, "scripts/x", copy)

	# The live file moved out of the output folder by hand: it is released, and the copy carries a,
	# moved to a's path.
	what = "CarrierInFolder the live file moved out"
	plan = _plan_for(record, at_live_path, _placed([live], PlannerScript.Location.OUTSIDE))
	_reconciles(what, plan)
	_check("%s: the live file is the one release" % what,
		plan["releases"].size() == 1 and plan["releases"][0]["file"] == live["file"])
	_check("%s: one move" % what, plan["moves"].size() == 1)
	_moves("%s: the copy" % what, plan, copy, "act1/x")
	_check("%s: nothing vacated" % what, plan["vacate"].is_empty())
	_check("%s: nothing removed" % what, plan["removals"].is_empty())
	_check("%s: one entry for a" % what, _count_entries(plan["new_owned"], ID_A) == 1)
	_recorded("%s: a, on the copy" % what, plan, SCRIPT, ID_A, "act1/x", copy)

	# No file of a left in the folder: as before, each entry is released or dropped, and a gets a
	# fresh entry.
	what = "CarrierInFolder no file left in the folder"
	var locations := _placed([live], PlannerScript.Location.OUTSIDE)
	_place(locations, copy, PlannerScript.Location.MISSING)
	plan = _plan_for(record, at_live_path, locations)
	_reconciles(what, plan)
	_check("%s: nothing moves" % what, plan["moves"].is_empty())
	_check("%s: nothing vacated" % what, plan["vacate"].is_empty())
	_check("%s: nothing removed" % what, plan["removals"].is_empty())
	_check("%s: the live file is the one release" % what,
		plan["releases"].size() == 1 and plan["releases"][0]["file"] == live["file"])
	_check("%s: one entry for a" % what, _count_entries(plan["new_owned"], ID_A) == 1)
	_recorded("%s: a, made fresh" % what, plan, SCRIPT, ID_A, "act1/x", null)

	# Each entry's location is asked once, though the carrier and the plan both use it.
	var asked := [0]
	PlannerScript.plan(record, at_live_path.info, _counting_inside(asked), at_live_path.media_hashes)
	_check("CarrierInFolder each entry's location is asked once (asked %d)" % asked[0], asked[0] == 2)


## SwapAliases: a rotation renames intro to intro_old and intro_new to intro in one sync. Its sync
## keeps an alias from each old path, intro's inert while the script at intro holds it. An alias the
## record carries from an earlier sync goes when another item held its old path in the previous
## build: once that item is deleted, the alias would make its path find the item it once named, with
## an untrue warning. So intro finds nothing once the script there is deleted, as the path of any
## deleted script does. The same for characters, and an alias whose old path no item held is carried
## as before.
func _test_plan_carried_swap_aliases_go() -> void:
	var a := _script_entry(ID_A, "scripts/intro")
	var b := _script_entry(ID_B, "scripts/intro_new")
	var old_hero := _character_entry(HERO, "characters\\hero.sfc")
	var new_hero := _character_entry(VILLAIN, "characters\\hero_new.sfc")
	var rotated := _plan_for(_plan_record([a, b, old_hero, new_hero]), _plan_build() \
		.with_script("scripts/intro_old.json", ID_A).with_script("scripts/intro.json", ID_B) \
		.with_character(HERO, "characters\\hero_old.sfc").with_character(VILLAIN, "characters\\hero.sfc"))
	_reconciles("SwapAliases the rotation", rotated)
	_check("SwapAliases the rotation's sync keeps an alias from each old script path (got %s)" % [rotated["script_aliases"]],
		rotated["script_aliases"] == {"scripts/intro": "scripts/intro_old", "scripts/intro_new": "scripts/intro"})
	_check("SwapAliases and from each old character key (got %s)" % [rotated["character_aliases"]],
		rotated["character_aliases"] == {"characters\\hero.sfc": "characters\\hero_old.sfc",
			"characters\\hero_new.sfc": "characters\\hero.sfc"})

	# The script at intro and the character at hero's key are deleted at the next sync
	var record := _plan_record(rotated["new_owned"])
	record["script_aliases"] = rotated["script_aliases"]
	record["character_aliases"] = rotated["character_aliases"]
	var deleted := _plan_for(record, _plan_build().with_script("scripts/intro_old.json", ID_A) \
		.with_character(HERO, "characters\\hero_old.sfc"))
	_reconciles("SwapAliases the item at the old path deleted", deleted)
	_check("SwapAliases the deleted script and character go",
		_lists(deleted["removals"], ID_B) and _lists(deleted["removals"], VILLAIN) and deleted["removals"].size() == 2)
	_check("SwapAliases intro leads nowhere, so it finds nothing (got %s)" % [deleted["script_aliases"]],
		deleted["script_aliases"].is_empty())
	_check("SwapAliases nor does the hero's old key (got %s)" % [deleted["character_aliases"]],
		deleted["character_aliases"].is_empty())

	# An alias from a path no item held in the previous build follows its item as before
	var moved := _plan_record([_script_entry(ID_A, "scripts/intro_old")])
	moved["script_aliases"] = {"scripts/older": "scripts/intro_old"}
	var followed := _plan_for(moved, _plan_build().with_script("act1/intro_old.json", ID_A))
	_check("SwapAliases an alias from a free path follows its item (got %s)" % [followed["script_aliases"]],
		followed["script_aliases"] == {"scripts/older": "act1/intro_old", "scripts/intro_old": "act1/intro_old"})


## Skip.NoManifest: checked first.
func _test_plan_skip_no_manifest() -> void:
	var record := _plan_record([_script_entry(ID_A, "scripts/x")])

	# A build with no project id that every later check would refuse too.
	var everything = _plan_build().with_script("../x.json", "not-an-id")
	everything.info["project_id"] = ""
	everything.info["modified"] = "2026-01-01T00:00:00.000Z"
	_skipped("Skip.NoManifest every reason at once", _plan_for(record, everything), record, PlannerScript.SKIP_NO_MANIFEST)

	# A project id and a contents list are all it takes.
	var plan := _plan_for(record, _plan_build().with_script("scripts/x.json", ID_A))
	_reconciles("Skip.NoManifest a project id and contents", plan)
	_recorded("Skip.NoManifest a", plan, SCRIPT, ID_A, "scripts/x", record["owned_files"][0])


## Skip.InvalidIds: a script entry with a bad id would match no entry and read as a deleted script,
## so the whole build is refused.
func _test_plan_skip_invalid_ids() -> void:
	var record := _plan_record([_script_entry(ID_A, "scripts/x"), _script_entry(ID_B, "scripts/y")])
	for bad in [["no id", ""], ["an uppercase id", "B".repeat(32)], ["a 31-character id", "b".repeat(31)],
			["a 33-character id", "b".repeat(33)], ["an id with a letter past f", "g" + "b".repeat(31)],
			["a dashed id", "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"]]:
		var build = _plan_build().with_script("scripts/x.json", ID_A).with_script("scripts/y.json", bad[1])
		_skipped("Skip.InvalidIds %s" % bad[0], _plan_for(record, build), record, PlannerScript.SKIP_INVALID_IDS)

	var shared := _plan_for(record, _plan_build().with_script("scripts/x.json", ID_A).with_script("scripts/y.json", ID_A))
	_skipped("Skip.InvalidIds two scripts sharing an id", shared, record, PlannerScript.SKIP_INVALID_IDS)
	_check("Skip.InvalidIds the reason is invalidIds", shared["skip"] == "invalidIds")

	# Checked before the paths and the export time.
	var later = _plan_build().with_script("../x.json", "not-an-id")
	later.info["modified"] = "2026-01-01T00:00:00.000Z"
	_skipped("Skip.InvalidIds a bad id, a path outside and an older build", _plan_for(record, later), record,
		PlannerScript.SKIP_INVALID_IDS)

	_reconciles("Skip.InvalidIds valid ids",
		_plan_for(record, _plan_build().with_script("scripts/x.json", ID_A).with_script("scripts/y.json", ID_B)))


## Skip.PathOutsideBuild: a contents path outside the build is never read or hashed, so the whole
## build is refused. Godot's own schemes are outside too, as the launch filter has them.
func _test_plan_skip_path_outside_build() -> void:
	var record := _plan_record([_script_entry(ID_A, "scripts/x"), _media_entry("images/bg.png", "hash-bg")])
	for row in [
		["a rooted script path", "/scripts/x.json", "images/bg.png"],
		["a rooted script path with a backslash", "\\scripts\\x.json", "images/bg.png"],
		["a script path on a drive", "C:/scripts/x.json", "images/bg.png"],
		["a script path on a share", "\\\\server\\share\\x.json", "images/bg.png"],
		["a script path climbing out", "../x.json", "images/bg.png"],
		["a script path climbing out with a backslash", "..\\x.json", "images/bg.png"],
		["a script path climbing out further down", "scripts/../../x.json", "images/bg.png"],
		["a script path under res://", "res://scripts/x.json", "images/bg.png"],
		["a script path under user://", "user://scripts/x.json", "images/bg.png"],
		["a rooted media path", "scripts/x.json", "/images/bg.png"],
		["a media path on a drive", "scripts/x.json", "D:\\images\\bg.png"],
		["a media path climbing out", "scripts/x.json", "../images/bg.png"],
		["a media path climbing out further down", "scripts/x.json", "images/./../../bg.png"],
		["a media path under res://", "scripts/x.json", "res://images/bg.png"],
	]:
		var plan := _plan_for(record, _plan_build().with_script(row[1], ID_A).with_media(row[2], "hash-bg"))
		_skipped("Skip.PathOutsideBuild %s" % row[0], plan, record, PlannerScript.SKIP_PATH_OUTSIDE_BUILD)
		_check("Skip.PathOutsideBuild %s: the reason is pathOutsideBuild" % row[0], plan["skip"] == "pathOutsideBuild")

	# Checked before the export time.
	var older = _plan_build().with_script("../x.json", ID_A)
	older.info["modified"] = "2026-01-01T00:00:00.000Z"
	_skipped("Skip.PathOutsideBuild a path outside and an older build", _plan_for(record, older), record,
		PlannerScript.SKIP_PATH_OUTSIDE_BUILD)

	# ".." that stays inside the build reconciles.
	_reconciles("Skip.PathOutsideBuild paths that stay inside", _plan_for(record,
		_plan_build().with_script("scripts/../x.json", ID_A).with_media("images/./more/../bg.png", "hash-bg")))


## Skip.OlderBuild: older than the last export reconciled, as ISO 8601 UTC times sort as text.
func _test_plan_skip_older_build() -> void:
	var record := _plan_record([_script_entry(ID_A, "scripts/x")])
	for row in [["a millisecond older", "2026-11-17T08:59:59.999Z", true], ["a year older", "2025-11-17T09:00:00.000Z", true],
			["no export time", "", true], ["the same export", LAST_EXPORT, false],
			["a millisecond newer", "2026-11-17T09:00:00.001Z", false]]:
		var build = _plan_build().with_script("scripts/x.json", ID_A)
		build.info["modified"] = row[1]
		var plan := _plan_for(record, build)
		if row[2]:
			_skipped("Skip.OlderBuild %s" % row[0], plan, record, PlannerScript.SKIP_OLDER_BUILD)
		else:
			_reconciles("Skip.OlderBuild %s" % row[0], plan)

	# Checked before the project: an older build of another project switches nothing.
	var other_project = _plan_build()
	other_project.info["project_id"] = OTHER_PROJECT_ID
	other_project.info["modified"] = "2026-01-01T00:00:00.000Z"
	_skipped("Skip.OlderBuild an older build of another project", _plan_for(record, other_project), record,
		PlannerScript.SKIP_OLDER_BUILD)

	# A record never reconciled has no time to be older than.
	record["last_reconciled_export"] = ""
	var early = _plan_build().with_script("scripts/x.json", ID_A)
	early.info["modified"] = "2020-01-01T00:00:00.000Z"
	_reconciles("Skip.OlderBuild a record never reconciled", _plan_for(record, early))


## What GDScript adds, as the Unity planner's tests add for C#: the record and the build are
## references, so planning must leave them as they were and the plan must share nothing with them,
## as the cleanup changes the plan's entries. The build's characters and Data Assets come in id
## order, whatever order the build holds them in.
func _test_plan_is_pure_and_deterministic() -> void:
	var hero := _character_entry(HERO, "characters\\hero.sfc")
	var record := _plan_record([_script_entry(ID_A, "scripts/x"), _script_entry(ID_B, "scripts/y"),
		_script_entry(ID_C, "scripts/z"), _pending(_with_file(_script_entry(ID_A, "scripts/w"), "res://plan_tests/a_old")),
		hero, _media_entry("images/old.png", "hash-bg")])
	record["script_aliases"] = {"scripts/v": "scripts/x"}
	record["character_aliases"] = {"characters\\old.sfc": "characters\\hero.sfc"}
	var build = _plan_build().with_script("act1/x.json", ID_A).with_script("scripts/z.json", ID_D) \
		.with_character(HERO, "characters\\hero.sfc").with_media("images/bg.png", "hash-bg")
	var record_before := record.duplicate(true)
	var build_before: Dictionary = build.info.duplicate(true)

	var plan := _plan_for(record, build, _placed([hero], PlannerScript.Location.OUTSIDE))
	_check("Pure the plan moves, vacates, removes, releases and aliases (got %d %d %d %d %d %d)" % [plan["moves"].size(),
		plan["vacate"].size(), plan["removals"].size(), plan["releases"].size(), plan["script_aliases"].size(),
		plan["character_aliases"].size()], plan["moves"].size() == 2 and plan["vacate"].size() == 1
		and plan["removals"].size() == 2 and plan["releases"].size() == 1 and plan["script_aliases"].size() == 3
		and plan["character_aliases"].size() == 1)
	_check("Pure planning leaves the record as it was", record == record_before)
	_check("Pure planning leaves the build as it was", build.info == build_before)
	_change_everything(plan)
	_check("Pure changing the plan leaves the record as it was", record == record_before)

	# A skipped plan gives back copies of the record's entries and aliases.
	var older = _plan_build().with_script("act1/x.json", ID_A)
	older.info["modified"] = "2026-01-01T00:00:00.000Z"
	var skipped := _plan_for(record, older)
	_check("Pure the older build is skipped", skipped["skip"] == PlannerScript.SKIP_OLDER_BUILD)
	_change_everything(skipped)
	_check("Pure changing a skipped plan leaves the record as it was", record == record_before)

	# The same build read in another order plans the same, characters and Data Assets in id order.
	var forward = _plan_build().with_character("da_elder0002", "characters\\elder.sfc") \
		.with_character(HERO, "characters\\hero.sfc").with_data_asset(SWORD).with_data_asset(BLADE)
	var backward = _plan_build().with_character(HERO, "characters\\hero.sfc") \
		.with_character("da_elder0002", "characters\\elder.sfc").with_data_asset(BLADE).with_data_asset(SWORD)
	var forward_owned: Array = _plan_for({}, forward)["new_owned"]
	_check("Pure the same build read in another order gives the same record",
		forward_owned == _plan_for({}, backward)["new_owned"])
	_check("Pure characters and Data Assets come in id order (got %s)" % [_identities(forward_owned)],
		_identities(forward_owned) == ["da_elder0002", HERO, BLADE, SWORD])


## The record is a file people can edit, merge or break. The planner reads a damaged one without
## failing: an entry that is not an object or of no kind it knows is left out, never removed, a field
## that is not text reads as empty, and an alias that is not text is dropped.
func _test_plan_reads_a_damaged_record() -> void:
	var a := _script_entry(ID_A, "scripts/x")
	var record := {
		"project_id": PROJECT_ID,
		"last_reconciled_export": 5,
		"owned_files": [a, "not an entry", 7, {"kind": "sound", "identity": "x", "source_path": "x", "file": "res://x"},
			{"kind": "media", "identity": "images/bg.png", "source_path": "images/bg.png", "file": 3,
				"content_hash": null, "pending": "yes"}],
		"script_aliases": {"scripts/old": "scripts/x", "scripts/odd": 4},
		"character_aliases": "none",
	}
	var build = _plan_build().with_script("scripts/x.json", ID_A).with_media("images/bg.png", "hash-bg")
	build.info["modified"] = "2020-01-01T00:00:00.000Z"
	var plan := _plan_for(record, build)

	_reconciles("Damaged an export time that is not text reads as none, so the build is not older", plan)
	_nothing_done("Damaged", plan)
	_check("Damaged the record lists a and the image alone (got %s)" % [_identities(plan["new_owned"])],
		_identities(plan["new_owned"]) == [ID_A, "images/bg.png"])
	_recorded("Damaged a", plan, SCRIPT, ID_A, "scripts/x", a)
	_recorded("Damaged the image, whose file is not text", plan, MEDIA, "images/bg.png", "images/bg.png", null)
	_check("Damaged the alias that is text stays, the other goes (got %s)" % [plan["script_aliases"]],
		plan["script_aliases"] == {"scripts/old": "scripts/x"})
	_check("Damaged character aliases that are not a map read as none", plan["character_aliases"].is_empty())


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


## L7: a list names paths inside the folder it sits in. One that is absolute or climbs out with ".."
## is reported and skipped, whichever list names it, so a damaged list never loads a file from
## elsewhere in the game.
func _test_listed_paths_outside_the_folder_are_never_loaded() -> void:
	var root := _temp("l7")
	# A script beside the output folders, which a list could reach by climbing out
	var outside := root.path_join("escape.json")
	_write_text(outside, JSON.stringify(_script_json(OLD_ID)))

	var build := root.path_join("build")
	var out := root.path_join("out")
	_export(build, {"scripts/main.json": MAIN_ID})
	_sync(build, out)
	var project_file := out.path_join("project.json")
	var project_json: Dictionary = JSON.parse_string(_read_text(project_file))
	project_json["contents"]["scripts"].append_array([
		{"path": "../escape.json", "id": OLD_ID},
		{"path": "scripts/../../escape.json", "id": OLD_ID},
		{"path": outside, "id": OLD_ID},
	])
	_write_text(project_file, JSON.stringify(project_json, "\t"))
	var reloader := ImporterScript.new()
	var project = reloader.load_project_local(out)
	_check("L7 listed in project.json the launch loads only the script inside the folder (got %s)" % [_script_names(project)],
		_script_names(project) == ["scripts/main"])
	_check("L7 listed in project.json each path outside the folder is reported (got %d)" % reloader.get_error_count(),
		reloader.get_error_count() == 3)

	var old_build := root.path_join("old_build")
	var old_out := root.path_join("old_out")
	_export(old_build, {"scripts/main.json": ""}, [], false)
	_sync(old_build, old_out)
	var meta := _read_meta(old_out)
	meta["script_paths"] = ["scripts/main", "../escape"]
	_write_text(old_out.path_join(META_NAME), JSON.stringify(meta, "\t"))
	reloader = ImporterScript.new()
	project = reloader.load_project_local(old_out)
	_check("L7 listed in the metadata the launch loads only the script inside the folder (got %s)" % [_script_names(project)],
		_script_names(project) == ["scripts/main"])
	_check("L7 listed in the metadata the path outside the folder is reported (got %d)" % reloader.get_error_count(),
		reloader.get_error_count() == 1)

	# The rule itself: rooted, a drive or a scheme in front, or a ".." above the folder is outside.
	# A colon inside a name is not a drive: StoryFlow Editor runs where names may hold one.
	for inside in ["scripts/main.json", "main.json", "act1/../scripts/main.json", "./scripts/main.json",
			"act 1:2.json", "act 1:/intro.json"]:
		_check("L7 %s stays inside the folder" % inside, ImporterScript._stays_inside(inside))
	for outside_path in ["../escape.json", "scripts/../../escape.json", "/escape.json", "\\escape.json",
			"C:/escape.json", "C:\\escape.json", "C:escape.json", "res://escape.json", "user://escape.json"]:
		_check("L7 %s is outside the folder" % outside_path, not ImporterScript._stays_inside(outside_path))


# =============================================================================
# The metadata and its record
# =============================================================================

## M1: the game must always find its project, so an import with errors still writes the metadata's
## runtime keys. Only the ownership record waits for a clean import: it stays as the last clean
## sync wrote it.
func _test_import_with_errors_writes_what_the_game_needs() -> void:
	var build := _temp("m1/build")
	var out := _temp("m1/out")
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png"])
	_sync(build, out)
	var record := _record_of(_read_meta(out))
	_check("M1 [setup] the clean sync wrote a record", record.size() == RECORD_KEYS.size())

	_export(build, {"scripts/main.json": MAIN_ID, "scripts/next.json": INTRO_ID}, ["images/bg.png", "art/other.png"])
	# A folder where one media copy goes, so it can't be written
	DirAccess.make_dir_recursive_absolute(out.path_join("images/other.png"))
	var failing := ImporterScript.new()
	failing.import_project(build, out)
	_check("M1 [setup] the import has one error (got %d)" % failing.get_error_count(), failing.get_error_count() == 1)
	var meta := _read_meta(out)
	_check("M1 after an import with errors the metadata lists the scripts it loaded (got %s)" % [meta.get("script_paths")],
		_sorted(meta.get("script_paths", [])) == ["scripts/main", "scripts/next"])
	_check("M1 and still names the output folder", meta.get("output_dir") == out)
	_check("M1 and its record stays byte for byte as the clean sync wrote it",
		JSON.stringify(_record_of(meta)) == JSON.stringify(record))

	# Inside the Godot project, where this import starts using an image in place and so removes the
	# copy an earlier sync made: the metadata must say where the image is now.
	var root := _inside("m1")
	var in_build := root.path_join("sf/build")
	var in_out := root.path_join("out")
	_export(in_build, {"scripts/main.json": MAIN_ID}, ["images/hero.png", "art/other.png"])
	var original := root.path_join("sf/content/images/hero.png")
	DirAccess.make_dir_recursive_absolute(original.get_base_dir())
	DirAccess.copy_absolute(in_build.path_join("images/hero.png"), original)
	DirAccess.make_dir_recursive_absolute(in_out.path_join("images"))
	DirAccess.copy_absolute(in_build.path_join("images/hero.png"), in_out.path_join("images/hero.png"))
	_write_text(in_out.path_join(META_NAME), JSON.stringify({"output_dir": in_out, "script_paths": ["scripts/main"]}))
	DirAccess.make_dir_recursive_absolute(in_out.path_join("images/other.png"))
	var failing_in_place := ImporterScript.new()
	failing_in_place.import_project(in_build, in_out)
	_check("M1 [setup] the import inside the Godot project has one error (got %d)" % failing_in_place.get_error_count(),
		failing_in_place.get_error_count() == 1)
	_check("M1 [setup] the copy the earlier sync made is gone", not FileAccess.file_exists(in_out.path_join("images/hero.png")))
	_check("M1 after an import with errors the metadata records the image now used in place",
		_read_meta(in_out).get("in_place_images") == {"images/hero.png": original})
	_check("M1 so the next launch finds the image",
		_asset_of(ImporterScript.new().load_project_local(in_out), "scripts/main", "asset_image_1") is Texture2D)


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


## M6: after every sync the dock rewrites the metadata with its own fields and keeps every other key,
## so the record survives it. The real dock is driven. Leaving the tree saves the dock's settings
## file, so the developer's file is put back after, however the checks end: a script error stops
## only the function it happens in, and the checks run in a function of their own.
func _test_dock_save_keeps_the_record() -> void:
	var build := _temp("m6/build")
	var out := _temp("m6/out")
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png"])
	var project = _sync(build, out)

	var had_settings := FileAccess.file_exists(SETTINGS_PATH)
	var saved_settings := FileAccess.get_file_as_string(SETTINGS_PATH) if had_settings else ""
	var dock = DockScript.new()
	root.add_child(dock)
	_check_the_dock_save(dock, project, out)
	root.remove_child(dock)
	dock.free()
	if had_settings:
		var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
		file.store_string(saved_settings)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	_check("M6 the dock's settings file is as it was",
		FileAccess.file_exists(SETTINGS_PATH) == had_settings
			and (not had_settings or FileAccess.get_file_as_string(SETTINGS_PATH) == saved_settings))


func _check_the_dock_save(dock, project, out: String) -> void:
	var record := _record_of(_read_meta(out))
	_check("M6 [setup] the sync wrote a record", record.size() == RECORD_KEYS.size())
	dock._output_path_edit.text = out
	for error_count in [1, 0]:
		var label := "a sync with errors" if error_count > 0 else "a clean sync"
		# Older fields, so the save shows
		var meta := _read_meta(out)
		meta["script_paths"] = []
		meta.erase("synced_at")
		_write_text(out.path_join(META_NAME), JSON.stringify(meta, "\t"))
		dock._on_ws_sync_complete(project, error_count)
		meta = _read_meta(out)
		_check("M6 after %s the dock saves its fields" % label,
			meta.has("synced_at") and meta.get("script_paths") == ["scripts/main"])
		_check("M6 after %s the dock keeps the record as the sync wrote it" % label, _record_of(meta) == record)


## M7: the manager finds the project by the metadata at launch, so a first sync into a fresh folder
## with one error, a media copy that can't be written, must still leave metadata it loads from.
func _test_first_sync_with_an_error_still_loads() -> void:
	var build := _temp("m7/build")
	var out := _temp("m7/out")
	_export(build, {"scripts/main.json": MAIN_ID}, ["art/bg.png"])
	DirAccess.make_dir_recursive_absolute(out.path_join("images/bg.png"))
	var failing := ImporterScript.new()
	failing.import_project(build, out)
	_check("M7 [setup] the first sync has one error (got %d)" % failing.get_error_count(), failing.get_error_count() == 1)
	_check("M7 it records nothing yet", _record_of(_read_meta(out)).is_empty())

	var manager = ManagerScript.new()
	manager._auto_load_project(out.path_join(META_NAME))
	_check("M7 the manager loads the project by the metadata the sync left (got %s)" % [_script_names(manager.get_project())],
		_script_names(manager.get_project()) == ["scripts/main"])
	manager.free()


## M8: the cleanup records the aliases, the characters and the files Clean Up Leftovers leaves alone.
## An import that runs without it, as the .storyflow import plugin's does, rewrites the record from
## what it wrote, so it carries those forward: the aliases and the characters of the same project,
## and the files left alone of any. A later sync then still aliases a character that moves again.
func _test_an_import_without_the_cleanup_keeps_what_only_it_records() -> void:
	var build := _temp("m8/build")
	var out := _temp("m8/out")
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")], "scripts/intro.json": [INTRO_ID, _line("intro")]},
		{HERO: [OLD_HERO, 7]})
	_reconciled_sync(build, out)
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")], "act1/intro.json": [INTRO_ID, _line("intro")]},
		{HERO: [NEW_HERO, 7]})
	_reconciled_sync(build, out)
	var stray := out.path_join("scripts/stray.json")
	_write_text(stray, JSON.stringify(_script_json("")))
	ReconcileScript.leave_leftovers_alone([{"kind": SCRIPT, "file": stray}], out)
	var before := _read_meta(out)
	_check("M8 [setup] the cleanup recorded the aliases, the hero and the file left alone",
		before.get("script_aliases") == {"scripts/intro": "act1/intro"} and before.get("character_aliases") == {OLD_HERO: NEW_HERO}
		and _find_entry(before.get("owned_files", []), HERO) != null and before.get("ignored_leftovers") == [stray])

	# The same build imported again, with no cleanup after it
	_sync(build, out)
	var meta := _read_meta(out)
	_check("M8 an import without the cleanup keeps the script aliases (got %s)" % [meta.get("script_aliases")],
		meta.get("script_aliases") == {"scripts/intro": "act1/intro"})
	_check("M8 and the character aliases (got %s)" % [meta.get("character_aliases")], meta.get("character_aliases") == {OLD_HERO: NEW_HERO})
	_check("M8 and the character entries (got %s)" % [_find_entry(meta.get("owned_files", []), HERO)],
		_find_entry(meta.get("owned_files", []), HERO) == _find_entry(before.get("owned_files", []), HERO))
	_check("M8 and the files left alone (got %s)" % [meta.get("ignored_leftovers")], meta.get("ignored_leftovers") == [stray])
	var owned: Array = meta.get("owned_files", [])
	_check("M8 and still records each script it wrote, at its file (got %s)" % [_identities(owned)],
		_find_entry(owned, MAIN_ID) != null and _find_entry(owned, MAIN_ID)["file"] == out.path_join("scripts/main.json")
		and _find_entry(owned, INTRO_ID) != null and _find_entry(owned, INTRO_ID)["file"] == out.path_join("act1/intro.json"))

	# The hero moves again: the next sync aliases both old keys to where it is now
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")], "act1/intro.json": [INTRO_ID, _line("intro")]},
		{HERO: ["characters\\cast\\hero.sfc", 7]})
	_reconciled_sync(build, out)
	_check("M8 a later sync still aliases the moved character (got %s)" % [_read_meta(out).get("character_aliases")],
		_read_meta(out).get("character_aliases") == {OLD_HERO: "characters\\cast\\hero.sfc", NEW_HERO: "characters\\cast\\hero.sfc"})

	# Another project's build imported without the cleanup takes nothing of this project's but the files
	# left alone
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")]})
	var other_project := build.path_join("project.json")
	var project_json: Dictionary = JSON.parse_string(_read_text(other_project))
	project_json["projectId"] = OTHER_PROJECT_ID
	_write_text(other_project, JSON.stringify(project_json, "\t"))
	_sync(build, out)
	meta = _read_meta(out)
	_check("M8 another project's import takes none of this project's aliases (got %s and %s)" % [meta.get("script_aliases"), meta.get("character_aliases")],
		meta.get("script_aliases") == {} and meta.get("character_aliases") == {})
	_check("M8 nor its characters", _find_entry(meta.get("owned_files", []), HERO) == null)
	_check("M8 and keeps the files left alone (got %s)" % [meta.get("ignored_leftovers")], meta.get("ignored_leftovers") == [stray])


## M9: the dock adds its fields to the metadata after each Live Sync and keeps every other key. A
## metadata file it can't read, as a merge conflict leaves one, is left as it is: rewritten from
## scratch it would lose the record. The sync reports it. The real dock is driven.
func _test_the_dock_leaves_an_unreadable_metadata_file_alone() -> void:
	var build := _temp("m9/build")
	var out := _temp("m9/out")
	_export(build, {"scripts/main.json": MAIN_ID})
	var project = _sync(build, out)
	var conflicted := "<<<<<<< ours\n" + _read_text(out.path_join(META_NAME)) + "=======\n{}\n>>>>>>> theirs\n"
	_write_text(out.path_join(META_NAME), conflicted)
	_with_dock(_check_an_unreadable_metadata_file.bind(project, out, conflicted))


func _check_an_unreadable_metadata_file(dock, project, out: String, conflicted: String) -> void:
	dock._output_path_edit.text = out
	dock._on_ws_sync_complete(project, 0)
	_check("M9 the metadata file the dock can't read is left as it is",
		_read_text(out.path_join(META_NAME)) == conflicted)
	_check("M9 and the sync reports it (got %s)" % dock._status_label.text, dock._status_label.text.contains("1 errors"))


# =============================================================================
# The cleanup after each import
# =============================================================================

## R1: StoryFlow Editor deleted a script and an image. Their files go to the trash, the image's
## .import with it, and leave the record; what the build still has stays. The image's line says
## nothing in StoryFlow Editor uses it any more, never that it was deleted: a medium leaves the build
## when nothing uses it, though its file may still be in the project.
func _test_deleted_files_go_to_the_trash() -> void:
	var build := _temp("r1/build")
	var out := _temp("r1/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID}, ["images/bg.png", "images/old.png"])
	_reconciled_sync(build, out)
	# Godot's .import beside the image's copy
	_write_text(out.path_join("images/old.png.import"), "[remap]\n\nimporter=\"texture\"\n")

	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png"])
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	var gone := [out.path_join("scripts/old.json"), out.path_join("images/old.png"), out.path_join("images/old.png.import")]
	_check("R1 the deleted script, the deleted image and its .import go to the trash (got %s)" % [_trashed],
		_sorted(_trashed) == _sorted(gone.map(_global)))
	_check("R1 they are gone from the output", not gone.any(func(file): return FileAccess.file_exists(file)))
	_check("R1 what the build still has stays",
		FileAccess.file_exists(out.path_join("scripts/main.json")) and FileAccess.file_exists(out.path_join("images/bg.png")))
	var removed: Array = report.get("removed", [])
	_check("R1 the report lists both removals with why (got %s)" % [removed], removed.size() == 2
		and removed.has("Moved %s to the trash: scripts/old was deleted in StoryFlow Editor." % gone[0])
		and removed.has("Moved %s to the trash: nothing in StoryFlow Editor uses images/old.png any more." % gone[1]))
	_check("R1 the image's line never says it was deleted (got %s)" % [removed],
		not removed.any(func(line): return line.contains(gone[1]) and line.contains("deleted")))
	_check("R1 nothing else is reported (got %s)" % [report],
		report.get("kept") == [] and report.get("released") == [] and report.get("moved") == []
		and report.get("aliased") == [] and report.get("not_reconciled") == "" and report.get("media_held") == ""
		and report.get("leftovers") == 0)
	var owned := _owned_files(out)
	_check("R1 the record lists what the build still has, at its files (got %s)" % [owned],
		_identities(owned) == [MAIN_ID, "images/bg.png"]
		and _find_entry(owned, MAIN_ID)["file"] == out.path_join("scripts/main.json")
		and _find_entry(owned, "images/bg.png")["file"] == out.path_join("images/bg.png"))
	var meta := _read_meta(out)
	_check("R1 the record names the project, the export and its version",
		meta.get("project_id") == PROJECT_ID and meta.get("last_reconciled_export") == EXPORTED_AT
		and int(meta.get("record_version", 0)) == 1)


## R2: a file the trash refuses stays where it is, is listed as kept with why, and goes back in the
## record pending; the next sync tries again.
func _test_a_refused_trash_keeps_the_file() -> void:
	var build := _temp("r2/build")
	var out := _temp("r2/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID})
	_reconciled_sync(build, out)

	_export(build, {"scripts/main.json": MAIN_ID})
	var old_file := out.path_join("scripts/old.json")
	_trash_refuses = [_global(old_file)]
	var report := _reconciled_sync(build, out)
	_trash_refuses = []
	_check("R2 the file the trash refused stays", FileAccess.file_exists(old_file))
	var kept: Array = report.get("kept", [])
	_check("R2 it is listed as kept, saying the trash refused it (got %s)" % [kept],
		kept.size() == 1 and kept[0].contains(old_file) and kept[0].contains("trash"))
	_check("R2 nothing is listed as removed", report.get("removed", []).is_empty())
	var entry = _find_entry(_owned_files(out), OLD_ID)
	_check("R2 the record keeps it pending at its file (got %s)" % [entry],
		entry != null and entry["pending"] == true and entry["file"] == old_file)

	# The next sync, with the trash working again
	_trashed.clear()
	report = _reconciled_sync(build, out)
	_check("R2 the next sync takes it to the trash (got %s)" % [_trashed],
		_trashed == [_global(old_file)] and not FileAccess.file_exists(old_file))
	_check("R2 and drops it from the record", not _lists(_owned_files(out), OLD_ID))


## R3: copies are flattened to their file name, so two media paths can share one. A copy a current
## media path still flattens to is never removed, whichever item the record kept it for, and a
## medium renamed with its content kept is the same file when both paths flatten to one copy.
func _test_current_flattened_copies_are_never_removed() -> void:
	var build := _temp("r3/build")
	var out := _temp("r3/out")
	var copy := out.path_join("images/bg.png")
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/a/bg.png"])
	_reconciled_sync(build, out)

	# images/a/bg.png deleted and another image added at images/b/bg.png: one copy for both
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/b/bg.png"])
	_write_png(build.path_join("images/b/bg.png"), Color(0.9, 0.1, 0.1))
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("R3 the copy the new path flattens to is not removed (trashed %s)" % [_trashed],
		_trashed.is_empty() and FileAccess.file_exists(copy))
	_check("R3 it holds the new image", FileAccess.get_md5(copy) == FileAccess.get_md5(build.path_join("images/b/bg.png")))
	_check("R3 nothing is reported removed or kept (got %s)" % [report],
		report.get("removed") == [] and report.get("kept") == [])
	var owned := _owned_files(out)
	_check("R3 the record gives the copy to the new path alone (got %s)" % [owned],
		_identities(owned) == [MAIN_ID, "images/b/bg.png"] and _find_entry(owned, "images/b/bg.png")["file"] == copy)

	# Renamed with its content kept: images/b/bg.png becomes images/c/bg.png, the same copy
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/c/bg.png"])
	_write_png(build.path_join("images/c/bg.png"), Color(0.9, 0.1, 0.1))
	_trashed.clear()
	_reconciled_sync(build, out)
	_check("R3 a renamed medium flattening to the same copy keeps it (trashed %s)" % [_trashed],
		_trashed.is_empty() and FileAccess.file_exists(copy))
	var renamed = _find_entry(_owned_files(out), "images/c/bg.png")
	_check("R3 the record follows the rename (got %s)" % [renamed], renamed != null and renamed["file"] == copy
		and renamed["content_hash"] == FileAccess.get_md5(copy) and not _lists(_owned_files(out), "images/b/bg.png"))


## R4: a scene, resource or script of the project naming a copy by its res:// path or by its uid
## keeps it, pending, and the report names what uses it. A scene the user keeps inside the output
## folder counts too. Scripts are found by path strings, which aliases and the launch filter handle,
## so a scene naming a deleted script's file keeps nothing.
func _test_scenes_naming_a_copy_keep_it() -> void:
	var folder := _inside("r4")
	var build := folder.path_join("build")
	var out := folder.path_join("out")
	var used := out.path_join("images/used.png")
	var by_uid := out.path_join("images/by_uid.png")
	var by_inside := out.path_join("images/by_inside.png")
	var by_code := out.path_join("images/by_code.png")
	var free := out.path_join("images/free.png")
	var old_script := out.path_join("scripts/old.json")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID},
		["images/used.png", "images/by_uid.png", "images/by_inside.png", "images/by_code.png", "images/free.png"])
	_reconciled_sync(build, out)
	# Made up as the test runs, so no file of this repository names it, this one included
	var uid := "uid://r4" + _inside_root.get_file().trim_prefix("_live_sync_reconcile_tmp_")
	_write_text(by_uid + ".import", "[remap]\n\nimporter=\"texture\"\nuid=\"%s\"\n" % uid)
	var level := folder.path_join("levels/level.tscn")
	_write_text(level, "[gd_scene load_steps=3 format=3]\n\n"
		+ "[ext_resource type=\"Texture2D\" path=\"%s\" id=\"1_used\"]\n" % used
		+ "[ext_resource type=\"JSON\" path=\"%s\" id=\"2_old\"]\n\n" % old_script
		+ "[node name=\"Level\" type=\"Node2D\"]\n")
	var theme := folder.path_join("levels/theme.tres")
	_write_text(theme, "[gd_resource type=\"Theme\" load_steps=2 format=3]\n\n"
		+ "[ext_resource type=\"Texture2D\" uid=\"%s\" path=\"res://moved_by_hand.png\" id=\"1_icon\"]\n\n" % uid
		+ "[resource]\n")
	var inside_scene := out.path_join("levels/inside.tscn")
	_write_text(inside_scene, "[gd_scene load_steps=2 format=3]\n\n"
		+ "[ext_resource type=\"Texture2D\" path=\"%s\" id=\"1_art\"]\n\n" % by_inside
		+ "[node name=\"Inside\" type=\"Node2D\"]\n")
	var code := folder.path_join("code/uses_art.gd")
	_write_text(code, "extends Node\n\nconst ART = preload(\"%s\")\n" % by_code)

	_export(build, {"scripts/main.json": MAIN_ID})
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("R4 the copy nothing names goes, and the script a scene names too (got %s)" % [_trashed],
		_sorted(_trashed) == _sorted([_global(free), _global(old_script)]))
	_check("R4 the copy a scene names by its path stays", FileAccess.file_exists(used))
	_check("R4 the copy a resource names by its uid stays", FileAccess.file_exists(by_uid) and FileAccess.file_exists(by_uid + ".import"))
	_check("R4 the copy a scene inside the output folder names stays", FileAccess.file_exists(by_inside))
	_check("R4 the copy a GDScript file preloads stays", FileAccess.file_exists(by_code))
	var kept: Array = report.get("kept", [])
	_check("R4 each is listed with what uses it (got %s)" % [kept], kept.size() == 4
		and kept.any(func(line): return line.contains(used) and line.contains(level))
		and kept.any(func(line): return line.contains(by_uid) and line.contains(theme))
		and kept.any(func(line): return line.contains(by_inside) and line.contains(inside_scene))
		and kept.any(func(line): return line.contains(by_code) and line.contains(code)))
	var owned := _owned_files(out)
	_check("R4 all four stay in the record, pending (got %s)" % [owned],
		_pending_at(owned, used) and _pending_at(owned, by_uid) and _pending_at(owned, by_inside)
		and _pending_at(owned, by_code) and not _lists(owned, OLD_ID) and not _lists(owned, "images/free.png"))


## R5: each folder the removals emptied goes, bottom-up, and so does any folder above it they
## emptied. A folder still holding a file stays, and so does the output root.
func _test_emptied_folders_are_pruned() -> void:
	var build := _temp("r5/build")
	var out := _temp("r5/out")
	_export(build, {"scripts/main.json": MAIN_ID, "act1/chapter1/a.json": ID_A, "act1/chapter1/b.json": ID_B,
		"act2/c.json": ID_C})
	_reconciled_sync(build, out)
	_write_text(out.path_join("act2/notes.txt"), "the user's own")

	_export(build, {"scripts/main.json": MAIN_ID})
	_reconciled_sync(build, out)
	_check("R5 a folder the removals emptied goes", not DirAccess.dir_exists_absolute(out.path_join("act1/chapter1")))
	_check("R5 and so does the folder above it they emptied", not DirAccess.dir_exists_absolute(out.path_join("act1")))
	_check("R5 a folder still holding a file stays",
		DirAccess.dir_exists_absolute(out.path_join("act2")) and FileAccess.file_exists(out.path_join("act2/notes.txt")))
	_check("R5 the output root stays", DirAccess.dir_exists_absolute(out))

	# The output root is never pruned, not even when it is empty
	var empty_root := _temp("r5/empty_root")
	ReconcileScript._prune([empty_root], empty_root)
	_check("R5 an empty output root is never pruned", DirAccess.dir_exists_absolute(empty_root))


## R6: a build imported in place, which every launch does and so does a dock import of the output
## folder itself, reconciles nothing, however the two folders are spelled.
func _test_nothing_runs_in_the_build_folder() -> void:
	var build := _temp("r6/build")
	var out := _inside("r6/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID})
	_reconciled_sync(build, out)
	# The output's project.json no longer lists old.json, as if old had been deleted
	var project_file := out.path_join("project.json")
	var project_json: Dictionary = JSON.parse_string(_read_text(project_file))
	project_json["contents"]["scripts"] = [{"path": "scripts/main.json", "id": MAIN_ID}]
	_write_text(project_file, JSON.stringify(project_json, "\t"))
	var meta_before := _read_text(out.path_join(META_NAME))

	var spellings := [out, out + "/", out.path_join("scripts/.."), _global(out), _global(out) + "/"]
	if _case_insensitive(out):
		spellings.append(_global(out).to_upper())
	for spelling in spellings:
		_trashed.clear()
		var importer := ImporterScript.new()
		var project = importer.import_project(out, out)
		var report: Dictionary = ReconcileScript.new().after_import(importer, project, spelling, out)
		_check("R6 build folder %s: nothing goes to the trash (got %s)" % [spelling, _trashed], _trashed.is_empty())
		_check("R6 build folder %s: the record's deleted script stays" % spelling, FileAccess.file_exists(out.path_join("scripts/old.json")))
		_check("R6 build folder %s: the metadata stays as it was" % spelling, _read_text(out.path_join(META_NAME)) == meta_before)
		_check("R6 build folder %s: the report says nothing (got %s)" % [spelling, report], _says_nothing(report))

	# A dock import of the output folder spelled another way: the importer takes it for a sync and
	# writes its own record, which would forget the deleted script's entry, so the cleanup puts back
	# the record as it was.
	var record_before := JSON.stringify(_record_of(_read_meta(out)))
	var spelled := _global(out) + "/"
	var other_spelling := ImporterScript.new()
	var reimported = other_spelling.import_project(spelled, out)
	_check("R6 [setup] the importer takes the other spelling for a sync and rewrites the record",
		reimported != null and other_spelling.get_error_count() == 0
		and JSON.stringify(_record_of(_read_meta(out))) != record_before)
	_trashed.clear()
	ReconcileScript.new().after_import(other_spelling, reimported, spelled, out)
	_check("R6 the cleanup puts back the record as it was (got %s)" % [_read_meta(out).get("owned_files")],
		JSON.stringify(_record_of(_read_meta(out))) == record_before)
	_check("R6 and removes nothing", _trashed.is_empty() and FileAccess.file_exists(out.path_join("scripts/old.json")))


## R7: the record keeps each file as its sync spelled it, and the output folder can be spelled
## another way at a later sync. Paths are compared after globalize_path, simplify_path and case
## folding, so a file the record spells differently is still the same file: inside the output
## folder, and protected while a current item has it.
func _test_paths_compare_canonically() -> void:
	var build := _temp("r7/build")
	var out := _inside("r7/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID})
	_reconciled_sync(build, out)
	_export(build, {"scripts/main.json": MAIN_ID})
	_trashed.clear()
	var report := _reconciled_sync(build, _global(out) + "/./")
	_check("R7 a file recorded under res:// is in the output folder spelled as an absolute path (got %s)" % [_trashed],
		_trashed == [_global(out.path_join("scripts/old.json"))])
	_check("R7 so it is not released (got %s)" % [report.get("released")], report.get("released") == [])

	# On Windows the dock's output field takes backslashes, and the importer writes the files under
	# them as it joins paths, half one way and half the other: still the same folder.
	if OS.get_name() == "Windows":
		var back_build := _temp("r7/back_build")
		var backslashed := _temp("r7/back_out").replace("/", "\\")
		_export(back_build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID})
		_reconciled_sync(back_build, backslashed)
		_export(back_build, {"scripts/main.json": MAIN_ID})
		_trashed.clear()
		report = _reconciled_sync(back_build, backslashed)
		_check("R7 an output folder typed with backslashes holds what its syncs wrote: the deleted script goes (got %s)" % [_trashed],
			_trashed == [_global(backslashed.path_join("scripts/old.json"))])
		_check("R7 and nothing of it is released (got %s)" % [report.get("released")], report.get("released") == [])

	# On a file system that ignores case, a folder spelled in capitals is the same folder. Outside the
	# Godot project, so Godot does not warn about the spelling it is opened by.
	var capitals := _temp("r7/CaseOut")
	if not _case_insensitive(capitals):
		return
	var case_build := _temp("r7/case_build")
	var lower := capitals.get_base_dir().path_join("caseout")
	_export(case_build, {"scripts/main.json": MAIN_ID}, ["images/a/bg.png"])
	_reconciled_sync(case_build, capitals)
	_export(case_build, {"scripts/main.json": MAIN_ID}, ["images/b/bg.png"])
	_write_png(case_build.path_join("images/b/bg.png"), Color(0.9, 0.1, 0.1))
	_trashed.clear()
	_reconciled_sync(case_build, lower)
	_check("R7 the copy the record spells in capitals is the current copy, so it stays (trashed %s)" % [_trashed],
		_trashed.is_empty() and FileAccess.file_exists(lower.path_join("images/bg.png")))


## R8: an image used in place is StoryFlow Editor's own file in its content folder. It is never
## recorded, and a sync never removes it, not even when a record names it or the image leaves the
## build. Here the output folder holds StoryFlow Editor's project, so the original is inside it.
func _test_in_place_images_are_never_touched() -> void:
	var out := _inside("r8")
	var build := out.path_join("sf/build")
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/hero.png", "images/copied.png"])
	var original := out.path_join("sf/content/images/hero.png")
	DirAccess.make_dir_recursive_absolute(original.get_base_dir())
	DirAccess.copy_absolute(build.path_join("images/hero.png"), original)
	_reconciled_sync(build, out)
	_check("R8 [setup] the image is used in place", _read_meta(out).get("in_place_images") == {"images/hero.png": original})
	_check("R8 [setup] and not recorded", not _lists(_owned_files(out), "images/hero.png"))

	# A record naming the original, as a hand edit could leave one: still used in place, it stays
	_name_in_record(out, original)
	_trashed.clear()
	_reconciled_sync(build, out)
	_check("R8 an image still used in place stays (trashed %s)" % [_trashed], _trashed.is_empty() and FileAccess.file_exists(original))
	_check("R8 and the record does not keep it", not _lists(_owned_files(out), "images/hero.png"))

	# Deleted from the build, with the record naming the original again
	_name_in_record(out, original)
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/copied.png"])
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("R8 an image gone from the build stays in its content folder (trashed %s)" % [_trashed],
		_trashed.is_empty() and FileAccess.file_exists(original))
	_check("R8 nothing is reported about it (got %s)" % [report],
		report.get("removed") == [] and report.get("kept") == [] and report.get("released") == [])
	_check("R8 and the record drops it", not _lists(_owned_files(out), "images/hero.png"))

	# Nor anything else in the content folder, even a file no sync ever used in place
	var sketch := out.path_join("sf/content/images/sketch.png")
	_write_png(sketch, Color(0.3, 0.3, 0.3))
	var meta := _read_meta(out)
	meta["owned_files"].append({"kind": "media", "identity": "images/sketch.png", "source_path": "images/sketch.png",
		"file": sketch, "content_hash": FileAccess.get_md5(sketch), "pending": false})
	_write_text(out.path_join(META_NAME), JSON.stringify(meta, "\t"))
	_trashed.clear()
	_reconciled_sync(build, out)
	_check("R8 a file of the content folder no sync used in place stays (trashed %s)" % [_trashed],
		_trashed.is_empty() and FileAccess.file_exists(sketch))
	_check("R8 and the record drops it too", not _lists(_owned_files(out), "images/sketch.png"))


## R9: a build from an older StoryFlow Editor lists no contents, so nothing tells what left it: the
## import goes on as before and nothing else changes. The dock says once in an editor session that a
## newer StoryFlow Editor enables cleanup, through either way in. The real dock is driven.
func _test_build_without_contents_changes_nothing() -> void:
	var folder := _temp("r9")
	var build := folder.path_join("build")
	var out := _temp("r9/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID})
	_reconciled_sync(build, out)
	var record := _record_of(_read_meta(out))
	_export(build, {"scripts/main.json": ""}, [], false)
	# A fresh editor session
	ReconcileScript._older_editor_noted = false
	_with_dock(_check_the_older_editor_note.bind(folder, build, out, record))


func _check_the_older_editor_note(dock, folder: String, build: String, out: String, record: Dictionary) -> void:
	dock._output_path_edit.text = out
	dock._project_path_edit.text = build
	_trashed.clear()
	dock._on_import_pressed()
	var first: String = dock._report_label.text
	_check("R9 the dock says a newer StoryFlow Editor enables cleanup (got %s)" % first,
		first.contains("newer StoryFlow Editor") and first.contains("cleanup"))
	_check("R9 nothing goes to the trash", _trashed.is_empty())
	_check("R9 the deleted script's file stays", FileAccess.file_exists(out.path_join("scripts/old.json")))
	_check("R9 the record stays as it was", _record_of(_read_meta(out)) == record)

	dock._on_import_pressed()
	_check("R9 the dock says it once (got %s)" % dock._report_label.text, dock._report_label.text.is_empty())
	# And not again through Live Sync. Nothing listens on port 1, and nothing polls the socket.
	dock._sync_port_edit.value = 1
	dock._on_connect_pressed()
	dock._ws_sync._handle_project_updated({"payload": {"projectPath": folder}})
	_check("R9 nor again after a Live Sync (got %s)" % dock._report_label.text, dock._report_label.text.is_empty())
	_check("R9 and still nothing goes to the trash", _trashed.is_empty())
	_check("R9 and the record still stays as it was", _record_of(_read_meta(out)) == record)


## R10 (Review Focus 5): the output folder can hold far more than syncs wrote: StoryFlow Editor's
## project and its content folder, the user's own scenes, images and files named like sync output.
## Only files the record lists are ever touched, with their .import.
func _test_only_recorded_files_are_touched() -> void:
	var game := _inside("r10/game")
	var build := game.path_join("sf/build")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID}, ["images/hero.png", "images/old.png"])
	var original := game.path_join("sf/content/images/hero.png")
	DirAccess.make_dir_recursive_absolute(original.get_base_dir())
	DirAccess.copy_absolute(build.path_join("images/hero.png"), original)
	var users_own := [original, game.path_join("sf/content/scripts/old.sfe"), game.path_join("scripts/user.json"),
		game.path_join("scripts/stale.json"), game.path_join("levels/level.tscn"), game.path_join("images/user.png")]
	_write_text(users_own[1], "{}")
	_write_text(users_own[2], JSON.stringify(_script_json("")))
	_write_text(users_own[3], JSON.stringify(_script_json(INTRO_ID)))
	_write_text(users_own[4], "[gd_scene format=3]\n\n[node name=\"Level\" type=\"Node2D\"]\n")
	_write_png(users_own[5], Color(0.1, 0.9, 0.1))
	_reconciled_sync(build, game)

	_export(build, {"scripts/main.json": MAIN_ID}, ["images/hero.png"])
	_trashed.clear()
	_reconciled_sync(build, game)
	_check("R10 only the recorded files of deleted items go to the trash (got %s)" % [_trashed],
		_sorted(_trashed) == _sorted([_global(game.path_join("scripts/old.json")), _global(game.path_join("images/old.png"))]))
	for file in users_own:
		_check("R10 %s stays" % file, FileAccess.file_exists(file))
	_check("R10 StoryFlow Editor's build stays", FileAccess.file_exists(build.path_join("project.json")))

	# The output set to res:// itself puts everything in the project inside it, so only the record
	# decides what is touched, and a recorded file outside the project is released. A whole sync there
	# would write into this repository, so the rule is checked on its own.
	_check("R10 with the output set to res://, a file in the project is inside it",
		ReconcileScript._is_inside(game.path_join("scripts/old.json"), "res://"))
	_check("R10 with the output set to res://, a file elsewhere is not",
		not ReconcileScript._is_inside(_temp("r10").path_join("old.json"), "res://"))
	_check("R10 with the output set to res://, res:// itself is not inside it, so it is never pruned",
		not ReconcileScript._is_inside("res://", "res://") and not ReconcileScript._is_inside(_global("res://"), "res://"))


## R11: an import with errors reconciles nothing: no file goes, the record stays as the importer
## kept it, and the report says the import had errors.
func _test_import_with_errors_reconciles_nothing() -> void:
	var build := _temp("r11/build")
	var out := _temp("r11/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID}, ["images/bg.png"])
	_reconciled_sync(build, out)
	var record := _record_of(_read_meta(out))

	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png", "art/other.png"])
	# A folder where one media copy goes, so it can't be written
	DirAccess.make_dir_recursive_absolute(out.path_join("images/other.png"))
	var importer := ImporterScript.new()
	var project = importer.import_project(build, out)
	_check("R11 [setup] the import has one error (got %d)" % importer.get_error_count(), importer.get_error_count() == 1)
	_trashed.clear()
	var report: Dictionary = ReconcileScript.new().after_import(importer, project, build, out)
	_check("R11 nothing goes to the trash", _trashed.is_empty() and FileAccess.file_exists(out.path_join("scripts/old.json")))
	_check("R11 the record stays as it was", _record_of(_read_meta(out)) == record)
	_check("R11 the report says the import had errors (got %s)" % report.get("not_reconciled"),
		str(report.get("not_reconciled")).contains("errors"))


## R12: builds the planner skips (one older than the last reconciled, one with a repeated id) and
## one that lacks a script its contents list reconcile nothing, keep the record exactly as the last
## reconciled sync wrote it although the importer rewrote it, and say why.
func _test_skipped_builds_keep_the_record() -> void:
	var build := _temp("r12/build")
	var out := _temp("r12/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID})
	_reconciled_sync(build, out)
	var record := _record_of(_read_meta(out))

	var older := {"metadata": {"title": "ReconcileTest", "created": "2026-01-01T00:00:00.000Z", "modified": "2026-01-01T00:00:00.000Z"}}
	_export(build, {"scripts/main.json": MAIN_ID}, [], true, older)
	_check_not_reconciled("R12 an older build", build, out, record,
		"The build is older than the last one synced, so this sync removed nothing.")

	_export(build, {"scripts/main.json": MAIN_ID, "scripts/twin.json": MAIN_ID})
	_check_not_reconciled("R12 a build with a repeated id", build, out, record, "repeated id")

	_export(build, {"scripts/main.json": MAIN_ID, "scripts/next.json": INTRO_ID})
	DirAccess.remove_absolute(build.path_join("scripts/next.json"))
	_check_not_reconciled("R12 a build that lacks a listed script", build, out, record, "scripts/next.json")


func _check_not_reconciled(what: String, build: String, out: String, record: Dictionary, why: String) -> void:
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("%s removes nothing (got %s)" % [what, _trashed],
		_trashed.is_empty() and FileAccess.file_exists(out.path_join("scripts/old.json")))
	_check("%s keeps the record exactly" % what, JSON.stringify(_record_of(_read_meta(out))) == JSON.stringify(record))
	_check("%s says why (got %s)" % [what, report.get("not_reconciled")], str(report.get("not_reconciled")).contains(why))


## R13: Godot moves nothing. A script moved in StoryFlow Editor is written at its new path by the
## import, its old file goes and its old path leads to the new one. A character is data inside
## characters.json, with no file of its own: the record keeps it by its id and aliases its old key.
func _test_moved_items_are_aliased() -> void:
	var build := _temp("r13/build")
	var out := _temp("r13/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/x.json": ID_A})
	_write_characters(build, {HERO: "characters\\hero.sfc"})
	_reconciled_sync(build, out)
	_check("R13 [setup] the record keeps the character by its id, with no file",
		_find_entry(_owned_files(out), HERO) == {"kind": "character", "identity": HERO, "source_path": "characters\\hero.sfc",
			"file": "", "content_hash": "", "pending": false})

	_export(build, {"scripts/main.json": MAIN_ID, "act1/x.json": ID_A})
	_write_characters(build, {HERO: "characters\\heroes\\hero.sfc"})
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	var old_file := out.path_join("scripts/x.json")
	_check("R13 the import wrote the script at its new path", FileAccess.file_exists(out.path_join("act1/x.json")))
	_check("R13 its old file goes to the trash (got %s)" % [_trashed],
		_trashed == [_global(old_file)] and not FileAccess.file_exists(old_file))
	var meta := _read_meta(out)
	_check("R13 the old script path leads to the new one (got %s)" % [meta.get("script_aliases")],
		meta.get("script_aliases") == {"scripts/x": "act1/x"})
	_check("R13 the old character key leads to the new one (got %s)" % [meta.get("character_aliases")],
		meta.get("character_aliases") == {"characters\\hero.sfc": "characters\\heroes\\hero.sfc"})
	var a = _find_entry(meta["owned_files"], ID_A)
	_check("R13 the record has the script at its new file (got %s)" % [a],
		a != null and a["source_path"] == "act1/x" and a["file"] == out.path_join("act1/x.json"))
	var hero = _find_entry(meta["owned_files"], HERO)
	_check("R13 and the character at its new key (got %s)" % [hero],
		hero != null and hero["source_path"] == "characters\\heroes\\hero.sfc" and hero["file"] == "")
	_check("R13 the report lists both aliases (got %s)" % [report.get("aliased")], report.get("aliased", []).size() == 2)
	_check("R13 the removal says where the script went (got %s)" % [report.get("removed")],
		report.get("removed", []).size() == 1 and report["removed"][0].contains("act1/x"))
	_check("R13 nothing is listed as moved: Godot moves no file", report.get("moved") == [])


## R14: a build of another project switches the folder to it: the record holds that project's items
## alone, nothing of the previous project is removed, and the report says to use a separate output
## folder per project. The next syncs of the new project reconcile as usual.
func _test_another_project_switches_the_folder() -> void:
	var build := _temp("r14/build")
	var out := _temp("r14/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID})
	_reconciled_sync(build, out)

	var other := {"projectId": OTHER_PROJECT_ID}
	_export(build, {"scripts/main.json": MAIN_ID}, [], true, other)
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("R14 nothing of the previous project goes", _trashed.is_empty() and FileAccess.file_exists(out.path_join("scripts/old.json")))
	var meta := _read_meta(out)
	_check("R14 the record is the exporting project's alone (got %s)" % [meta.get("owned_files")],
		meta.get("project_id") == OTHER_PROJECT_ID and _identities(_owned_files(out)) == [MAIN_ID])
	var why := str(report.get("not_reconciled"))
	_check("R14 the report says the folder switched projects (got %s)" % why,
		why.contains("switched") and why.contains("separate output folder"))

	_export(build, {"scripts/main.json": MAIN_ID, "scripts/next.json": INTRO_ID}, [], true, other)
	_reconciled_sync(build, out)
	_export(build, {"scripts/main.json": MAIN_ID}, [], true, other)
	_trashed.clear()
	_reconciled_sync(build, out)
	_check("R14 the next syncs reconcile: the new project's deleted script goes, the old one's stays (got %s)" % [_trashed],
		_trashed == [_global(out.path_join("scripts/next.json"))] and FileAccess.file_exists(out.path_join("scripts/old.json")))


## R15: a data-only sync exports no media, so media are held: a medium gone from its list is neither
## removed nor recorded as gone, and one still listed stays. Scripts still reconcile. The report says
## media were neither moved nor removed, and why.
func _test_data_only_sync_holds_media() -> void:
	var build := _temp("r15/build")
	var out := _temp("r15/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID}, ["images/bg.png", "images/gone.png"])
	_reconciled_sync(build, out)
	var gone_before = _find_entry(_owned_files(out), "images/gone.png")

	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png"], true, {"dataOnly": true})
	_rm_rf(build.path_join("images"))
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("R15 the report says media were held and why (got %s)" % report.get("media_held"),
		report.get("media_held") == "Media were neither moved nor removed: the build was exported with Data Only (Skip Assets), so it holds no media.")
	_check("R15 the deleted script goes and no medium does (got %s)" % [_trashed],
		_trashed == [_global(out.path_join("scripts/old.json"))])
	_check("R15 both copies stay",
		FileAccess.file_exists(out.path_join("images/bg.png")) and FileAccess.file_exists(out.path_join("images/gone.png")))
	var owned := _owned_files(out)
	_check("R15 the medium gone from the list stays in the record as it was (got %s)" % [owned],
		gone_before != null and _find_entry(owned, "images/gone.png") == gone_before)
	_check("R15 the medium still listed stays in the record", _lists(owned, "images/bg.png"))


## R16: a script deleted and another made at its path: the import writes the new one over the old
## file, so the file is the new script's and nothing goes.
func _test_reused_path_belongs_to_the_new_script() -> void:
	var build := _temp("r16/build")
	var out := _temp("r16/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/x.json": ID_A})
	_reconciled_sync(build, out)
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/x.json": ID_C})
	_trashed.clear()
	_reconciled_sync(build, out)
	var file := out.path_join("scripts/x.json")
	_check("R16 nothing goes to the trash (got %s)" % [_trashed], _trashed.is_empty())
	var text := _read_text(file)
	_check("R16 the file holds the new script", text.contains(ID_C))
	var owned := _owned_files(out)
	_check("R16 the record gives the file to the new script alone (got %s)" % [owned],
		not _lists(owned, ID_A) and _find_entry(owned, ID_C) != null and _find_entry(owned, ID_C)["file"] == file)


## R17: Live Sync reconciles after its import and the dock shows what it did. The real dock is
## driven.
func _test_live_sync_shows_its_report() -> void:
	var folder := _temp("r17")
	var build := folder.path_join("build")
	var out := _temp("r17/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID})
	_reconciled_sync(build, out)
	_export(build, {"scripts/main.json": MAIN_ID})
	_with_dock(_check_the_live_sync_report.bind(folder, out))


func _check_the_live_sync_report(dock, folder: String, out: String) -> void:
	dock._output_path_edit.text = out
	# Nothing listens on port 1, and nothing polls the socket
	dock._sync_port_edit.value = 1
	dock._on_connect_pressed()
	_trashed.clear()
	dock._ws_sync._handle_project_updated({"payload": {"projectPath": folder}})
	var old_file := out.path_join("scripts/old.json")
	_check("R17 the sync's removal reaches the trash (got %s)" % [_trashed], _trashed == [_global(old_file)])
	_check("R17 the dock shows it (got %s)" % dock._report_label.text, dock._report_label.text.contains(old_file))
	_check("R17 the dock's status shows the sync (got %s)" % dock._status_label.text, dock._status_label.text.begins_with("Sync:"))


## R18: the files that could name a copy are read through a seam the tests stand in for, and put
## back after, however the checks end. project.godot naming a copy, as an application icon does,
## keeps it. A file or a folder that can't be read means the sync can't tell what uses its copies:
## every media file it would remove is kept, pending, and the report names what it could not read.
## Scripts still go.
func _test_unreadable_files_keep_media() -> void:
	var real_read: Callable = ReconcileScript.read_text
	_check_unreadable_files(real_read)
	ReconcileScript.read_text = real_read


func _check_unreadable_files(real_read: Callable) -> void:
	var folder := _inside("r18")
	var build := folder.path_join("build")
	var out := folder.path_join("out")
	var icon := out.path_join("images/icon.png")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID}, ["images/icon.png"])
	_reconciled_sync(build, out)
	ReconcileScript.read_text = func(path: String):
		var text = real_read.call(path)
		if path == "res://project.godot" and text != null:
			return text + "\n[application]\n\nconfig/icon=\"%s\"\n" % icon
		return text
	_export(build, {"scripts/main.json": MAIN_ID})
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("R18 the copy project.godot names stays, the deleted script goes (got %s)" % [_trashed],
		_trashed == [_global(out.path_join("scripts/old.json"))] and FileAccess.file_exists(icon))
	_check("R18 it is listed with project.godot (got %s)" % [report.get("kept")], report.get("kept", []).size() == 1
		and report["kept"][0].contains(icon) and report["kept"][0].contains("res://project.godot"))

	# A scene that can't be read, among those the sync looks in
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/x.json": ID_A}, ["images/a.png", "images/b.png"])
	_reconciled_sync(build, out)
	var broken := folder.path_join("levels/broken.tscn")
	_write_text(broken, "[gd_scene format=3]\n")
	ReconcileScript.read_text = func(path: String): return null if path == broken else real_read.call(path)
	_export(build, {"scripts/main.json": MAIN_ID})
	_trashed.clear()
	report = _reconciled_sync(build, out)
	var media := [icon, out.path_join("images/a.png"), out.path_join("images/b.png")]
	_check("R18 a scene that can't be read keeps every media file the sync would remove, and the script goes (got %s)" % [_trashed],
		_trashed == [_global(out.path_join("scripts/x.json"))] and media.all(func(file): return FileAccess.file_exists(file)))
	var kept: Array = report.get("kept", [])
	_check("R18 each is listed naming the scene it could not read (got %s)" % [kept], kept.size() == 3
		and media.all(func(file): return kept.any(func(line): return line.contains(file) and line.contains(broken))))
	var owned := _owned_files(out)
	_check("R18 each stays in the record, pending", media.all(func(file): return _pending_at(owned, file)))

	# A folder that can't be opened is reported too, never passed over
	var unreadable: Array = []
	var missing := folder.path_join("no_such_folder")
	var found := ReconcileScript._text_files(missing, unreadable)
	_check("R18 a folder that can't be opened is reported (got %s)" % [unreadable], found.is_empty() and unreadable == [missing])


## R19: a recorded file goes only where a sync writes a file of its kind: a script's is a .json in
## the output folder that is no sidecar at its root, a media copy's sits in the output's images, audio
## or media folder. Anything else a damaged or hand-merged record names is never touched: the report
## lists it and the record lets it go.
func _test_only_files_where_syncs_write_them_go() -> void:
	var build := _temp("r19/build")
	var out := _temp("r19/out")
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png"])
	_reconciled_sync(build, out)
	var notes := out.path_join("notes.txt")
	_write_text(notes, "the user's own")
	var level := out.path_join("levels/level.tscn")
	_write_text(level, "[gd_scene format=3]\n")
	var project_file := out.path_join("project.json")
	var meta := _read_meta(out)
	meta["owned_files"].append_array([
		{"kind": "script", "identity": OLD_ID, "source_path": "scripts/old", "file": project_file, "content_hash": "", "pending": false},
		{"kind": "script", "identity": ID_B, "source_path": "notes", "file": notes, "content_hash": "", "pending": false},
		{"kind": "media", "identity": "levels/level.tscn", "source_path": "levels/level.tscn", "file": level, "content_hash": "", "pending": false},
	])
	_write_text(out.path_join(META_NAME), JSON.stringify(meta, "\t"))

	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("R19 none of them goes (trashed %s)" % [_trashed], _trashed.is_empty()
		and FileAccess.file_exists(project_file) and FileAccess.file_exists(notes) and FileAccess.file_exists(level))
	var kept: Array = report.get("kept", [])
	_check("R19 each is listed (got %s)" % [kept], kept.size() == 3
		and [project_file, notes, level].all(func(file): return kept.any(func(line): return line.contains(file))))
	var owned := _owned_files(out)
	_check("R19 and the record lets them go (got %s)" % [owned],
		not _lists(owned, OLD_ID) and not _lists(owned, ID_B) and not _lists(owned, "levels/level.tscn"))

	# With the output set to res:// itself, where a whole sync would write into this repository, the
	# rule is checked on its own: project.godot and the sidecars at the root are never a script's file,
	# while a script named like a sidecar in a folder below is one.
	for row in [[SCRIPT, "res://scripts/x.json", true], [SCRIPT, "res://act1/x.json", true],
			[SCRIPT, "res://project.godot", false], [SCRIPT, "res://project.json", false],
			[SCRIPT, "res://storyflow_import_meta.json", false], [SCRIPT, "res://characters.json", false],
			[SCRIPT, "res://character-index.json", false], [SCRIPT, "res://data-assets.json", false],
			[SCRIPT, "res://act1/characters.json", true], [SCRIPT, "res://act1/project.json", true],
			[SCRIPT, "res://scripts/x.png", false],
			[MEDIA, "res://images/a.png", true], [MEDIA, "res://audio/a.mp3", true], [MEDIA, "res://media/a.bin", true],
			[MEDIA, "res://a.png", false], [MEDIA, "res://images/more/a.png", false], [MEDIA, "res://project.godot", false],
			[CHARACTER, "res://images/a.png", false]]:
		var entry := {"kind": row[0], "file": row[1]}
		_check("R19 with the output set to res://, a %s at %s is%s where syncs write one" % [row[0], row[1], "" if row[2] else " not"],
			ReconcileScript._is_where_syncs_write(entry, "res://") == row[2])


## R20: StoryFlow Editor names a script after its file, so a script can share a sidecar's name in a
## folder below the build's root, such as act1/characters.json. It is a script like any other: the
## sync loads it, the build reads as complete, the record holds it, the launch loads it as the sync
## did, and once deleted in StoryFlow Editor its file goes. The sidecars at the root are no scripts.
func _test_scripts_named_like_sidecars_are_scripts() -> void:
	var build := _temp("r20/build")
	var out := _temp("r20/out")
	_export(build, {"scripts/main.json": MAIN_ID, "act1/characters.json": ID_A, "act1/data-assets.json": ID_B})
	var importer := ImporterScript.new()
	var project = importer.import_project(build, out)
	_check("R20 the sync loads the scripts named like sidecars, and no sidecar (got %s)" % [_script_names(project)],
		_script_names(project) == ["act1/characters", "act1/data-assets", "scripts/main"])
	var report: Dictionary = ReconcileScript.new().after_import(importer, project, build, out) if project != null else {}
	_check("R20 so the build is complete and the sync reconciles (got %s)" % report.get("not_reconciled"),
		report.get("not_reconciled") == "")
	var owned := _owned_files(out)
	_check("R20 the record holds each at its file (got %s)" % [owned],
		_find_entry(owned, ID_A) != null and _find_entry(owned, ID_A)["file"] == out.path_join("act1/characters.json")
		and _find_entry(owned, ID_B) != null and _find_entry(owned, ID_B)["file"] == out.path_join("act1/data-assets.json"))
	var launched = ImporterScript.new().load_project_local(out)
	_check("R20 the launch loads the scripts the sync loaded (got %s)" % [_script_names(launched)],
		_script_names(launched) == _script_names(project))

	_export(build, {"scripts/main.json": MAIN_ID, "act1/data-assets.json": ID_B})
	_trashed.clear()
	_reconciled_sync(build, out)
	_check("R20 once deleted in StoryFlow Editor, act1/characters.json goes to the trash (got %s)" % [_trashed],
		_trashed == [_global(out.path_join("act1/characters.json"))])
	_check("R20 the sidecars at the output's root stay",
		FileAccess.file_exists(out.path_join("characters.json")) and FileAccess.file_exists(out.path_join("data-assets.json")))


## R21: every export that lists its contents writes character-index.json and data-assets.json before
## project.json, so a build that lists its contents without one of them is torn: it would read as
## having no characters or no Data Assets. It imports as before, reconciles nothing, keeps the record
## and names what is missing. With both there, the next sync reconciles.
func _test_a_torn_build_reconciles_nothing() -> void:
	var build := _temp("r21/build")
	var out := _temp("r21/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID})
	_reconciled_sync(build, out)
	var record := _record_of(_read_meta(out))

	for missing in [["character-index.json"], ["data-assets.json"], ["character-index.json", "data-assets.json"]]:
		_export(build, {"scripts/main.json": MAIN_ID})
		for name in missing:
			DirAccess.remove_absolute(build.path_join(name))
		var named := " and ".join(PackedStringArray(missing))
		_check_not_reconciled("R21 a build without %s" % named, build, out, record,
			"The build is incomplete, so this sync removed nothing: %s %s missing. Export again from StoryFlow Editor." % [
				named, "is" if missing.size() == 1 else "are"])

	_export(build, {"scripts/main.json": MAIN_ID})
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("R21 with both there the sync reconciles: the deleted script goes (got %s)" % [_trashed],
		report.get("not_reconciled") == "" and _trashed == [_global(out.path_join("scripts/old.json"))])


## R22: StoryFlow Editor lists the sources it could not read as it exported (an unreadable character,
## Data Asset, UI document or global-variables.json) under project.json's skippedSources, and the build
## lacks what they held. Such a sync imports as before, reconciles nothing, keeps the record, names the
## first file and how many more, and says to fix it in StoryFlow Editor. An empty list, like none,
## skips nothing. The list is read with the contents list: whole, or not at all.
func _test_skipped_sources_reconcile_nothing() -> void:
	var build := _temp("r22/build")
	var out := _temp("r22/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID})
	_reconciled_sync(build, out)
	var record := _record_of(_read_meta(out))

	_export(build, {"scripts/main.json": MAIN_ID}, [], true, {"skippedSources": ["characters/hero.sfc"]})
	_check_not_reconciled("R22 one source skipped", build, out, record,
		"StoryFlow Editor skipped characters/hero.sfc because it could not read it, so this sync removed nothing. Fix that file in StoryFlow Editor, then sync again.")
	_export(build, {"scripts/main.json": MAIN_ID}, [], true, {"skippedSources": ["characters/hero.sfc", "global-variables.json"]})
	_check_not_reconciled("R22 two sources skipped", build, out, record,
		"StoryFlow Editor skipped characters/hero.sfc and 1 more file because it could not read them, so this sync removed nothing. Fix them in StoryFlow Editor, then sync again.")
	_export(build, {"scripts/main.json": MAIN_ID}, [], true,
		{"skippedSources": ["characters/hero.sfc", "global-variables.json", "ui/menu.sfui"]})
	_check_not_reconciled("R22 three sources skipped", build, out, record,
		"StoryFlow Editor skipped characters/hero.sfc and 2 more files because it could not read them, so this sync removed nothing. Fix them in StoryFlow Editor, then sync again.")

	# Reading the list
	var contents := {"scripts": [{"path": "scripts/main.json", "id": MAIN_ID}], "media": []}
	for row in [["no list", {"contents": contents}, []], ["an empty list", {"contents": contents, "skippedSources": []}, []],
			["a null list", {"contents": contents, "skippedSources": null}, []],
			["a list of paths", {"contents": contents, "skippedSources": ["data/table.sfd", "ui/menu.sfui"]}, ["data/table.sfd", "ui/menu.sfui"]]]:
		var read := ImporterScript.read_build_contents(row[1])
		_check("R22 %s reads as the sources skipped (got %s)" % [row[0], read.get("skipped_sources")],
			read.get("skipped_sources") == row[2] and read["error"] == "" and read["scripts"].size() == 1)
	for broken in [{"contents": contents, "skippedSources": "ui/menu.sfui"}, {"contents": contents, "skippedSources": [5]},
			{"contents": contents, "skippedSources": [""]}, {"contents": contents, "skippedSources": {"a": "b"}}]:
		var read := ImporterScript.read_build_contents(broken)
		_check("R22 %s can't be read, so the build reads as one whose contents can't be read" % JSON.stringify(broken),
			read["error"] != "" and read["scripts"].is_empty() and read.get("skipped_sources") == [])

	_export(build, {"scripts/main.json": MAIN_ID}, [], true, {"skippedSources": []})
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("R22 an empty list skips nothing: the sync reconciles (got %s)" % [_trashed],
		report.get("not_reconciled") == "" and _trashed == [_global(out.path_join("scripts/old.json"))])


## R23: a full sync whose build lists a media file it doesn't hold holds media: none is moved or
## removed. StoryFlow Editor lists a medium whose file is missing from its project, so one broken
## reference holds every media cleanup, and the report names the missing file and how many more and
## says to fix it. Scripts still reconcile. The dock shows the sentence.
func _test_a_missing_media_file_is_named() -> void:
	var build := _temp("r23/build")
	var out := _temp("r23/out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID}, ["images/bg.png", "images/gone.png"])
	_reconciled_sync(build, out)

	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png", "images/missing.png"])
	DirAccess.remove_absolute(build.path_join("images/missing.png"))
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("R23 the deleted script goes and no medium does (got %s)" % [_trashed],
		_trashed == [_global(out.path_join("scripts/old.json"))] and FileAccess.file_exists(out.path_join("images/gone.png")))
	_check("R23 the report names the missing file (got %s)" % report.get("media_held"),
		report.get("media_held") == "Media were neither moved nor removed: images/missing.png is listed in the build but isn't in it, as happens when its file is missing from the StoryFlow Editor project. Fix that reference in StoryFlow Editor, then sync again.")

	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png", "images/missing.png", "images/lost.png", "art/lost.png"])
	for path in ["images/missing.png", "images/lost.png", "art/lost.png"]:
		DirAccess.remove_absolute(build.path_join(path))
	report = _reconciled_sync(build, out)
	_check("R23 more than one missing: the first named and how many more (got %s)" % report.get("media_held"),
		report.get("media_held") == "Media were neither moved nor removed: images/missing.png and 2 more media files are listed in the build but aren't in it, as happens when their files are missing from the StoryFlow Editor project. Fix those references in StoryFlow Editor, then sync again.")
	_with_dock(func(dock):
		dock._show_report(report)
		_check("R23 the dock shows it (got %s)" % dock._report_label.text,
			not str(report.get("media_held", "")).is_empty() and dock._report_label.text.contains(str(report.get("media_held")))))


## R24: Godot answers no text for a read cut short, and its seek back clears the error, so a file
## that holds bytes but reads as no text can't be told to name nothing. The scan counts it as a file
## it could not read, keeps every media file the sync would remove and names it. A file holding only
## the UTF-8 byte order mark, as an editor saves an empty file, is read as empty.
func _test_a_file_read_short_keeps_media() -> void:
	var folder := _inside("r24")
	var build := folder.path_join("build")
	var out := folder.path_join("out")
	_export(build, {"scripts/main.json": MAIN_ID, "scripts/old.json": OLD_ID}, ["images/old.png"])
	_reconciled_sync(build, out)
	var copy := out.path_join("images/old.png")
	# A script preloading the copy whose bytes begin with a NUL, which Godot reads as no text at all
	var short := folder.path_join("code/short.gd")
	var bytes := PackedByteArray([0])
	bytes.append_array(("extends Node\n\nconst ART = preload(\"%s\")\n" % copy).to_utf8_buffer())
	_write_bytes(short, bytes)
	var empty := folder.path_join("code/empty.gd")
	_write_bytes(empty, PackedByteArray([0xEF, 0xBB, 0xBF]))
	var reader := FileAccess.open(short, FileAccess.READ)
	_check("R24 [setup] the file holds bytes and reads as no text, with no error",
		reader != null and reader.get_length() > 0 and reader.get_as_text() == "" and reader.get_error() == OK)
	reader = null
	_check("R24 the scan's reader can't read it", ReconcileScript._read_text(short) == null)
	_check("R24 a file of the byte order mark alone reads as empty", ReconcileScript._read_text(empty) == "")

	_export(build, {"scripts/main.json": MAIN_ID})
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	# Gone before the checks, so no later sync's scan meets them
	DirAccess.remove_absolute(short)
	DirAccess.remove_absolute(empty)
	_check("R24 the copy stays and the deleted script goes (got %s)" % [_trashed],
		_trashed == [_global(out.path_join("scripts/old.json"))] and FileAccess.file_exists(copy))
	var kept: Array = report.get("kept", [])
	_check("R24 the copy is listed, naming the file it could not read (got %s)" % [kept],
		kept.size() == 1 and kept[0].contains(copy) and kept[0].contains(short))


## R25: a C# script names a copy by its res:// path as a GDScript file does (GD.Load), so it keeps
## the copy, listed with the file.
func _test_csharp_naming_a_copy_keeps_it() -> void:
	var folder := _inside("r25")
	var build := folder.path_join("build")
	var out := folder.path_join("out")
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/art.png", "images/free.png"])
	_reconciled_sync(build, out)
	var art := out.path_join("images/art.png")
	var code := folder.path_join("code/Art.cs")
	_write_text(code, "using Godot;\n\npublic partial class Art : Node\n{\n\tpublic override void _Ready() => GD.Load<Texture2D>(\"%s\");\n}\n" % art)

	_export(build, {"scripts/main.json": MAIN_ID})
	_trashed.clear()
	var report := _reconciled_sync(build, out)
	_check("R25 the copy a C# script names stays, the other goes (got %s)" % [_trashed],
		_trashed == [_global(out.path_join("images/free.png"))] and FileAccess.file_exists(art))
	var kept: Array = report.get("kept", [])
	_check("R25 it is listed with the C# script (got %s)" % [kept], kept.size() == 1 and kept[0].contains(art) and kept[0].contains(code))
	DirAccess.remove_absolute(code)


## R26: the dock's report can run to many lines. It sits below Import Project and Clean Up Leftovers
## and scrolls in the room they leave, so however long it is, it never makes the dock's content
## taller and never pushes them out of view. The real dock is driven.
func _test_a_long_report_keeps_the_dock_buttons_in_view() -> void:
	_with_dock(_check_a_long_report)


func _check_a_long_report(dock) -> void:
	var content: Control = dock.get_child(0)
	dock._show_report({})
	var height := content.get_combined_minimum_size().y
	var lines := []
	for i in 60:
		lines.append("Moved res://storyflow/scripts/chapter_%d/a_long_path_to_a_script.json to the trash: scripts/chapter_%d/a_long_path_to_a_script was deleted in StoryFlow Editor." % [i, i])
	dock._show_report({"removed": lines})
	_check("R26 [setup] the dock shows the long report", dock._report_label.text.contains("chapter_59"))
	_check("R26 a long report leaves the dock's content as tall as it was (got %s, was %s)" % [content.get_combined_minimum_size().y, height],
		content.get_combined_minimum_size().y == height)
	var parent: Node = dock._report_label.get_parent()
	_check("R26 the report scrolls", parent is ScrollContainer)
	var order := content.get_children()
	_check("R26 below Import Project and Clean Up Leftovers",
		order.find(parent) > order.find(dock._import_button) and order.find(parent) > order.find(dock._cleanup_button))
	dock._show_report({})


# =============================================================================
# Leftovers from syncs before the ownership record
# =============================================================================

## C1: an older StoryFlow Editor's syncs left a script StoryFlow Editor moved since, one it deleted
## and an image no longer used, and a newer one's sync recorded only what its build has. They are found
## by path anywhere in the output folder, scripts then media, a copy in its audio and media folders
## too, and nothing is looked into yet.
func _test_leftovers_are_found() -> void:
	var out: String = _with_leftovers("c1")[1]
	_write_text(out.path_join("images/old.png.import"), "[remap]\n")
	_write_text(out.path_join("audio/old.mp3"), "ID3")
	_write_text(out.path_join("media/old.bin"), "data")
	var found := ReconcileScript.find_leftovers(out)
	_check("C1 the leftovers are found, scripts then media, each by path (got %s)" % [_files_of(found)],
		_files_of(found) == [out.path_join("act1/old/notes.json"), out.path_join("scripts/intro.json"),
			out.path_join("audio/old.mp3"), out.path_join("images/old.png"), out.path_join("media/old.bin")])
	var kinds := found.map(func(leftover): return leftover["kind"])
	_check("C1 each with its kind (got %s)" % [kinds], kinds == [SCRIPT, SCRIPT, MEDIA, MEDIA, MEDIA])
	var paths := found.map(func(leftover): return leftover["path"])
	_check("C1 each with its path in the output folder (got %s)" % [paths],
		paths == ["act1/old/notes.json", "scripts/intro.json", "audio/old.mp3", "images/old.png", "media/old.bin"])
	_check("C1 nothing is paired or looked into yet", found.all(func(leftover):
		return leftover["paired_with"] == "" and leftover["used_by"] == [] and leftover["unreadable"] == ""))


## C2: a leftover is a file of a shape syncs write that no sync accounts for, a script one only when
## it is a StoryFlow script. Nothing else ever is, and nothing in a folder below the output folder
## that is another sync's output folder or a build folder (StoryFlow Editor's project is C11's), nor
## anything outside it. Sidecar names are compared as the importer's sweep compares them, at the root
## alone: the leftover scripts are exactly what the sweep would load.
func _test_what_is_never_a_leftover() -> void:
	var build := _temp("c2/build")
	var out := _temp("c2/out")
	_export(build, {"scripts/main.json": MAIN_ID}, ["images/bg.png"])
	_reconciled_sync(build, out)
	# Each .json holds a real script, so only its own rule keeps it out
	for relative in [
		# Sidecars at the root
		"global-variables.json", "character-index.json", "localization.json",
		# Godot's own files beside a copy, and hidden ones
		"images/bg.png.import", "images/bg.png.uid", ".hidden/old.json", "images/.old.png",
		# Not where a sync writes a file of its kind
		"notes.txt", "old.png", "art/old.png", "images/sub/old.png", "scripts/old.txt",
		# Another sync's output folder inside this one, and a build folder
		"chapter2/project.json", "chapter2/" + META_NAME, "chapter2/scripts/x.json",
		"exports/build/project.json", "exports/build/scripts/y.json",
	]:
		_write_text(out.path_join(relative), JSON.stringify(_script_json("")) if relative.get_extension() == "json" else "{}")
	_write_text(_temp("c2/elsewhere").path_join("scripts/w.json"), JSON.stringify(_script_json("")))
	var found := ReconcileScript.find_leftovers(out)
	_check("C2 nothing a sync accounts for, and nothing of another shape or place, is a leftover (got %s)" % [_files_of(found)],
		found.is_empty())
	# A script named like a sidecar in a folder below the root is a script, a leftover when nothing
	# accounts for it
	var named_like := [out.path_join("act1/characters.json"), out.path_join("act1/data-assets.json")]
	for file in named_like:
		_write_text(file, JSON.stringify(_script_json("")))
	found = ReconcileScript.find_leftovers(out)
	_check("C2 a script named like a sidecar below the root is a leftover (got %s)" % [_files_of(found)], _files_of(found) == named_like)
	for file in named_like:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(out.path_join("act1"))
	# A copy a current media path flattens to that the record doesn't hold, as after an import with
	# errors that copied it, is no leftover either
	var meta := _read_meta(out)
	meta["owned_files"] = meta["owned_files"].filter(func(entry): return entry["kind"] != MEDIA)
	_write_text(out.path_join(META_NAME), JSON.stringify(meta, "\t"))
	found = ReconcileScript.find_leftovers(out)
	_check("C2 a copy a current media path flattens to is no leftover, held or not (got %s)" % [_files_of(found)], found.is_empty())
	# A .json that is no StoryFlow script never is one: the user's own JSON, a list, text that is no
	# JSON, nodes that are a list, that lack the start node or whose "0" is no start. A real script
	# beside them is.
	var real := out.path_join("data/real.json")
	_write_text(real, JSON.stringify(_script_json("")))
	for not_a_script in [["settings.json", JSON.stringify({"volume": 3})], ["list.json", "[1, 2]"], ["garbled.json", "{ not json"],
			["nodes_list.json", JSON.stringify({"nodes": ["0"]})], ["no_start.json", JSON.stringify({"nodes": {"1": {"type": "dialogue"}}})],
			["other_start.json", JSON.stringify({"nodes": {"0": {"type": "dialogue"}}})]]:
		_write_text(out.path_join("data").path_join(not_a_script[0]), not_a_script[1])
	found = ReconcileScript.find_leftovers(out)
	_check("C2 a .json that is no StoryFlow script is never a leftover, a real one beside it is (got %s)" % [_files_of(found)],
		_files_of(found) == [real])

	# The same files in a folder the importer sweeps, with no list of its scripts, and in an output
	# folder whose contents list names none of them: each sidecar name at the root, and below it as
	# written and in other letter case
	var swept := _temp("c2/swept")
	var listed := _temp("c2/listed")
	var names := ["characters.json", "data-assets.json", "character-index.json", "localization.json", "global-variables.json"]
	for folder in [swept, listed]:
		for i in names.size():
			var cased: String = names[i].substr(0, 1).to_upper() + names[i].substr(1)
			_write_text(folder.path_join(names[i]), JSON.stringify(_script_json("")))
			_write_text(folder.path_join("exact%d/%s" % [i, names[i]]), JSON.stringify(_script_json("")))
			_write_text(folder.path_join("cased%d/%s" % [i, cased]), JSON.stringify(_script_json("")))
	_write_text(swept.path_join("project.json"), JSON.stringify({"metadata": {"title": "Swept"}}))
	_write_text(listed.path_join("project.json"), JSON.stringify({"projectId": PROJECT_ID, "contents": {"scripts": [], "media": []}}))
	_write_text(listed.path_join(META_NAME), JSON.stringify({"script_paths": []}))
	var loaded := _script_names(ImporterScript.new().load_project_local(swept))
	_check("C2 [setup] the sweep loads every script below the root, a sidecar's name or not, and no sidecar at the root (got %s)" % [loaded],
		loaded.size() == 2 * names.size() and loaded.all(func(script_path): return script_path.contains("/")))
	var leftover_scripts := _sorted(ReconcileScript.find_leftovers(listed).map(func(leftover): return leftover["path"].trim_suffix(".json")))
	_check("C2 the leftover scripts are exactly what the importer's sweep loads (got %s)" % [leftover_scripts],
		leftover_scripts == loaded)


## C3: each reconciling sync counts the leftovers it can see, by path, and names the command that
## cleans them up as the dock shows it; the dock shows the sentence with the sync's report. A sync
## that reconciles nothing counts none, and once they are cleaned up the next sync counts none.
func _test_a_sync_counts_the_leftovers() -> void:
	var made := _with_leftovers("c3")
	var build: String = made[0]
	var out: String = made[1]
	var report := _reconciled_sync(build, out)
	_check("C3 a reconciling sync counts the leftovers (got %s)" % report.get("leftovers"), report.get("leftovers") == 3)
	_check("C3 and names the command where the dock shows it, the dock by the name on its tab (got %s)" % ReconcileScript.leftovers_note(3),
		ReconcileScript.leftovers_note(3) == "Earlier syncs left 3 files that no sync tracks. To review them, press Clean Up Leftovers... in the StoryFlow dock.")
	_check("C3 one leftover is one file (got %s)" % ReconcileScript.leftovers_note(1),
		ReconcileScript.leftovers_note(1) == "Earlier syncs left 1 file that no sync tracks. To review it, press Clean Up Leftovers... in the StoryFlow dock.")
	_with_dock(_check_the_leftovers_note.bind(build, out))

	ReconcileScript.new().clean_up_leftovers(ReconcileScript.find_leftovers(out), out)
	report = _reconciled_sync(build, out)
	_check("C3 once they are cleaned up the next sync counts none (got %s)" % report.get("leftovers"), report.get("leftovers") == 0)

	# Syncs that reconcile nothing: a build from an older StoryFlow Editor, and one of another project
	var again := _with_leftovers("c3/again")
	_export_nodes(again[0], _current_story(), ["images/bg.png"], false)
	report = _reconciled_sync(again[0], again[1])
	_check("C3 a build from an older StoryFlow Editor counts none (got %s)" % report.get("leftovers"), report.get("leftovers") == 0)
	_check("C3 and with no contents list to tell what is current, the command finds none either",
		ReconcileScript.find_leftovers(again[1]).is_empty())
	_export_nodes(again[0], _current_story(), ["images/bg.png"], true, {"projectId": OTHER_PROJECT_ID})
	report = _reconciled_sync(again[0], again[1])
	_check("C3 [setup] the folder switched projects", str(report.get("not_reconciled")).contains("switched"))
	_check("C3 nor does a switch to another project (got %s)" % report.get("leftovers"), report.get("leftovers") == 0)


func _check_the_leftovers_note(dock, build: String, out: String) -> void:
	dock._output_path_edit.text = out
	dock._project_path_edit.text = build
	dock._on_import_pressed()
	var note := ReconcileScript.leftovers_note(3)
	_check("C3 the dock shows the sentence with the sync's report (got %s)" % dock._report_label.text,
		dock._report_label.text.contains(note))
	_check("C3 the dock's button is named as the sentence names it (got %s)" % dock._cleanup_button.text,
		dock._cleanup_button.text == "Clean Up Leftovers..." and note.contains(dock._cleanup_button.text))
	# The editor shows the dock's node name on its tab, as the plugin names it
	var plugin_source := FileAccess.get_file_as_string("res://addons/storyflow/storyflow_plugin.gd")
	_check("C3 the sentence names the dock as its tab reads",
		plugin_source.contains("_editor_dock.name = \"StoryFlow\"") and note.contains(" in the StoryFlow dock."))


## C4: Clean Up Leftovers pairs each leftover script with the one current script it shares a node id
## other than the start's "0" with, as a moved script keeps its node ids. One sharing only "0" and one
## sharing node ids with two current scripts pair with none. A sync never pairs: it reads the text of
## the files it counts, to tell scripts from other JSON, and never a current script, and records no
## alias for them. The stand-in read is put back after, however the checks end.
func _test_leftover_scripts_pair_by_node_ids() -> void:
	var real_read: Callable = ReconcileScript.read_text
	_check_the_pairs(real_read)
	ReconcileScript.read_text = real_read


func _check_the_pairs(real_read: Callable) -> void:
	var build := _temp("c4/build")
	var out := _temp("c4/out")
	_export_nodes(build, {"scripts/main.json": [MAIN_ID, ["n_main"]], "act1/intro.json": [INTRO_ID, ["n_intro_1", "n_intro_2"]],
		"act2/side.json": [ID_A, ["n_side"]]})
	_reconciled_sync(build, out)
	var bodies := {
		"scripts/intro.json": _nodes(["n_intro_2", "n_gone"]),
		"scripts/start_only.json": _nodes([]),
		"scripts/both.json": _nodes(["n_main", "n_side"]),
	}
	for path in bodies:
		_write_text(out.path_join(path), JSON.stringify({"nodes": bodies[path], "connections": []}, "\t"))

	var reads: Array = []
	ReconcileScript.read_text = func(path: String):
		reads.append(path)
		return real_read.call(path)
	var report := _reconciled_sync(build, out)
	ReconcileScript.read_text = real_read
	_check("C4 [setup] a sync counts the three (got %s)" % report.get("leftovers"), report.get("leftovers") == 3)
	_check("C4 a sync reads the text of what it counts and never a current script, so it never pairs (read %s)" % [reads],
		_sorted(reads) == _sorted(bodies.keys().map(func(path): return out.path_join(path))))
	_check("C4 and records no alias for them (got %s)" % [_read_meta(out).get("script_aliases")],
		_read_meta(out).get("script_aliases") == {})
	_check("C4 and leaves them where they are", bodies.keys().all(func(path): return FileAccess.file_exists(out.path_join(path))))

	var pairs := {}
	for leftover in ReconcileScript.preview_leftovers(out):
		pairs[leftover["path"]] = leftover["paired_with"]
	_check("C4 a script sharing a node id with one current script pairs with it (got %s)" % pairs.get("scripts/intro.json"),
		pairs.get("scripts/intro.json") == "act1/intro")
	_check("C4 one sharing only the start's 0 pairs with none (got %s)" % pairs.get("scripts/start_only.json"),
		pairs.get("scripts/start_only.json") == "")
	_check("C4 one sharing node ids with two current scripts pairs with none (got %s)" % pairs.get("scripts/both.json"),
		pairs.get("scripts/both.json") == "")


## C5: the clean up takes each chosen leftover the way a sync removes a file it owns: to the trash with
## its .import, a copy the project names kept and listed with what uses it, one the trash refuses kept
## and listed, a script never looked for, the folders it emptied pruned and never the output root. A
## removed script that pairs with a current one gets an alias from its old path to its pair's, an
## alias that led to its old path follows it there, and a kept one gets none. What is no longer a
## leftover is left as it is.
func _test_clean_up_removes_the_chosen_leftovers() -> void:
	var folder := _inside("c5")
	var build := folder.path_join("build")
	var out := folder.path_join("out")
	_export_nodes(build, {"scripts/main.json": [MAIN_ID, ["n_main"]], "act1/intro.json": [INTRO_ID, ["n_intro"]],
		"act2/side.json": [ID_A, ["n_side"]]}, ["images/bg.png"])
	_reconciled_sync(build, out)
	var intro := out.path_join("scripts/intro.json")
	var side := out.path_join("scripts/side.json")
	var notes := out.path_join("scripts/notes.json")
	var deep := out.path_join("act1/old/deep.json")
	var old := out.path_join("images/old.png")
	var used := out.path_join("images/used.png")
	_write_text(intro, JSON.stringify({"nodes": _nodes(["n_intro"]), "connections": []}))
	_write_text(side, JSON.stringify({"nodes": _nodes(["n_side"]), "connections": []}))
	_write_text(notes, JSON.stringify(_script_json("")))
	_write_text(deep, JSON.stringify(_script_json("")))
	_write_png(old, Color(0.5, 0.5, 0.5))
	_write_png(used, Color(0.6, 0.5, 0.5))
	_write_text(old + ".import", "[remap]\n")
	var level := folder.path_join("levels/level.tscn")
	_write_text(level, "[gd_scene load_steps=3 format=3]\n\n"
		+ "[ext_resource type=\"Texture2D\" path=\"%s\" id=\"1_used\"]\n" % used
		+ "[ext_resource type=\"JSON\" path=\"%s\" id=\"2_notes\"]\n\n" % notes
		+ "[node name=\"Level\" type=\"Node2D\"]\n")
	# An alias to intro's old path, as a hand edit can leave one
	var meta := _read_meta(out)
	meta["script_aliases"] = {"scripts/older": "scripts/intro"}
	_write_text(out.path_join(META_NAME), JSON.stringify(meta, "\t"))
	var owned_before := _owned_files(out)

	var chosen := ReconcileScript.find_leftovers(out)
	_check("C5 [setup] six leftovers (got %s)" % [_files_of(chosen)], chosen.size() == 6)
	_trashed.clear()
	_trash_refuses = [_global(side)]
	var report: Dictionary = ReconcileScript.new().clean_up_leftovers(chosen, out)
	_trash_refuses = []
	_check("C5 each goes to the trash with its .import when it has one, the one the trash refuses included (got %s)" % [_trashed],
		_sorted(_trashed) == _sorted([intro, side, notes, deep, old, old + ".import"].map(_global)))
	_check("C5 they are gone, but the one the trash refused",
		[intro, notes, deep, old, old + ".import"].all(func(file): return not FileAccess.file_exists(file)) and FileAccess.file_exists(side))
	_check("C5 the copy a scene names stays", FileAccess.file_exists(used))
	_check("C5 a script needs no such check: the one a scene names goes", not FileAccess.file_exists(notes))
	var removed: Array = report.get("removed", [])
	_check("C5 the report lists each removal as left behind by an earlier sync (got %s)" % [removed], removed.size() == 4
		and [intro, notes, deep, old].all(func(file): return removed.any(func(line): return line.contains(file) and line.contains("an earlier sync left it behind"))))
	var kept: Array = report.get("kept", [])
	_check("C5 and what it kept, with why (got %s)" % [kept], kept.size() == 2
		and kept.any(func(line): return line.contains(used) and line.contains(level))
		and kept.any(func(line): return line.contains(side) and line.contains("trash")))
	var aliases = _read_meta(out).get("script_aliases")
	_check("C5 the removed paired script leads to its pair, the alias that led to it follows, the kept one gets none (got %s)" % [aliases],
		aliases == {"scripts/older": "act1/intro", "scripts/intro": "act1/intro"})
	_check("C5 the report lists both aliases (got %s)" % [report.get("aliased")], report.get("aliased", []).size() == 2)
	_check("C5 a folder it emptied is pruned", not DirAccess.dir_exists_absolute(out.path_join("act1/old")))
	_check("C5 one still holding a file stays, and so does the output root",
		DirAccess.dir_exists_absolute(out.path_join("act1")) and DirAccess.dir_exists_absolute(out))
	_check("C5 the record is as it was", _owned_files(out) == owned_before)
	var left := ReconcileScript.find_leftovers(out)
	_check("C5 what it kept is still a leftover (got %s)" % [_files_of(left)], _files_of(left) == [side, used])

	# What is no longer a leftover, or never was one, is left as it is: a current script, a copy the
	# record holds, a file gone since, a script of another sync's output folder inside this one
	var inner := out.path_join("chapter2/scripts/x.json")
	_write_text(out.path_join("chapter2/project.json"), "{}")
	_write_text(inner, JSON.stringify(_script_json("")))
	_trashed.clear()
	report = ReconcileScript.new().clean_up_leftovers([
		{"kind": SCRIPT, "file": out.path_join("scripts/main.json")},
		{"kind": MEDIA, "file": out.path_join("images/bg.png")},
		{"kind": SCRIPT, "file": intro},
		{"kind": SCRIPT, "file": inner},
	], out)
	_check("C5 nothing that is no longer a leftover goes (got %s)" % [_trashed], _trashed.is_empty() and FileAccess.file_exists(inner))
	_check("C5 and the report says nothing (got %s)" % [report], _says_nothing(report))

	# The alias rules on their own: a path a current script has never leads elsewhere, and no alias
	# leads to its own path
	var swapped := {"act1/intro": "scripts/intro"}
	ReconcileScript._alias_to(swapped, "scripts/intro", "act1/intro", {"act1/intro": true})
	_check("C5 an alias that would lead to its own path goes (got %s)" % [swapped], swapped == {"scripts/intro": "act1/intro"})
	var real := {}
	ReconcileScript._alias_to(real, "act1/intro", "scripts/other", {"act1/intro": true})
	_check("C5 a path a current script has never leads elsewhere (got %s)" % [real], real.is_empty())


## C5: a file that could name a copy and can't be read keeps every leftover copy, as it keeps a sync's
## own: the preview says what uses one can't be told, naming that file, and the clean up keeps the
## copy and lists it. Scripts still go. The stand-in read is put back after, however the checks end.
func _test_clean_up_keeps_copies_it_cant_check() -> void:
	var real_read: Callable = ReconcileScript.read_text
	_check_copies_it_cant_check(real_read)
	ReconcileScript.read_text = real_read


func _check_copies_it_cant_check(real_read: Callable) -> void:
	var out: String = _with_leftovers("c5u")[1]
	var old := out.path_join("images/old.png")
	var broken := _inside("c5u").path_join("levels/broken.tscn")
	_write_text(broken, "[gd_scene format=3]\n")
	ReconcileScript.read_text = func(path: String): return null if path == broken else real_read.call(path)
	var previewed := {}
	for leftover in ReconcileScript.preview_leftovers(out):
		previewed[leftover["path"]] = leftover
	_check("C5 the preview tells what uses a copy can't be told, naming what it could not read (got %s)" % [previewed.get("images/old.png")],
		previewed.has("images/old.png") and previewed["images/old.png"]["unreadable"] == broken)
	_check("C5 and the dock shows it so (got %s)" % (DockScript._used_by_text(previewed["images/old.png"]) if previewed.has("images/old.png") else ""),
		previewed.has("images/old.png") and DockScript._used_by_text(previewed["images/old.png"]) == "Can't tell: %s can't be read" % broken)
	_trashed.clear()
	var report: Dictionary = ReconcileScript.new().clean_up_leftovers(ReconcileScript.find_leftovers(out), out)
	_check("C5 the clean up keeps the copy, and the scripts go (got %s)" % [_trashed], FileAccess.file_exists(old)
		and _sorted(_trashed) == _sorted([out.path_join("act1/old/notes.json"), out.path_join("scripts/intro.json")].map(_global)))
	_check("C5 and lists the copy, naming what it could not read (got %s)" % [report.get("kept")],
		report.get("kept", []).size() == 1 and report["kept"][0].contains(old) and report["kept"][0].contains(broken))


## C6: leftovers the user leaves unticked stay, and the record leaves them alone: neither a sync's
## count nor the command offers them again. The list stays through syncs that reconcile nothing, and
## lets go of a file once the record owns it again or it is gone.
func _test_leftovers_left_alone() -> void:
	var made := _with_leftovers("c6")
	var build: String = made[0]
	var out: String = made[1]
	var notes := out.path_join("act1/old/notes.json")
	var intro := out.path_join("scripts/intro.json")
	var old := out.path_join("images/old.png")
	var leftovers := ReconcileScript.find_leftovers(out)
	_trashed.clear()
	ReconcileScript.new().clean_up_leftovers(leftovers.filter(func(leftover): return leftover["file"] == old), out)
	ReconcileScript.leave_leftovers_alone(leftovers.filter(func(leftover): return leftover["file"] != old), out)
	_check("C6 only the ticked one goes (got %s)" % [_trashed], _trashed == [_global(old)])
	_check("C6 the unticked ones stay", FileAccess.file_exists(notes) and FileAccess.file_exists(intro))
	_check("C6 the record leaves them alone (got %s)" % [_read_meta(out).get("ignored_leftovers")],
		_sorted(_read_meta(out).get("ignored_leftovers")) == _sorted([notes, intro]))
	_check("C6 the command no longer lists them", ReconcileScript.find_leftovers(out).is_empty())
	var report := _reconciled_sync(build, out)
	_check("C6 the next sync counts none (got %s)" % report.get("leftovers"), report.get("leftovers") == 0)
	_check("C6 and keeps the list with the record (got %s)" % [_read_meta(out).get("ignored_leftovers")],
		_sorted(_read_meta(out).get("ignored_leftovers")) == _sorted([notes, intro]))

	# Syncs that reconcile nothing keep it: an import with errors, then a build older than the last
	_export_nodes(build, _current_story(), ["images/bg.png", "art/other.png"])
	DirAccess.make_dir_recursive_absolute(out.path_join("images/other.png"))
	var failing := ImporterScript.new()
	var failing_project = failing.import_project(build, out)
	_check("C6 [setup] the import has an error (got %d)" % failing.get_error_count(), failing.get_error_count() == 1)
	ReconcileScript.new().after_import(failing, failing_project, build, out)
	_check("C6 an import with errors keeps the list (got %s)" % [_read_meta(out).get("ignored_leftovers")],
		_sorted(_read_meta(out).get("ignored_leftovers")) == _sorted([notes, intro]))
	DirAccess.remove_absolute(out.path_join("images/other.png"))
	var older := {"metadata": {"title": "ReconcileTest", "created": "2026-01-01T00:00:00.000Z", "modified": "2026-01-01T00:00:00.000Z"}}
	_export_nodes(build, _current_story(), ["images/bg.png"], true, older)
	report = _reconciled_sync(build, out)
	_check("C6 [setup] the older build reconciles nothing", str(report.get("not_reconciled")).contains("older"))
	_check("C6 an older build keeps the list (got %s)" % [_read_meta(out).get("ignored_leftovers")],
		_sorted(_read_meta(out).get("ignored_leftovers")) == _sorted([notes, intro]))

	# StoryFlow Editor puts a script at notes' path: the record owns that file again
	var story := _current_story()
	story["act1/old/notes.json"] = [ID_B, ["n_notes"]]
	_export_nodes(build, story, ["images/bg.png"])
	_reconciled_sync(build, out)
	_check("C6 the list lets go of a file the record owns again (got %s)" % [_read_meta(out).get("ignored_leftovers")],
		_read_meta(out).get("ignored_leftovers") == [intro])
	DirAccess.remove_absolute(intro)
	_reconciled_sync(build, out)
	_check("C6 and of a file that is gone (got %s)" % [_read_meta(out).get("ignored_leftovers")],
		not _read_meta(out).has("ignored_leftovers"))


## C6: a build of another project switches the folder. What the previous project's record held stays
## where it is and is left alone, so neither the new project's count nor its command offers it. Back
## to the first project, its files are its own again and the other's are left alone instead.
func _test_a_switch_leaves_the_other_projects_files_alone() -> void:
	var build := _temp("c6s/build")
	var out := _temp("c6s/out")
	var project_a := {"a/one.json": [ID_A, ["n_one"]]}
	var project_b := {"b/two.json": [ID_B, ["n_two"]]}
	_export_nodes(build, project_a, ["images/a.png"])
	_reconciled_sync(build, out)
	var files_of_a := _sorted(_owned_files(out).map(func(entry): return entry["file"]))
	_check("C6 [setup] the first project records its script and its image (got %s)" % [files_of_a], files_of_a.size() == 2)

	_export_nodes(build, project_b, ["images/b.png"], true, {"projectId": OTHER_PROJECT_ID})
	var report := _reconciled_sync(build, out)
	_check("C6 [setup] the folder switched projects", str(report.get("not_reconciled")).contains("switched"))
	_check("C6 the first project's files stay", files_of_a.all(func(file): return FileAccess.file_exists(file)))
	_check("C6 and are left alone (got %s)" % [_read_meta(out).get("ignored_leftovers")],
		_sorted(_read_meta(out).get("ignored_leftovers", [])) == files_of_a)
	report = _reconciled_sync(build, out)
	_check("C6 [setup] the other project's next sync reconciles (got %s)" % report.get("not_reconciled"), report.get("not_reconciled") == "")
	_check("C6 it counts none of the first project's files (got %s)" % report.get("leftovers"), report.get("leftovers") == 0)
	_check("C6 and the command lists none of them", ReconcileScript.find_leftovers(out).is_empty())

	var files_of_b := _sorted(_owned_files(out).map(func(entry): return entry["file"]))
	_export_nodes(build, project_a, ["images/a.png"])
	_reconciled_sync(build, out)
	_check("C6 back to the first project, its files are its own again and the other's are left alone (got %s)" % [_read_meta(out).get("ignored_leftovers")],
		_sorted(_read_meta(out).get("ignored_leftovers", [])) == files_of_b)
	report = _reconciled_sync(build, out)
	_check("C6 its next sync counts none of the other's files (got %s)" % report.get("leftovers"), report.get("leftovers") == 0)


## C7: the dock's Clean Up Leftovers previews each leftover, ticked, with its path, kind, what uses it
## and its pair, and removes nothing until the preview is confirmed; then it acts on the ticked ones
## alone, leaves the unticked ones alone and shows what it did. While a game runs from the editor or
## files are imported it waits and says why, at the press and at the confirm. The real dock is driven.
func _test_the_dock_previews_before_it_removes() -> void:
	_with_dock(_check_the_clean_up_preview.bind(_with_leftovers("c7")[1]))


func _check_the_clean_up_preview(dock, out: String) -> void:
	var notes := out.path_join("act1/old/notes.json")
	var intro := out.path_join("scripts/intro.json")
	var old := out.path_join("images/old.png")
	var meta_before := _read_text(out.path_join(META_NAME))
	dock._output_path_edit.text = out
	var waiting := "A game is running from the editor. Stop it, then press Clean Up Leftovers... again."
	dock._busy_reason = func(): return waiting
	_trashed.clear()
	dock._on_clean_up_pressed()
	_check("C7 while a game runs it says why (got %s)" % dock._report_label.text, dock._report_label.text == waiting)
	_check("C7 and shows no preview", not dock._leftovers_dialog.visible)

	dock._busy_reason = func(): return ""
	dock._on_clean_up_pressed()
	_check("C7 the preview shows", dock._leftovers_dialog.visible)
	var rows := _preview_rows(dock)
	_check("C7 it lists each leftover ticked, with its kind, what uses it and its pair (got %s)" % [rows], rows == [
		[true, notes, "Script", "Not checked: scripts are found by path", "None"],
		[true, intro, "Script", "Not checked: scripts are found by path", "act1/intro"],
		[true, old, "Media", "Nothing", "None"],
	])
	_check("C7 nothing goes before the confirm",
		_trashed.is_empty() and [notes, intro, old].all(func(file): return FileAccess.file_exists(file)))
	_check("C7 and the metadata is as it was", _read_text(out.path_join(META_NAME)) == meta_before)
	dock._leftovers_dialog.hide()
	_check("C7 closing the preview removes nothing",
		_trashed.is_empty() and _read_text(out.path_join(META_NAME)) == meta_before)

	dock._on_clean_up_pressed()
	_tick(dock, notes, false)
	dock._busy_reason = func(): return waiting
	dock._on_leftovers_confirmed()
	_check("C7 the confirm waits too while a game runs (got %s)" % [_trashed], _trashed.is_empty() and dock._report_label.text == waiting)
	dock._busy_reason = func(): return ""
	dock._on_leftovers_confirmed()
	_check("C7 the confirm takes the ticked ones to the trash (got %s)" % [_trashed], _sorted(_trashed) == _sorted([intro, old].map(_global)))
	_check("C7 the unticked one stays, left alone (got %s)" % [_read_meta(out).get("ignored_leftovers")],
		FileAccess.file_exists(notes) and _read_meta(out).get("ignored_leftovers") == [notes])
	_check("C7 the paired script's old path leads to its pair (got %s)" % [_read_meta(out).get("script_aliases")],
		_read_meta(out).get("script_aliases") == {"scripts/intro": "act1/intro"})
	var shown: String = dock._report_label.text
	_check("C7 the dock shows what it did (got %s)" % shown, shown.contains(intro) and shown.contains(old)
		and shown.contains("Left 1 file alone, and syncs no longer count it."))

	dock._on_clean_up_pressed()
	_check("C7 with nothing left it says so (got %s)" % dock._report_label.text,
		dock._report_label.text == "Clean Up Leftovers found nothing to clean up in %s." % out)


## C8: when the record can't be written, the dock says so after the clean up: the removed scripts'
## old paths find nothing, and it does not claim to have left the unticked files alone. The real
## dock is driven.
func _test_a_record_that_cant_be_written_is_reported() -> void:
	_with_dock(_check_a_record_that_cant_be_written.bind(_with_leftovers("c8")[1]))


func _check_a_record_that_cant_be_written(dock, out: String) -> void:
	var intro := out.path_join("scripts/intro.json")
	var meta_before := _read_text(out.path_join(META_NAME))
	dock._output_path_edit.text = out
	dock._on_clean_up_pressed()
	_tick(dock, out.path_join("act1/old/notes.json"), false)
	_tick(dock, out.path_join("images/old.png"), false)
	# A folder where the record's new copy is staged, so it can't be written
	var staging := out.path_join(META_NAME + ".tmp")
	DirAccess.make_dir_recursive_absolute(staging)
	_trashed.clear()
	dock._on_leftovers_confirmed()
	DirAccess.remove_absolute(staging)
	_check("C8 [setup] the ticked script goes (got %s)" % [_trashed], _trashed == [_global(intro)])
	_check("C8 [setup] the record is as it was", _read_text(out.path_join(META_NAME)) == meta_before)
	var shown: String = dock._report_label.text
	_check("C8 the dock says the removed script's old path finds nothing (got %s)" % shown,
		shown.contains("Could not write %s, so the old paths of the removed scripts find nothing." % out.path_join(META_NAME)))
	_check("C8 and that syncs still count the files left unticked",
		shown.contains("so syncs still count the files left unticked.") and not shown.contains("Left 2 files alone"))


## C9: a build from an older StoryFlow Editor lists no contents, so after its sync nothing tells the
## output folder's files from leftovers. Clean Up Leftovers says so and asks for one sync from a newer
## StoryFlow Editor first, and says why too when the contents list is there but can't be read. It
## shows no preview either way. The real dock is driven.
func _test_an_older_sync_asks_for_a_newer_one() -> void:
	var made := _with_leftovers("c9")
	_export_nodes(made[0], _current_story(), ["images/bg.png"], false)
	_reconciled_sync(made[0], made[1])
	_with_dock(_check_an_older_sync_asks_for_a_newer_one.bind(made[1]))


func _check_an_older_sync_asks_for_a_newer_one(dock, out: String) -> void:
	dock._output_path_edit.text = out
	dock._on_clean_up_pressed()
	_check("C9 after a sync from an older StoryFlow Editor it says so and asks for a newer one (got %s)" % dock._report_label.text,
		dock._report_label.text == "The last sync to %s came from an older StoryFlow Editor, so its files can't be told from leftovers. Sync once from a newer StoryFlow Editor, then press Clean Up Leftovers... again." % out)
	_check("C9 and shows no preview", not dock._leftovers_dialog.visible)

	var project_file := out.path_join("project.json")
	var project_json: Dictionary = JSON.parse_string(_read_text(project_file))
	project_json["contents"] = {"scripts": "none"}
	_write_text(project_file, JSON.stringify(project_json, "\t"))
	dock._on_clean_up_pressed()
	_check("C9 a contents list that can't be read is said too (got %s)" % dock._report_label.text,
		dock._report_label.text == "The contents list the last sync to %s published can't be read (it is not an object with a scripts list and a media list), so its files can't be told from leftovers. Sync again from StoryFlow Editor, then press Clean Up Leftovers... again." % out)
	_check("C9 and shows no preview either", not dock._leftovers_dialog.visible)


## C10: with the output folder set to res:// itself, the whole project is in it. Only StoryFlow
## scripts are leftovers there: res://addons is never searched, so an add-on's file is never one even
## shaped like a script, the user's own JSON never is one, and no media is, not even an image under
## res://images that nothing names, while a real leftover script is. This writes project.json and the
## metadata at res://, so it runs only when res:// holds neither, and removes everything it wrote
## after, however the checks end, res://images too when it made that folder.
func _test_an_output_at_the_project_root_offers_only_scripts() -> void:
	var root_files := ["res://project.json", "res://" + META_NAME]
	if root_files.any(func(file): return FileAccess.file_exists(file)):
		_check("C10 [setup] res:// holds no project.json or metadata of its own to put at risk", false)
		return
	var stamp := _inside_root.get_file().trim_prefix("_live_sync_reconcile_tmp_")
	var mine := "res://_sf_leftovers_test_%s" % stamp
	var add_on := "res://addons/_sf_leftovers_test_%s" % stamp
	var art := "res://images/_sf_leftovers_test_%s.png" % stamp
	var had_images := DirAccess.dir_exists_absolute(_global("res://images"))
	_check_an_output_at_the_project_root(mine, add_on, art)
	for file in root_files:
		DirAccess.remove_absolute(_global(file))
	_rm_rf(_global(mine))
	_rm_rf(_global(add_on))
	DirAccess.remove_absolute(_global(art))
	if not had_images:
		DirAccess.remove_absolute(_global("res://images"))
	_check("C10 everything it wrote at res:// is gone", not root_files.any(func(file): return FileAccess.file_exists(file))
		and not DirAccess.dir_exists_absolute(_global(mine)) and not DirAccess.dir_exists_absolute(_global(add_on))
		and not FileAccess.file_exists(art) and DirAccess.dir_exists_absolute(_global("res://images")) == had_images)


func _check_an_output_at_the_project_root(mine: String, add_on: String, art: String) -> void:
	var current := mine.path_join("current.json")
	var leftover := mine.path_join("old.json")
	var users_own := mine.path_join("settings.json")
	var add_on_file := add_on.path_join("data.json")
	_write_text(current, JSON.stringify(_script_json(MAIN_ID)))
	_write_text(leftover, JSON.stringify(_script_json("")))
	_write_text(users_own, JSON.stringify({"volume": 3}))
	_write_text(add_on_file, JSON.stringify(_script_json("")))
	_write_png(art, Color(0.7, 0.2, 0.2))
	_write_text("res://project.json", JSON.stringify({"projectId": PROJECT_ID,
		"contents": {"scripts": [{"path": current.trim_prefix("res://"), "id": MAIN_ID}], "media": []}}))
	_write_text("res://" + META_NAME, JSON.stringify({"script_paths": [current.trim_prefix("res://").trim_suffix(".json")]}))
	var found := _files_of(ReconcileScript.find_leftovers("res://"))
	_check("C10 a real leftover script is one (got %s)" % [found], found.has(leftover))
	_check("C10 the current script is not", not found.has(current))
	_check("C10 the user's own JSON never is", not found.has(users_own))
	_check("C10 nor an add-on's file, even one shaped like a script: res://addons is never searched", not found.has(add_on_file))
	_check("C10 nor anything in .godot", not found.any(func(file): return file.begins_with("res://.godot")))
	_check("C10 nor an image under res://images that nothing names: res:// is no dedicated output folder", not found.has(art))

	# An output folder inside res://addons, as a sync set to one would leave it: nothing there is
	# searched either
	var synced := add_on.path_join("synced")
	_write_text(synced.path_join("project.json"), JSON.stringify({"projectId": PROJECT_ID, "contents": {"scripts": [], "media": []}}))
	_write_text(synced.path_join(META_NAME), JSON.stringify({"script_paths": []}))
	_write_text(synced.path_join("old.json"), JSON.stringify(_script_json("")))
	var inside := _files_of(ReconcileScript.find_leftovers(synced))
	_check("C10 an output folder inside res://addons has no leftovers at all (got %s)" % [inside], inside.is_empty())


## C11: media are leftovers only in a dedicated output folder. One that holds StoryFlow Editor's
## project, its .storyflow file beside its content folder, or that is that project's own folder, can
## keep the user's own art in its images, audio and media folders: none of it is a leftover, and the
## sync counts the scripts alone. Nothing of the project, its content folder or its build is a
## leftover either. A dedicated output folder still offers its leftover copy, and one holding res://
## holds the whole project, as res:// itself does (C10).
func _test_media_only_from_a_dedicated_output() -> void:
	var dedicated: Array = _with_leftovers("c11/dedicated")
	var offered := _files_of(ReconcileScript.find_leftovers(dedicated[1]))
	_check("C11 a dedicated output folder still offers its leftover copy (got %s)" % [offered],
		offered.has(dedicated[1].path_join("images/old.png")))

	# StoryFlow Editor's project inside the output folder, its content folder with it
	var holding: Array = _with_leftovers("c11/holding")
	var out: String = holding[1]
	_write_text(out.path_join("sf/game.storyflow"), "{}")
	for relative in ["sf/dialogue-tags.json", "sf/content/data/z.json", "sf/build/scripts/main.json"]:
		_write_text(out.path_join(relative), JSON.stringify(_script_json("")))
	_write_png(out.path_join("sf/content/images/hero.png"), Color(0.3, 0.6, 0.3))
	var found := _files_of(ReconcileScript.find_leftovers(out))
	_check("C11 an output folder holding StoryFlow Editor's project offers its leftover scripts, no media and nothing of the project (got %s)" % [found],
		found == [out.path_join("act1/old/notes.json"), out.path_join("scripts/intro.json")])
	var report := _reconciled_sync(holding[0], out)
	_check("C11 and its sync counts the scripts alone (got %s)" % report.get("leftovers"), report.get("leftovers") == 2)

	# The output folder being StoryFlow Editor's project folder itself
	out = _with_leftovers("c11/own")[1]
	_write_text(out.path_join("game.storyflow"), "{}")
	_write_text(out.path_join("content/data/z.json"), JSON.stringify(_script_json("")))
	found = _files_of(ReconcileScript.find_leftovers(out))
	_check("C11 an output folder that is StoryFlow Editor's project offers no media and nothing of its content folder (got %s)" % [found],
		found == [out.path_join("act1/old/notes.json"), out.path_join("scripts/intro.json")])

	# One holding res://, the whole Godot project
	var above := _global("res://").trim_suffix("/").get_base_dir()
	_check("C11 an output folder holding res:// holds the project, as res:// itself does, and a dedicated one does not",
		ReconcileScript._holds_the_project(above) and ReconcileScript._holds_the_project("res://")
		and not ReconcileScript._holds_the_project(dedicated[1]) and not ReconcileScript._holds_the_project("res://storyflow"))


# =============================================================================
# Old paths at runtime
# =============================================================================

## A1: intro moves to act1 in StoryFlow Editor. A component that still names its old path, as a scene
## saved before the move does, starts the moved script. The manager reads the aliases from the
## metadata the sync wrote, as a launched game does. The run warns once naming both paths, and again
## once each time the manager loads the project.
func _test_old_script_path_starts_the_moved_script() -> void:
	var build := _temp("a1/build")
	var out := _temp("a1/out")
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")], "scripts/intro.json": [INTRO_ID, _line("intro")]})
	_reconciled_sync(build, out)
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")], "act1/intro.json": [INTRO_ID, _line("intro")]})
	_reconciled_sync(build, out)
	_check("A1 [setup] the sync left an alias from intro's old path (got %s)" % [_read_meta(out).get("script_aliases")],
		_read_meta(out).get("script_aliases") == {"scripts/intro": "act1/intro"})

	var manager = _launch(out)
	var project = manager.get_project()
	_check("A1 the manager reads the aliases from the metadata (got %s)" % [project.get("script_aliases") if project else null],
		project != null and project.get("script_aliases") == {"scripts/intro": "act1/intro"}
		and project.get("character_aliases") == {})
	_check("A1 no script is at intro's old path", project != null and not project.scripts.has("scripts/intro"))

	var tags := []
	var errors := []
	var component = _component(tags, errors)
	component.script_path = "scripts/intro"
	component.start_dialogue()
	_check("A1 the old path starts the moved script (got %s)" % [tags], tags == ["intro"])
	_check("A1 with a warning naming both paths (got %s)" % [_warned(project)], _warned(project) == {"Script scripts/intro": INTRO_MOVED})
	component.stop_dialogue()

	# The same old path from another component and from the manager, then the first component again
	var other = _component(tags, errors)
	other.start_dialogue_with_script("scripts/intro")
	other.stop_dialogue()
	_check("A1 the manager finds the moved script by the old path too", project != null and project.scripts.has("act1/intro")
		and manager.get_storyflow_script("scripts/intro") == project.scripts["act1/intro"])
	component.start_dialogue()
	component.stop_dialogue()
	_check("A1 each start runs the moved script (got %s)" % [tags], tags == ["intro", "intro", "intro"])
	_check("A1 one warning a run, not one a lookup or a component (got %d)" % _warnings_given(project), _warnings_given(project) == 1)
	_check("A1 and no error (got %s)" % [errors], errors.is_empty())

	# An old path is matched as a script's own path is: without .json, case included
	_check("A1 the old path with .json finds nothing, as a current path with .json finds nothing",
		project != null and project.get_storyflow_script("scripts/intro.json") == null)
	_check("A1 nor does it in other capitals", project != null and project.get_storyflow_script("Scripts/Intro") == null)
	_check("A1 and those misses warn of nothing (got %d)" % _warnings_given(project), _warnings_given(project) == 1)
	_check("A1 the scripts listed are only the current ones (got %s)" % [manager.get_all_script_paths()],
		_sorted(Array(manager.get_all_script_paths())) == ["act1/intro", "scripts/main"])

	# The next run, which loads the project again, and a manager given the same project again
	manager._auto_load_project(out.path_join(META_NAME))
	var reloaded = manager.get_project()
	component.start_dialogue()
	component.stop_dialogue()
	_check("A1 the next run starts the moved script by its old path (got %s)" % [tags], tags.size() == 4 and tags[3] == "intro")
	_check("A1 and warns again, once (got %s)" % [_warned(reloaded)], reloaded != project
		and _warned(reloaded) == {"Script scripts/intro": INTRO_MOVED} and _warnings_given(reloaded) == 1)
	manager.set_project(reloaded)
	_check("A1 setting the project again starts over (got %d)" % _warnings_given(reloaded),
		_warnings_given(reloaded) == 0 and _warned(reloaded).is_empty())
	component.start_dialogue()
	component.stop_dialogue()
	_check("A1 so the old path warns once more (got %d)" % _warnings_given(reloaded), _warnings_given(reloaded) == 1)
	_check("A1 still with no error (got %s)" % [errors], errors.is_empty())
	_end_game([component, other, manager])


## A2: StoryFlow Editor rewrites the Run Script that calls a moved script, as main's is here, but a
## Run Script can still name the old path, as legacy's does. Both reach the moved script, the old path
## with one warning.
func _test_run_script_into_a_moved_script() -> void:
	var build := _temp("a2/build")
	var out := _temp("a2/out")
	_export_story(build, {"scripts/main.json": [MAIN_ID, _call("scripts/intro.json")], "scripts/intro.json": [INTRO_ID, _line("intro")]})
	_reconciled_sync(build, out)
	_export_story(build, {"scripts/main.json": [MAIN_ID, _call("act1/intro.json")], "act1/intro.json": [INTRO_ID, _line("intro")],
		"scripts/legacy.json": [ID_C, _call("scripts/intro.json")]})
	_reconciled_sync(build, out)
	_check("A2 [setup] the sync left an alias from intro's old path (got %s)" % [_read_meta(out).get("script_aliases")],
		_read_meta(out).get("script_aliases") == {"scripts/intro": "act1/intro"})

	var manager = _launch(out)
	var project = manager.get_project()
	var tags := []
	var errors := []
	var component = _component(tags, errors)
	component.start_dialogue_with_script("scripts/main")
	_check("A2 main's Run Script reaches the moved script (got %s)" % [tags], tags == ["intro"])
	_check("A2 by its new path, with no warning (got %d)" % _warnings_given(project), _warnings_given(project) == 0)
	component.stop_dialogue()

	component.start_dialogue_with_script("scripts/legacy")
	_check("A2 a Run Script naming the old path reaches it too (got %s)" % [tags], tags == ["intro", "intro"])
	_check("A2 the script running is the moved one", project != null and project.scripts.has("act1/intro")
		and component._context.current_script == project.scripts["act1/intro"])
	_check("A2 with one warning naming both paths (got %s)" % [_warned(project)],
		_warned(project) == {"Script scripts/intro": INTRO_MOVED} and _warnings_given(project) == 1)
	component.stop_dialogue()
	_check("A2 and no error (got %s)" % [errors], errors.is_empty())
	_end_game([component, manager])


## A3: the hero moves to a folder in StoryFlow Editor. Its old path finds it through the component's
## reads and writes, the manager's lookup and the project's, during a dialogue too, spelled any way the
## lookup itself takes, with one warning a run naming both keys.
func _test_old_character_path_finds_the_moved_character() -> void:
	var build := _temp("a3/build")
	var out := _temp("a3/out")
	var main := {"scripts/main.json": [MAIN_ID, _line("main")]}
	_export_story(build, main, {HERO: [OLD_HERO, 7]})
	_reconciled_sync(build, out)
	_export_story(build, main, {HERO: [NEW_HERO, 7]})
	_reconciled_sync(build, out)
	_check("A3 [setup] the sync left an alias from the hero's old key (got %s)" % [_read_meta(out).get("character_aliases")],
		_read_meta(out).get("character_aliases") == {OLD_HERO: NEW_HERO})

	var manager = _launch(out)
	var project = manager.get_project()
	_check("A3 the manager reads the character aliases from the metadata (got %s)" % [project.get("character_aliases") if project else null],
		project != null and project.get("character_aliases") == {OLD_HERO: NEW_HERO})
	var component = _component([], [])
	# Spelled as a game names it, with forward slashes: the old path goes through the lookup's own normalizing
	_check("A3 the old path reads the moved character (got %d)" % _coins_of(component, "characters/hero.sfc"),
		_coins_of(component, "characters/hero.sfc") == 7)
	_check("A3 with a warning naming both keys (got %s)" % [_warned(project)], _warned(project) == {"Character " + OLD_HERO: HERO_MOVED})
	component.set_character_variable("Characters\\Hero.sfc", "Coins", VariantScript.from_int(9))
	_check("A3 and writes it, spelled any way the lookup takes (got %d)" % _coins_of(component, NEW_HERO), _coins_of(component, NEW_HERO) == 9)
	var live = manager.get_runtime_characters().get(NEW_HERO)
	_check("A3 the component gives the moved character's live record", live != null and component.get_character("characters/hero.sfc") == live)
	_check("A3 so does the manager", live != null and manager.get_runtime_character(OLD_HERO) == live)
	_check("A3 and the project gives the moved character for the old path", project != null and project.characters.has(NEW_HERO)
		and project.find_character("characters/hero.sfc") == project.characters[NEW_HERO])

	component.start_dialogue_with_script("scripts/main")
	_check("A3 a dialogue is running", component.is_dialogue_active())
	_check("A3 the old path reads the moved character during it (got %d)" % _coins_of(component, OLD_HERO), _coins_of(component, OLD_HERO) == 9)
	component.stop_dialogue()
	_check("A3 one warning a run, not one a lookup (got %d)" % _warnings_given(project), _warnings_given(project) == 1)
	manager.set_project(project)
	_check("A3 loading the project again starts over", _warnings_given(project) == 0)
	_coins_of(component, OLD_HERO)
	_check("A3 so the old path warns once more (got %d)" % _warnings_given(project), _warnings_given(project) == 1)
	_end_game([component, manager])


## A4: a save made before the hero moved holds it under the key it had. Loaded after the sync, its
## saved Coins, name and image are the hero's at its new key, while the villain, which never moved,
## loads at its own. The load warns of nothing, and the next save writes the new key in the same
## format.
func _test_save_with_an_old_character_key_loads() -> void:
	var build := _temp("a4/build")
	var out := _temp("a4/out")
	var main := {"scripts/main.json": [MAIN_ID, _line("main")]}
	_export_story(build, main, {HERO: [OLD_HERO, 7], VILLAIN: [VILLAIN_KEY, 1]})
	_reconciled_sync(build, out)
	var slot := _save_slot("a4")
	var manager = _launch(out)
	var component = _component([], [])
	component.set_character_variable(OLD_HERO, "Coins", VariantScript.from_int(21))
	component.set_character_variable(OLD_HERO, "cf_name", VariantScript.from_string("Saved Hero"))
	component.set_character_variable(OLD_HERO, "cf_image", VariantScript.from_string("saved_image"))
	component.set_character_variable(VILLAIN_KEY, "Coins", VariantScript.from_int(3))
	_check("A4 [setup] the player saves before the hero moves", manager.save_to_slot(slot))
	_end_game([component, manager])

	_export_story(build, main, {HERO: [NEW_HERO, 7], VILLAIN: [VILLAIN_KEY, 1]})
	_reconciled_sync(build, out)
	_check("A4 [setup] the sync left an alias from the hero's old key (got %s)" % [_read_meta(out).get("character_aliases")],
		_read_meta(out).get("character_aliases") == {OLD_HERO: NEW_HERO})

	manager = _launch(out)
	component = _component([], [])
	var project = manager.get_project()
	_check("A4 the save loads", manager.load_from_slot(slot))
	_check("A4 the hero's saved Coins load at its new key (got %d)" % _coins_of(component, NEW_HERO), _coins_of(component, NEW_HERO) == 21)
	var hero = manager.get_runtime_characters().get(NEW_HERO)
	_check("A4 so does its saved name", hero != null and hero.character_name == "Saved Hero" and hero.name_is_literal)
	_check("A4 and its saved image", hero != null and hero.image_key == "saved_image")
	_check("A4 the villain, which did not move, loads at its own key (got %d)" % _coins_of(component, VILLAIN_KEY), _coins_of(component, VILLAIN_KEY) == 3)
	var by_id = component.get_character_variable_by_id(HERO, "Coins")
	_check("A4 the hero's id reads the saved state", by_id != null and by_id.get_int(-1) == 21)
	_check("A4 the load warns of nothing: no lookup named the old key (got %d)" % _warnings_given(project), _warnings_given(project) == 0)
	# What the load logs for each key it moved, which a test can't capture from the log itself
	var save_script: Script = SaveScript
	var moved_line = save_script.get_script_constant_map().get("MOVED_CHARACTER_LOADED", "")
	_check("A4 the load logs where it put the moved character's state (got %s)" % moved_line,
		moved_line == "[StoryFlow] Loading the save put character '%s' at '%s', where it moved in StoryFlow Editor.")

	var next_slot := _save_slot("a4_next")
	_check("A4 [setup] the next save is written", manager.save_to_slot(next_slot))
	var next = JSON.parse_string(_read_text(SaveScript.SAVE_DIR + next_slot + ".json"))
	var keys := _sorted(next.get("characters", {}).keys()) if next is Dictionary and next.get("characters") is Dictionary else []
	_check("A4 the next save writes the hero under its new key, in the same format (got %s)" % [keys],
		keys == [NEW_HERO, VILLAIN_KEY] and next.get("version") == SaveScript.SAVE_FORMAT_VERSION)
	_end_game([component, manager])


## A5: a swap leaves an alias each way while both paths hold real items, and an alias can lead to an
## item gone since. A path a script or character has finds that item, never the one its alias leads to,
## an alias to nothing finds nothing, and none of it warns.
func _test_real_items_win_over_aliases() -> void:
	var project = _project_with({"scripts/a": "a", "scripts/b": "b"}, {"chars\\a.sfc": 1, "chars\\b.sfc": 2})
	project.script_aliases = {"scripts/a": "scripts/b", "scripts/b": "scripts/a", "scripts/gone": "scripts/nowhere"}
	project.character_aliases = {"chars\\a.sfc": "chars\\b.sfc", "chars\\b.sfc": "chars\\a.sfc", "chars\\gone.sfc": "chars\\nowhere.sfc"}
	_check("A5 a path a script has finds that script, not the one its alias leads to",
		project.get_storyflow_script("scripts/a") == project.scripts["scripts/a"])
	_check("A5 the other way too", project.get_storyflow_script("scripts/b") == project.scripts["scripts/b"])
	_check("A5 an alias to a script no longer there finds nothing", project.get_storyflow_script("scripts/gone") == null)
	_check("A5 a path a character has finds that character", project.find_character("chars/a.sfc") == project.characters["chars\\a.sfc"])
	_check("A5 the other way too, for characters", project.find_character("chars/b.sfc") == project.characters["chars\\b.sfc"])
	_check("A5 an alias to a character no longer there finds nothing", project.find_character("chars/gone.sfc") == null)
	# Checked before the manager loads the project, which starts the warnings over
	_check("A5 none of the project's lookups warns (got %s)" % [_warned(project)], _warnings_given(project) == 0 and _warned(project).is_empty())

	var manager = _game_with(project)
	var tags := []
	var errors := []
	var component = _component(tags, errors)
	component.start_dialogue_with_script("scripts/a")
	component.stop_dialogue()
	_check("A5 a component starts the script at its own path (got %s)" % [tags], tags == ["a"] and errors.is_empty())
	_check("A5 and reads a character at its own key", _coins_of(component, "chars/a.sfc") == 1 and _coins_of(component, "chars\\b.sfc") == 2)
	_check("A5 the manager finds it there", manager.get_runtime_character("chars/b.sfc") == manager.get_runtime_characters()["chars\\b.sfc"])
	_check("A5 an alias to a character no longer loaded finds nothing",
		component.get_character("chars/gone.sfc") == null and manager.get_runtime_character("chars\\gone.sfc") == null)
	_check("A5 nor do the game's (got %s)" % [_warned(project)], _warnings_given(project) == 0 and _warned(project).is_empty())
	_end_game([component, manager])


## A6: what a save's keys load at when aliases could move them. A saved key a character has stays, and
## so does an old key whose new key the save holds as well, so that entry loads there. Two saved keys
## leading to one character each stay at their own key, while one alone moves. None of it depends on
## the order of the save, and a load warns of nothing.
func _test_saved_keys_stay_where_a_real_character_wins() -> void:
	var a := "characters\\a.sfc"
	var b := "characters\\b.sfc"
	var c := "characters\\c.sfc"
	var x := "characters\\x.sfc"
	var y := "characters\\y.sfc"
	var project = _project_with({"scripts/main": "main"}, {NEW_HERO: 7, a: 1, b: 2, c: 7})
	# The hero moved, a and b swapped keys, and c moved from x to y and then to c, which leaves an alias
	# from each of them
	project.character_aliases = {OLD_HERO: NEW_HERO, a: b, b: a, x: c, y: c}
	var manager = _game_with(project)
	var component = _component([], [])

	var orders := [[[OLD_HERO, 21], [NEW_HERO, 30], [a, 11], [b, 12]], [[b, 12], [a, 11], [NEW_HERO, 30], [OLD_HERO, 21]]]
	for i in orders.size():
		manager.reset_runtime_characters()
		_check("A6 [setup] the save loads", manager.load_from_slot(_write_save("a6_both_%d" % i, orders[i])))
		_check("A6 a save holding an old key and its new one loads the new one's entry, in order %d (got %d)" % [i, _coins_of(component, NEW_HERO)],
			_coins_of(component, NEW_HERO) == 30)
		_check("A6 a saved key a character has loads at that key, in order %d" % i, _coins_of(component, a) == 11)
		_check("A6 so does its swap partner's, in order %d" % i, _coins_of(component, b) == 12)

	manager.reset_runtime_characters()
	manager.load_from_slot(_write_save("a6_a", [[a, 11]]))
	_check("A6 a save holding a alone loads it at a, the key a character has", _coins_of(component, a) == 11)
	_check("A6 not at b, where its alias leads", _coins_of(component, b) == 2)

	orders = [[[x, 5], [y, 6]], [[y, 6], [x, 5]]]
	for i in orders.size():
		manager.reset_runtime_characters()
		manager.load_from_slot(_write_save("a6_xy_%d" % i, orders[i]))
		_check("A6 two saved keys leading to one character each stay at their own key, in order %d (got %d)" % [i, _coins_of(component, c)],
			_coins_of(component, c) == 7)
	manager.reset_runtime_characters()
	manager.load_from_slot(_write_save("a6_y", [[y, 6]]))
	_check("A6 one of them alone moves to where it leads (got %d)" % _coins_of(component, c), _coins_of(component, c) == 6)
	_check("A6 no load warns (got %s)" % [_warned(project)], _warnings_given(project) == 0)
	_end_game([component, manager])


## A7: intro moves to act1 and is then deleted in StoryFlow Editor. Its alias goes with it, so its old
## path fails as its new one does and a deleted script always has: "Script not found".
func _test_moved_then_deleted_script_is_not_found() -> void:
	var build := _temp("a7/build")
	var out := _temp("a7/out")
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")], "scripts/intro.json": [INTRO_ID, _line("intro")]})
	_reconciled_sync(build, out)
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")], "act1/intro.json": [INTRO_ID, _line("intro")]})
	_reconciled_sync(build, out)
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")]})
	_reconciled_sync(build, out)
	_check("A7 [setup] the alias went with the script (got %s)" % [_read_meta(out).get("script_aliases")],
		_read_meta(out).get("script_aliases") == {})

	var manager = _launch(out)
	var project = manager.get_project()
	var tags := []
	var errors := []
	var component = _component(tags, errors)
	component.start_dialogue_with_script("scripts/intro")
	component.start_dialogue_with_script("act1/intro")
	_check("A7 neither path starts anything (got %s)" % [tags], tags.is_empty())
	_check("A7 each is not found, as before (got %s)" % [errors], errors == ["Script not found: scripts/intro", "Script not found: act1/intro"])
	_check("A7 and nothing warns of a move", _warnings_given(project) == 0)
	_end_game([component, manager])


## A8: the metadata is a file anyone can edit, so the manager takes only its aliases from text to text,
## and loads the project whatever else it finds there. A folder synced before aliases has none.
func _test_the_manager_reads_well_formed_aliases_only() -> void:
	var build := _temp("a8/build")
	var out := _temp("a8/out")
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")]})
	_reconciled_sync(build, out)
	var meta := _read_meta(out)
	meta["script_aliases"] = {"scripts/old": "scripts/main", "scripts/number": 5, "scripts/list": ["scripts/main"]}
	meta["character_aliases"] = OLD_HERO
	_write_text(out.path_join(META_NAME), JSON.stringify(meta, "\t"))

	var manager = _launch(out)
	var project = manager.get_project()
	_check("A8 the project loads", project != null and project.scripts.has("scripts/main"))
	_check("A8 with the aliases from text to text alone (got %s and %s)" % [project.get("script_aliases") if project else null,
		project.get("character_aliases") if project else null],
		project != null and project.get("script_aliases") == {"scripts/old": "scripts/main"} and project.get("character_aliases") == {})
	_check("A8 which find what they lead to", project != null and project.get_storyflow_script("scripts/old") == project.scripts["scripts/main"])

	meta.erase("script_aliases")
	meta.erase("character_aliases")
	_write_text(out.path_join(META_NAME), JSON.stringify(meta, "\t"))
	manager._auto_load_project(out.path_join(META_NAME))
	project = manager.get_project()
	_check("A8 metadata without aliases loads the project with none", project != null and project.scripts.has("scripts/main")
		and project.get("script_aliases") == {} and project.get("character_aliases") == {})
	_end_game([manager])


## A9: game code may poll these lookups every frame. One that finds its item answers before the aliases
## are looked at, even where an alias from its own path leads to another real item, so polling it finds
## its own item every time and never claims a warning.
func _test_lookups_that_find_their_item_skip_the_aliases() -> void:
	var project = _project_with({"scripts/main": "main", "scripts/other": "other"}, {"characters\\hero.sfc": 7, "characters\\other.sfc": 1})
	project.script_aliases = {"scripts/main": "scripts/other"}
	project.character_aliases = {"characters\\hero.sfc": "characters\\other.sfc"}
	var manager = _game_with(project)
	var component = _component([], [])
	var main = project.scripts["scripts/main"]
	var hero = project.characters["characters\\hero.sfc"]
	var live = manager.get_runtime_characters()["characters\\hero.sfc"]
	var found := 0
	for i in 100:
		if project.get_storyflow_script("scripts/main") == main and manager.get_storyflow_script("scripts/main") == main \
				and project.find_character("characters/hero.sfc") == hero \
				and manager.get_runtime_character("characters/hero.sfc") == live \
				and component.get_character("characters\\hero.sfc") == live:
			found += 1
	_check("A9 each lookup polled finds its own item every time (got %d of 100)" % found, found == 100)
	_check("A9 and never claims a warning (got %s)" % [_warned(project)], _warnings_given(project) == 0 and _warned(project).is_empty())
	_end_game([component, manager])


## A10: a character variable can hold the path a character had before it moved, as one a save made
## before the move restores does. Every node lane that looks a character up by path finds the moved
## character through it, with one warning a run: Get Character Var, its map read, {who.Coins} and
## {Character.Coins} in a line, and the line's speaker, recorded under the key it has now, which is
## what lip-sync reads.
func _test_character_variable_holding_an_old_path() -> void:
	var project = _old_path_story(false)
	var manager = _game_with(project)
	var errors := []
	var component = _component([], errors)
	component.start_dialogue_with_script("scripts/who")
	_check("A10 Get Character Var reads the moved character (got %d)" % component.get_int_variable("coins"),
		component.get_int_variable("coins") == 7)
	_check("A10 so does its map read (got %d)" % component.get_int_variable("ale"), component.get_int_variable("ale") == 3)
	var line = component.get_current_dialogue()
	_check("A10 the line reads it through the variable and as its speaker (got %s)" % [line.text if line else null],
		line != null and line.text == "7 7")
	_check("A10 the moved character speaks the line", line != null and line.character != null and line.character.name == "Hero")
	_check("A10 under the key it has now, as lip-sync reads it (got %s)" % component.get_current_speaker_path(),
		component.get_current_speaker_path() == NEW_HERO)
	_check("A10 with one warning a run naming both keys (got %s)" % [_warned(project)],
		_warned(project) == {"Character " + OLD_HERO: HERO_MOVED} and _warnings_given(project) == 1)
	_check("A10 and no error (got %s)" % [errors], errors.is_empty())
	component.stop_dialogue()
	_end_game([component, manager])


## A11: going back to the line A10 shows restores it, speaker and all, because the speaker is recorded
## under the key the moved character has now, which the restore looks it up by.
func _test_going_back_to_a_line_spoken_through_an_old_path() -> void:
	var project = _old_path_story(true)
	var manager = _game_with(project)
	var errors := []
	var component = _component([], errors)
	component.start_dialogue_with_script("scripts/who")
	component.advance_dialogue()
	var next = component.get_current_dialogue()
	_check("A11 [setup] the next line shows", next != null and next.node_id == "NEXT")
	var back: Dictionary = component.go_back()
	var line = component.get_current_dialogue()
	_check("A11 going back to the line works (got %s)" % [back], back.get("ok") == true)
	_check("A11 it shows again with the moved character speaking (got %s)" % [[line.node_id, line.text] if line else null],
		line != null and line.node_id == "LINE" and line.text == "7 7" and line.character != null and line.character.name == "Hero")
	_check("A11 under the key it has now (got %s)" % component.get_current_speaker_path(), component.get_current_speaker_path() == NEW_HERO)
	_check("A11 and no error (got %s)" % [errors], errors.is_empty())
	component.stop_dialogue()
	_end_game([component, manager])


## A12: a host pairs script_started with script_ended by path. A script started through its old path,
## and one a Run Script reaches through it, start with the path it has now, the path it ends with.
func _test_script_events_carry_the_path_now() -> void:
	var build := _temp("a12/build")
	var out := _temp("a12/out")
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")], "scripts/intro.json": [INTRO_ID, _line("intro")]})
	_reconciled_sync(build, out)
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")], "act1/intro.json": [INTRO_ID, _line("intro")],
		"scripts/legacy.json": [ID_C, _call("scripts/intro.json")]})
	_reconciled_sync(build, out)

	var manager = _launch(out)
	var errors := []
	var component = _component([], errors)
	var events := []
	component.script_started.connect(func(path): events.append("start " + path))
	component.script_ended.connect(func(path): events.append("end " + path))
	component.start_dialogue_with_script("scripts/intro")
	component.stop_dialogue()
	_check("A12 a script started through its old path starts and ends with its path now (got %s)" % [events],
		events == ["start act1/intro", "end act1/intro"])
	events.clear()
	component.start_dialogue_with_script("scripts/legacy")
	component.stop_dialogue()
	_check("A12 a Run Script through the old path starts the script with its path now (got %s)" % [events],
		events == ["start scripts/legacy", "start act1/intro", "end act1/intro"])
	_check("A12 and no error (got %s)" % [errors], errors.is_empty())
	_end_game([component, manager])


## A13: a game can load its project itself, as one with its own output folder or several projects
## does: load_project_local, then set_project. That project finds a moved script and character by
## their old paths too, with the metadata's aliases from text to text alone, as the manager's own load
## takes them.
func _test_a_project_a_game_loads_finds_old_paths() -> void:
	var build := _temp("a13/build")
	var out := _temp("a13/out")
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")], "scripts/intro.json": [INTRO_ID, _line("intro")]},
		{HERO: [OLD_HERO, 7]})
	_reconciled_sync(build, out)
	_export_story(build, {"scripts/main.json": [MAIN_ID, _line("main")], "act1/intro.json": [INTRO_ID, _line("intro")]},
		{HERO: [NEW_HERO, 7]})
	_reconciled_sync(build, out)
	var meta := _read_meta(out)
	meta["script_aliases"]["scripts/number"] = 5
	meta["character_aliases"]["characters\\list.sfc"] = [NEW_HERO]
	_write_text(out.path_join(META_NAME), JSON.stringify(meta, "\t"))

	var project = ImporterScript.new().load_project_local(out)
	_check("A13 the project a game loads has the aliases from text to text (got %s and %s)" % [
		project.get("script_aliases") if project else null, project.get("character_aliases") if project else null],
		project != null and project.get("script_aliases") == {"scripts/intro": "act1/intro"}
		and project.get("character_aliases") == {OLD_HERO: NEW_HERO})
	var manager = _game_with(project)
	var tags := []
	var errors := []
	var component = _component(tags, errors)
	component.start_dialogue_with_script("scripts/intro")
	_check("A13 its old script path starts the moved script (got %s)" % [tags], tags == ["intro"])
	component.stop_dialogue()
	_check("A13 its old character key reads the moved character (got %d)" % _coins_of(component, OLD_HERO), _coins_of(component, OLD_HERO) == 7)
	_check("A13 and no error (got %s)" % [errors], errors.is_empty())
	_end_game([component, manager])


## A14: a rotation in StoryFlow Editor renames intro to intro_old and intro_new to intro in one sync,
## which leaves intro's alias to intro_old while the script at intro holds that path. Once that script
## is deleted, intro fails as a deleted script always has: "Script not found", and no warning names
## intro_old.
func _test_rotated_then_deleted_script_is_not_found() -> void:
	var build := _temp("a14/build")
	var out := _temp("a14/out")
	var main := [MAIN_ID, _line("main")]
	_export_story(build, {"scripts/main.json": main, "scripts/intro.json": [ID_A, _line("old intro")],
		"scripts/intro_new.json": [ID_B, _line("new intro")]})
	_reconciled_sync(build, out)
	_export_story(build, {"scripts/main.json": main, "scripts/intro_old.json": [ID_A, _line("old intro")],
		"scripts/intro.json": [ID_B, _line("new intro")]})
	_reconciled_sync(build, out)
	_check("A14 [setup] the rotation's sync left an alias from each old path (got %s)" % [_read_meta(out).get("script_aliases")],
		_read_meta(out).get("script_aliases") == {"scripts/intro": "scripts/intro_old", "scripts/intro_new": "scripts/intro"})
	_export_story(build, {"scripts/main.json": main, "scripts/intro_old.json": [ID_A, _line("old intro")]})
	_reconciled_sync(build, out)
	_check("A14 the sync that deleted the script at intro leaves no alias from intro (got %s)" % [_read_meta(out).get("script_aliases")],
		_read_meta(out).get("script_aliases") == {})

	var manager = _launch(out)
	var project = manager.get_project()
	var tags := []
	var errors := []
	var component = _component(tags, errors)
	component.start_dialogue_with_script("scripts/intro")
	_check("A14 intro starts nothing (got %s)" % [tags], tags.is_empty())
	_check("A14 it is not found, as a deleted script is (got %s)" % [errors], errors == ["Script not found: scripts/intro"])
	_check("A14 and nothing warns of a move (got %s)" % [_warned(project)], _warnings_given(project) == 0)
	_end_game([component, manager])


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
## [param media], each media file, the sidecars (characters.json, character-index.json and
## data-assets.json) and project.json last, with the project id and the contents list.
## [param manifest] false writes what an older StoryFlow Editor exported: no ids, no project id and
## no contents list. [param extra] is merged into project.json.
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
	_write_text(build.path_join("character-index.json"), JSON.stringify({"schemaVersion": "1", "characters": {}}))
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


## What [param asset_id] resolved to in the script at [param script_path], or null.
static func _asset_of(project, script_path: String, asset_id: String):
	if project == null or not project.scripts.has(script_path):
		return null
	return project.scripts[script_path].resolved_assets.get(asset_id)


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


func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("  SETUP FAILURE: cannot write %s" % path)
		return
	file.store_buffer(bytes)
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


# =============================================================================
# Planner helpers
# =============================================================================

## The file a sync made for an item: a carried entry keeps it, a fresh one has none.
static func _file_for(identity: String) -> String:
	return "res://plan_tests/" + identity.replace("/", "_").replace("\\", "_")


static func _owned(kind: String, identity: String, source_path: String, content_hash: String = "") -> Dictionary:
	return {"kind": kind, "identity": identity, "source_path": source_path, "file": _file_for(identity),
		"content_hash": content_hash, "pending": false}


static func _script_entry(id: String, path: String) -> Dictionary:
	return _owned(SCRIPT, id, path)


static func _character_entry(id: String, key: String) -> Dictionary:
	return _owned(CHARACTER, id, key)


static func _data_asset_entry(id: String) -> Dictionary:
	return _owned(DATA_ASSET, id, id)


static func _media_entry(path: String, content_hash: String) -> Dictionary:
	return _owned(MEDIA, path, path, content_hash)


static func _pending(entry: Dictionary) -> Dictionary:
	var pending := entry.duplicate()
	pending["pending"] = true
	return pending


## The entry naming another file than its item's usual one: a second file of the same item.
static func _with_file(entry: Dictionary, file: String) -> Dictionary:
	var other := entry.duplicate()
	other["file"] = file
	return other


## A record of the project PROJECT_ID, last reconciled from LAST_EXPORT, as the metadata keeps it.
static func _plan_record(entries: Array) -> Dictionary:
	return {"record_version": 1, "project_id": PROJECT_ID, "last_reconciled_export": LAST_EXPORT,
		"owned_files": entries.duplicate(), "script_aliases": {}, "character_aliases": {}}


## A build that lists its contents, in the shape the planner reads, with the content hash of each
## of its media files.
class PlanBuild:
	var info := {}
	var media_hashes := {}

	func _init(project_id: String, modified: String) -> void:
		info = {"project_id": project_id, "modified": modified, "has_contents": true, "data_only": false,
			"scripts": [], "characters": {}, "data_assets": [], "media": []}

	func with_script(path: String, id: String):
		info["scripts"].append({"path": path, "id": id})
		return self

	func with_character(id: String, key: String):
		info["characters"][id] = key
		return self

	func with_data_asset(id: String):
		info["data_assets"].append(id)
		return self

	## A listed media path, with the hash of its file, or none when the file is not in the build.
	func with_media(path: String, content_hash: String):
		info["media"].append(path)
		if not content_hash.is_empty():
			media_hashes[path] = content_hash
		return self


## A build of the project PROJECT_ID exported at NEXT_EXPORT.
static func _plan_build() -> PlanBuild:
	return PlanBuild.new(PROJECT_ID, NEXT_EXPORT)


## Where each of [param entries]' files is: all at [param location]. A file not placed is Inside.
static func _placed(entries: Array, location: int) -> Dictionary:
	var locations := {}
	for entry in entries:
		_place(locations, entry, location)
	return locations


static func _place(locations: Dictionary, entry: Dictionary, location: int) -> void:
	locations[entry["file"]] = location


static func _plan_for(record: Dictionary, build: PlanBuild, locations: Dictionary = {}) -> Dictionary:
	var location_of := func(entry: Dictionary) -> int: return locations.get(entry["file"], PlannerScript.Location.INSIDE)
	return PlannerScript.plan(record, build.info, location_of, build.media_hashes)


## Every file Inside, counting in asked[0] how many times the planner asks.
static func _counting_inside(asked: Array) -> Callable:
	return func(_entry: Dictionary) -> int: asked[0] += 1; return PlannerScript.Location.INSIDE


## The build reconciles: no skip, no project switch.
func _reconciles(what: String, plan: Dictionary) -> void:
	_check("%s: the build reconciles (got %s)" % [what, plan["skip"]], plan["skip"] == "")
	_check("%s: the project is the record's" % what, not plan["switched_project"])


## The plan moves, vacates, removes and releases nothing.
func _nothing_done(what: String, plan: Dictionary) -> void:
	_check("%s: nothing moves" % what, plan["moves"].is_empty())
	_check("%s: nothing is vacated" % what, plan["vacate"].is_empty())
	_check("%s: nothing is removed" % what, plan["removals"].is_empty())
	_check("%s: nothing is released" % what, plan["releases"].is_empty())


## The plan moves the entry with [param old]'s identity from old's path to [param to].
func _moves(what: String, plan: Dictionary, old: Dictionary, to: String) -> void:
	var found = null
	for move in plan["moves"]:
		if move["entry"]["identity"] == old["identity"]:
			found = move
			break
	_check("%s: it moves" % what, found != null)
	if found == null:
		return
	_check("%s: it moves to its path now (got %s)" % [what, found["to"]], found["to"] == to)
	_check("%s: the move names where it was" % what, found["entry"]["source_path"] == old["source_path"])
	_check("%s: the move names its file" % what, found["entry"]["file"] == old["file"])


## The new record lists the item at [param path], not pending: carried on with [param old]'s file
## when old is given, else fresh, with no file yet.
func _recorded(what: String, plan: Dictionary, kind: String, identity: String, path: String, old) -> void:
	var entry = _find_entry(plan["new_owned"], identity)
	_check("%s: the new record lists it" % what, entry != null)
	if entry == null:
		return
	_check("%s: its kind (got %s)" % [what, entry["kind"]], entry["kind"] == kind)
	_check("%s: its path (got %s)" % [what, entry["source_path"]], entry["source_path"] == path)
	_check("%s: not pending" % what, not entry["pending"])
	if old != null:
		_check("%s: it keeps its file (got %s)" % [what, entry["file"]], entry["file"] == old["file"])
	else:
		_check("%s: a fresh entry, the import makes its file (got %s)" % [what, entry["file"]], entry["file"] == "")


## A skipped plan: the reason, nothing planned, and the record's entries and aliases as they were.
func _skipped(what: String, plan: Dictionary, record: Dictionary, reason: String) -> void:
	_check("%s: the skip reason (got %s)" % [what, plan["skip"]], plan["skip"] == reason)
	_nothing_done(what, plan)
	_check("%s: no project switch" % what, not plan["switched_project"])
	_check("%s: the record keeps every entry as it was" % what, plan["new_owned"] == record["owned_files"])
	_check("%s: the script aliases stay" % what, plan["script_aliases"] == record["script_aliases"])
	_check("%s: the character aliases stay" % what, plan["character_aliases"] == record["character_aliases"])


## The entry of [param entries] with [param identity], or null.
static func _find_entry(entries: Array, identity: String) -> Variant:
	for entry in entries:
		if entry is Dictionary and entry.get("identity") == identity:
			return entry
	return null


static func _lists(entries: Array, identity: String) -> bool:
	return _find_entry(entries, identity) != null


static func _count_entries(entries: Array, identity: String) -> int:
	return entries.filter(func(entry): return entry["identity"] == identity).size()


static func _identities(entries: Array) -> Array:
	return entries.map(func(entry): return entry["identity"])


static func _hash_of(plan: Dictionary, identity: String) -> String:
	var entry = _find_entry(plan["new_owned"], identity)
	return entry["content_hash"] if entry != null else ""


## Change every entry and alias the plan holds and empty its lists, as a caller may.
static func _change_everything(plan: Dictionary) -> void:
	var entries: Array = plan["new_owned"] + plan["removals"] + plan["releases"]
	for move in plan["moves"]:
		entries.append(move["entry"])
	for vacate in plan["vacate"]:
		entries.append(vacate["entry"])
	for entry in entries:
		entry["source_path"] += "-changed"
		entry["file"] += "-changed"
		entry["pending"] = not entry["pending"]
	for aliases in [plan["script_aliases"], plan["character_aliases"]]:
		for from in aliases:
			aliases[from] += "-changed"
	plan["new_owned"].clear()
	plan["script_aliases"].clear()
	plan["character_aliases"].clear()


# =============================================================================
# Cleanup helpers
# =============================================================================

## Import [param build] into [param out] and clean up after it as the dock and Live Sync do. The
## import must report no errors. Returns the cleanup's report.
func _reconciled_sync(build: String, out: String) -> Dictionary:
	var importer := ImporterScript.new()
	var project = importer.import_project(build, out)
	_check("[setup] a sync into %s imports with no errors (got %d)" % [out, importer.get_error_count()],
		project != null and importer.get_error_count() == 0)
	if project == null:
		return {}
	return ReconcileScript.new().after_import(importer, project, build, out)


## The system's trash, stood in for: notes each path it is handed, refuses those in _trash_refuses
## and takes the rest out of their folder.
func _trash(path: String) -> Error:
	_trashed.append(path)
	if path in _trash_refuses:
		return FAILED
	return DirAccess.remove_absolute(path)


## Run [param checks] with the real dock in the tree, then put back the developer's settings file,
## which the dock saves, however the checks end: a script error stops only the function it happens
## in.
func _with_dock(checks: Callable) -> void:
	var had_settings := FileAccess.file_exists(SETTINGS_PATH)
	var saved_settings := FileAccess.get_file_as_string(SETTINGS_PATH) if had_settings else ""
	var dock = DockScript.new()
	root.add_child(dock)
	checks.call(dock)
	if dock._ws_sync != null:
		dock._on_disconnect_pressed()
	root.remove_child(dock)
	dock.free()
	if had_settings:
		var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
		file.store_string(saved_settings)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	_check("the dock's settings file is as it was", FileAccess.file_exists(SETTINGS_PATH) == had_settings
		and (not had_settings or FileAccess.get_file_as_string(SETTINGS_PATH) == saved_settings))


## The record entries the metadata in [param out] holds.
func _owned_files(out: String) -> Array:
	var owned = _read_meta(out).get("owned_files")
	return owned if owned is Array else []


## True when [param entries] hold [param file], pending.
static func _pending_at(entries: Array, file: String) -> bool:
	return entries.any(func(entry): return entry["file"] == file and entry["pending"] == true)


## True when the report holds every key and says nothing: nothing moved, removed, kept, released or
## aliased, nothing unreconciled, no media held and no leftovers.
static func _says_nothing(report: Dictionary) -> bool:
	if not report.has_all(["moved", "removed", "kept", "released", "aliased", "not_reconciled", "media_held", "leftovers"]):
		return false
	for key in ["moved", "removed", "kept", "released", "aliased"]:
		if not report[key].is_empty():
			return false
	return report["not_reconciled"] == "" and report["media_held"] == "" and report["leftovers"] == 0


## Add to the record in [param out] an entry naming the image used in place, [param original], as
## its copy, as a hand edit could.
func _name_in_record(out: String, original: String) -> void:
	var meta := _read_meta(out)
	var owned: Array = meta.get("owned_files", [])
	owned.append({"kind": "media", "identity": "images/hero.png", "source_path": "images/hero.png", "file": original,
		"content_hash": FileAccess.get_md5(original), "pending": false})
	meta["owned_files"] = owned
	_write_text(out.path_join(META_NAME), JSON.stringify(meta, "\t"))


## Write characters.json and character-index.json into [param build] for [param characters] (id
## -> record key), as StoryFlow Editor exports them.
func _write_characters(build: String, characters: Dictionary) -> void:
	var records := {}
	for id in characters:
		records[characters[id]] = {"name": id}
	_write_text(build.path_join("characters.json"), JSON.stringify({"characters": records, "strings": {}}))
	_write_text(build.path_join("character-index.json"), JSON.stringify({"schemaVersion": "1", "characters": characters}))


static func _global(path: String) -> String:
	return ProjectSettings.globalize_path(path)


## True when the file system ignores case where [param path] is.
static func _case_insensitive(path: String) -> bool:
	var global := _global(path)
	return DirAccess.dir_exists_absolute(global.to_upper()) and DirAccess.dir_exists_absolute(global.to_lower())


# =============================================================================
# Alias helpers
# =============================================================================

## Export a build into [param build] as _export does, with each of [param scripts] (build path ->
## [id, its nodes and connections]) holding its nodes, and each of [param characters] (id -> [record
## key, Coins]) with a Coins variable.
func _export_story(build: String, scripts: Dictionary, characters: Dictionary = {}) -> void:
	var ids := {}
	for path in scripts:
		ids[path] = scripts[path][0]
	_export(build, ids)
	for path in scripts:
		var body: Dictionary = scripts[path][1].duplicate(true)
		body["id"] = scripts[path][0]
		_write_text(build.path_join(path), JSON.stringify(body, "\t"))
	if characters.is_empty():
		return
	var records := {}
	var index := {}
	for id in characters:
		records[characters[id][0]] = {"name": id, "variables": {"var_coins": {"name": "Coins", "type": "integer", "value": characters[id][1]}}}
		index[id] = characters[id][0]
	_write_text(build.path_join("characters.json"), JSON.stringify({"characters": records, "strings": {}}))
	_write_text(build.path_join("character-index.json"), JSON.stringify({"schemaVersion": "1", "characters": index}))


## A script whose start shows one line, tagged [param tag].
static func _line(tag: String) -> Dictionary:
	return {"nodes": {"0": {"type": "start"}, "1": {"type": "dialogue", "text": tag, "tags": [tag]}},
		"connections": [_wire("0", "1")]}


## A script whose start runs the script at [param target], a build path.
static func _call(target: String) -> Dictionary:
	return {"nodes": {"0": {"type": "start"}, "1": {"type": "runScript", "script": target}},
		"connections": [_wire("0", "1")]}


## The flow wire from [param source] to [param target], as StoryFlow Editor exports it.
static func _wire(source: String, target: String) -> Dictionary:
	return {"id": "%s-%s" % [source, target], "source": source, "target": target,
		"sourceHandle": "source-%s-" % source, "targetHandle": "target-%s-" % target}


## A project imported from inline data: a script at each path of [param scripts] showing one line
## tagged with its value, and a character at each key of [param characters] with that many Coins.
static func _project_with(scripts: Dictionary, characters: Dictionary):
	var inline_scripts := {}
	for path in scripts:
		inline_scripts[path] = _line(scripts[path])
	var records := {}
	for key in characters:
		records[key] = {"name": key, "variables": {"var_coins": {"name": "Coins", "type": "integer", "value": characters[key]}}}
	return ImporterScript.new().import_project_from_json({"scripts": inline_scripts, "characters": records})


## A project where the hero, moved in StoryFlow Editor, is at its key now with 7 Coins and Prices of
## ale 3, while the global character variable who still holds its old path, as a save made before the
## move restores it. Its script reads the hero through who in each node lane that looks a character
## up by path: Get Character Var into coins, a map Get Character Var into ale, then a line whose
## speaker is who, showing {who.Coins} {Character.Coins}, then a second line. [param rollback] turns
## on going back.
static func _old_path_story(rollback: bool):
	var project = ImporterScript.new().import_project_from_json({
		"metadata": {"dialogueRollback": {"version": 1, "enabled": rollback, "historyLimit": 100}},
		"globalVariables": {"who": {"id": "who", "name": "who", "type": "character", "value": OLD_HERO}},
		"characters": {NEW_HERO: {"name": "Hero", "variables": {
			"var_coins": {"name": "Coins", "type": "integer", "value": 7},
			"var_prices": {"name": "Prices", "type": "map", "keyType": "string", "valueType": "integer", "value": [{"key": "ale", "value": 3}]},
		}}},
	})
	project.character_aliases = {OLD_HERO: NEW_HERO}
	var story = Graph.build("scripts/who", {
		"0": Graph.start(),
		"WHO": Graph.node("WHO", Types.NodeType.GET_CHARACTER, "getCharacter", {"variable": "who", "isGlobal": true}),
		"GC": Graph.node("GC", Types.NodeType.GET_CHARACTER_VAR, "getCharacterVar",
			{"characterPath": "", "variableName": "Coins", "variableType": "integer"}),
		"SC": Graph.node("SC", Types.NodeType.SET_INT, "setInt", {"variable": "coins", "isGlobal": false}),
		"GM": Graph.node("GM", Types.NodeType.GET_CHARACTER_VAR, "getCharacterVar",
			{"characterPath": "", "variableName": "Prices", "variableType": "map", "keyType": "string", "valueType": "integer"}),
		"GMV": Graph.node("GMV", Types.NodeType.GET_MAP_VALUE, "getMapValue", {"keyType": "string", "valueType": "integer", "key": "ale"}),
		"SA": Graph.node("SA", Types.NodeType.SET_INT, "setInt", {"variable": "ale", "isGlobal": false}),
		"LINE": Graph.node("LINE", Types.NodeType.DIALOGUE, "dialogue", {"title": "", "text": "{who.Coins} {Character.Coins}", "options": []}),
		"NEXT": Graph.dialogue("NEXT"),
	}, [
		Graph.exec("0", "SC"), Graph.exec_flow("SC", "SA"), Graph.exec_flow("SA", "LINE"), Graph.exec("LINE", "NEXT"),
		Graph.data_wire("WHO", "character", "GC", Handles.IN_CHARACTER_INPUT),
		Graph.data_wire("WHO", "character", "GM", Handles.IN_CHARACTER_INPUT),
		Graph.data_wire("WHO", "character", "LINE", Handles.IN_CHARACTER_REF),
		Graph.data_wire("GC", "integer", "SC", Handles.IN_INTEGER),
		Graph.map_wire("GM", "GMV", "string", "integer", "1"),
		Graph.data_wire("GMV", "integer", "SA", Handles.IN_INTEGER),
	], {
		"coins": Graph.scalar_var("coins", "coins", Types.VariableType.INTEGER, VariantScript.from_int(-1)),
		"ale": Graph.scalar_var("ale", "ale", Types.VariableType.INTEGER, VariantScript.from_int(-1)),
	})
	project.scripts[story.script_path] = story
	return project


## A game running [param project]: the manager in the tree, where components find it.
func _game_with(project):
	var manager = ManagerScript.new()
	manager.name = "StoryFlowRuntime"
	root.add_child(manager)
	if project != null:
		manager.set_project(project)
	return manager


## The game as it launches: the manager loads the project by the metadata in [param out].
func _launch(out: String):
	var manager = _game_with(null)
	manager._auto_load_project(out.path_join(META_NAME))
	return manager


## A component in the game, putting the tags of the lines it shows in [param tags] and its errors in
## [param errors].
func _component(tags: Array, errors: Array):
	var component = ComponentScript.new()
	component.trace_enabled = false
	root.add_child(component)
	component.dialogue_tag_reached.connect(func(tag: String): tags.append(tag))
	component.error_occurred.connect(func(message: String): errors.append(message))
	return component


## End the game: take [param nodes] out of the tree and free them, in order, the manager last.
func _end_game(nodes: Array) -> void:
	for node in nodes:
		root.remove_child(node)
		node.free()


## The Coins the character at [param character_path] holds, read through [param component], or -1.
static func _coins_of(component, character_path: String) -> int:
	return component.get_character_variable(character_path, "Coins").get_int(-1)


## The warnings [param project] gave for old paths since the manager last loaded it, by kind and path.
static func _warned(project) -> Dictionary:
	var warned = project.get("warned_aliases") if project != null else null
	return warned if warned is Dictionary else {}


## How many warnings [param project] gave for old paths since the manager last loaded it, or -1.
static func _warnings_given(project) -> int:
	var given = project.get("alias_warnings_emitted") if project != null else null
	return given if given is int else -1


## A save slot of this run named after [param what], removed at the end.
func _save_slot(what: String) -> String:
	var slot := "%s_%s" % [_temp_root.get_file(), what]
	_save_slots.append(slot)
	return slot


## Write a save holding each character of [param coins] ([record key, Coins] pairs, in that order) with
## its Coins, as the format holds it, and return its slot.
func _write_save(what: String, coins: Array) -> String:
	var characters := {}
	for pair in coins:
		characters[pair[0]] = {"variables": {"Coins": {"id": "var_coins", "name": "Coins", "type": "Integer", "isArray": false, "value": pair[1]}}}
	var slot := _save_slot(what)
	var save := {"version": SaveScript.SAVE_FORMAT_VERSION, "globalVariables": {}, "characters": characters,
		"usedOnceOnlyOptions": [], "dataAssets": {}}
	# Unsorted, so the characters keep the order they are given in
	_write_text(SaveScript.SAVE_DIR + slot + ".json", JSON.stringify(save, "\t", false))
	return slot


# =============================================================================
# Leftover helpers
# =============================================================================

## An output folder as syncs from before the ownership record leave one, synced once since: an older
## StoryFlow Editor's build of scripts/main, scripts/intro and act1/old/notes using images/bg.png and
## images/old.png, then a newer one's that moved intro to act1 and dropped notes and old.png. The
## leftovers are scripts/intro.json, act1/old/notes.json and images/old.png. Returns [build, out].
func _with_leftovers(name: String) -> Array:
	var build := _temp(name + "/build")
	var out := _temp(name + "/out")
	_export_nodes(build, {"scripts/main.json": ["", ["n_main"]], "scripts/intro.json": ["", ["n_intro_1", "n_intro_2"]],
		"act1/old/notes.json": ["", ["n_notes"]]}, ["images/bg.png", "images/old.png"], false)
	_sync(build, out)
	_export_nodes(build, _current_story(), ["images/bg.png"])
	_reconciled_sync(build, out)
	return [build, out]


## The scripts of _with_leftovers' newer build: main, and intro moved to act1 with its node ids.
static func _current_story() -> Dictionary:
	return {"scripts/main.json": [MAIN_ID, ["n_main"]], "act1/intro.json": [INTRO_ID, ["n_intro_1", "n_intro_2"]]}


## Export a build into [param build] as _export does, each script of [param bodies] (build path ->
## [id, node ids]) holding the start node and a line for each of its node ids.
func _export_nodes(build: String, bodies: Dictionary, media: Array = [], manifest: bool = true, extra: Dictionary = {}) -> void:
	var ids := {}
	for path in bodies:
		ids[path] = bodies[path][0]
	_export(build, ids, media, manifest, extra)
	for path in bodies:
		var file := build.path_join(path)
		var script: Dictionary = JSON.parse_string(_read_text(file))
		script["nodes"] = _nodes(bodies[path][1])
		_write_text(file, JSON.stringify(script, "\t"))


## A script's nodes: the start and a line for each of [param ids].
static func _nodes(ids: Array) -> Dictionary:
	var nodes := {"0": {"type": "start"}}
	for id in ids:
		nodes[id] = {"type": "dialogue", "text": id}
	return nodes


static func _files_of(leftovers: Array) -> Array:
	return leftovers.map(func(leftover): return leftover["file"])


## Each row of the dock's Clean Up Leftovers preview: [ticked, file, kind, used by, pair].
static func _preview_rows(dock) -> Array:
	var rows: Array = []
	var tree_root: TreeItem = dock._leftovers_tree.get_root()
	if tree_root == null:
		return rows
	for item in tree_root.get_children():
		rows.append([item.is_checked(0), item.get_text(0), item.get_text(1), item.get_text(2), item.get_text(3)])
	return rows


## Tick or untick the row of [param file] in the dock's Clean Up Leftovers preview, as the user does.
static func _tick(dock, file: String, ticked: bool) -> void:
	for item in dock._leftovers_tree.get_root().get_children():
		if item.get_text(0) == file:
			item.set_checked(0, ticked)
