param([string]$GodotPath = $env:GODOT_BIN)
$ErrorActionPreference = 'Stop'
$runner = Join-Path $PSScriptRoot '../tools/run_tests.ps1'
$shell = (Get-Process -Id $PID).Path
foreach ($fixture in @('pass','assert','error','timeout','no_marker','exit')) {
    $arguments = @('-NoProfile','-File',$runner,'-Tests',"fixtures/runner_$fixture",'-Headless','-TimeoutSeconds','3')
    if ($GodotPath) { $arguments += @('-GodotPath', $GodotPath) }
    & $shell @arguments
    $expected = if ($fixture -eq 'pass') { 0 } else { 1 }
    if ($LASTEXITCODE -ne $expected) { throw "Runner self-test failed for $fixture (expected $expected, got $LASTEXITCODE)" }
}
Write-Output 'PASS: runner rejects assertions, engine errors, timeouts, missing markers and nonzero exits'
