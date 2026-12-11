# Runs the StoryFlow plugin headless test suite.
#
# Usage:
#   powershell -File tests/run_tests.ps1 -GodotExe "C:\path\to\Godot_v4.3-stable_win64_console.exe"
# or set the GODOT_BIN environment variable and run without arguments.
param(
    [string]$GodotExe = $env:GODOT_BIN
)

if (-not $GodotExe) {
    Write-Host "ERROR: Pass -GodotExe or set GODOT_BIN to a Godot 4.3+ executable." -ForegroundColor Red
    exit 2
}

$repoRoot = Split-Path -Parent $PSScriptRoot

# First pass imports resources and builds the script class cache headless
# tests depend on. Safe to run repeatedly.
& $GodotExe --headless --path $repoRoot --import | Out-Null

$failed = 0
& $GodotExe --headless --path $repoRoot --script res://tests/test_enum_conversions.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_array_variable_setters.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_map_variable_accessors.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_modulo_nodes.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_character_interpolation.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_dialogue_tags.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_import_hardening.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_in_place_images.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_reset_in_place.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_dialogue_in_loop_body.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_data_asset_store.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_data_asset_degraded.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_data_asset_nodes.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_data_asset_host_api.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_data_asset_localization.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_character_index.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_character_resolution.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_character_host_surface.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_character_by_id_saves.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_character_contract.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_save_legacy_shape.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_save_unified.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_save_load_onto_project.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_language_changed_signal.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_localization_hardening.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& $GodotExe --headless --path $repoRoot --script res://tests/test_data_asset_hardening.gd
if ($LASTEXITCODE -ne 0) { $failed = 1 }
# Godot can print a script error and still return zero. Require the test's completed
# summary as well, and bound the run so an aborted async test cannot hang the suite.
foreach ($testName in @('driver', 'runtime', 'analyzer', 'component')) {
    $testOutput = @(& $GodotExe --headless --audio-driver Dummy --max-fps 120 --quit-after 7200 --path $repoRoot --script "res://tests/test_lipsync_$testName.gd" 2>&1)
    $testCode = $LASTEXITCODE
    $testOutput | ForEach-Object { Write-Output $_ }
    $testText = $testOutput -join [Environment]::NewLine
    if ($testCode -ne 0 -or $testText -match 'SCRIPT ERROR:|\bERROR:|FAIL:' -or $testText -notmatch 'checks, 0 failures') {
        $failed = 1
    }
}
foreach ($testName in @('nested_reference_interpolation', 'data_reference_nodes', 'data_asset_override_localization', 'script_nesting', 'loop_parity', 'array_node_parity', 'switch_on_enum_value', 'boolean_memo', 'float_to_int', 'switch_on_enum', 'random_branch_weights', 'save_float_precision', 'run_flow_depth', 'processing_depth', 'live_sync_status', 'live_sync_reconcile', 'dialogue_rollback', 'dialogue_rollback_safety', 'dialogue_rollback_ui', 'dialogue_input_pins', 'dialogue_log_model', 'dialogue_log', 'wheel_layout')) {
    $testOutput = @(& $GodotExe --headless --quit-after 600 --path $repoRoot --script "res://tests/test_$testName.gd" 2>&1)
    $testCode = $LASTEXITCODE
    $testOutput | ForEach-Object { Write-Output $_ }
    $testText = $testOutput -join [Environment]::NewLine
    if ($testCode -ne 0 -or $testText -match 'SCRIPT ERROR:|FAIL:' -or ($testName -like 'dialogue_rollback*' -and $testText -match '\bERROR:') -or $testText -notmatch 'checks, 0 failures') {
        $failed = 1
    }
}
# The dialogue templates play in a SubViewport with real frames, fades and pushed input, so every
# test_template_*.gd runs with the lipsync bounds and fails on any error line.
foreach ($testFile in Get-ChildItem -Path $PSScriptRoot -Filter 'test_template_*.gd' | Where-Object { $_.Extension -eq '.gd' } | Sort-Object Name) {
    $testOutput = @(& $GodotExe --headless --audio-driver Dummy --max-fps 120 --quit-after 7200 --path $repoRoot --script "res://tests/$($testFile.Name)" 2>&1)
    $testCode = $LASTEXITCODE
    $testOutput | ForEach-Object { Write-Output $_ }
    $testText = $testOutput -join [Environment]::NewLine
    if ($testCode -ne 0 -or $testText -match 'SCRIPT ERROR:|\bERROR:|FAIL:' -or $testText -notmatch 'checks, 0 failures') {
        $failed = 1
    }
}
exit $failed
