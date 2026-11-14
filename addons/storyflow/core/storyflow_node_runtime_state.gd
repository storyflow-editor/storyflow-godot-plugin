class_name StoryFlowNodeRuntimeState
extends RefCounted

# Preloaded by path so parsing never depends on the global class name cache,
# which can be stale or mid-rewrite when the game launches (godotengine/godot#75388).
const StoryFlowVariant = preload("res://addons/storyflow/core/storyflow_variant.gd")

## Cached evaluation output (used by evaluator to avoid re-evaluation).
var cached_output: StoryFlowVariant = null

## Latest completed detached .sfd map mutation; retained until execution replaces it or context reset.
var detached_map_output: Dictionary = {}

## Current loop index (for forEach nodes).
var loop_index: int = 0

## Array being iterated (for forEach nodes).
var loop_array: Array = []

## Whether the loop has been initialized.
var loop_initialized: bool = false

## Set while the loop's handler is on the call stack running a body, and by a body that finished
## there to ask for the next iteration. Call-stack facts, so never part of a rollback snapshot.
var loop_running: bool = false
var loop_continue: bool = false

## Map loop state (forEachMap). loop_keys/loop_values are a SNAPSHOT of the
## map's entries taken once at loop init (parallel arrays, insertion order) —
## body mutations land on the live map but never affect iteration. loop_key
## (raw int/String key) and loop_value expose the current entry to the typed
## evaluators (read via the "-key"/"-value" source handle suffixes). These are
## dedicated fields rather than cached_output so clear_cached_outputs() — which
## runs every iteration — does not wipe them.
var loop_keys: Array = []
var loop_values: Array = []
var loop_key = null
var loop_value: StoryFlowVariant = null
## Data Asset map snapshots contain literal keys and already resolved string values.
var loop_text_is_resolved: bool = false

## A Dialogue node's Image, Audio and Character as its line last showed them: each pin's wired
## value, else the value picked in the node. Evaluated when the line is entered through an edge,
## kept when the same line is shown again, and given by the node's outputs.
## [member dialogue_character] is what the Character output gives (the wired value, else the
## speaker); [member dialogue_speaker] is the record key it resolved to, or the path.
var has_dialogue_media: bool = false
var dialogue_image: String = ""
var dialogue_audio: String = ""
var dialogue_character: String = ""
var dialogue_speaker: String = ""

## Output variable values from RunScript return (variable_id → StoryFlowVariant).
var output_values: Dictionary = {}

## Declared array shape retained even when an output contains no elements.
var output_arrays: Dictionary = {}

## Actual callee declarations, independent of the caller's interface snapshot.
var output_types: Dictionary = {}

## Whether output_values has been populated.
var has_output_values: bool = false
