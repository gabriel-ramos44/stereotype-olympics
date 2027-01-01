# Run from any directory. Each test gets its own Godot process and bounded log files.
[CmdletBinding()]
param(
    [string[]]$Tests = @(),
    [string]$GodotPath = $env:GODOT_BIN,
    [ValidateRange(1, 600)][int]$TimeoutSeconds = 60,
    [switch]$Headless
)
$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (-not $GodotPath) {
    $localEngine = 'D:\PROJETOS\car-garage\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
    if (Test-Path -LiteralPath $localEngine) { $GodotPath = $localEngine }
    else { $GodotPath = (Get-Command godot -ErrorAction Stop).Source }
}
$GodotPath = (Resolve-Path -LiteralPath $GodotPath).Path
$rendered = @('ui','faces','movement','mobility','pickup_visual','combat_polish','blockout','courtyard_art','india_haze','subway_visual','street_visual','street_crash_visual','street_vehicle_render','street_route_visual','street_dressing')
$rendered += @('kangaroo_visual', 'kangaroo_course_visual', 'kangaroo_performance', 'kangaroo_circuit_visual', 'kangaroo_water_performance')
$rendered += @('kangaroo_circuit_performance')
$rendered += @('catalog_visual')
$rendered += @('outfit_regions')
$rendered += @('settings')
$rendered += @('base15_proportions', 'base15_variants', 'explorer15_neck', 'explorer15_preview', 'surfer15_faces', 'kangaroo_grid')
# base15_materials only makes before/after pictures and needs a "before" run first.
$allTests = @(Get-ChildItem -LiteralPath (Join-Path $projectRoot 'tests') -Filter '*.gd' | Where-Object BaseName -ne 'base15_materials' | Sort-Object BaseName | Select-Object -ExpandProperty BaseName)
if ($Tests.Count -eq 0) {
    $Tests = if ($Headless) { @($allTests | Where-Object { $_ -notin $rendered }) } else { $allTests }
} elseif ($Headless -and @($Tests | Where-Object { $_ -in $rendered }).Count -gt 0) {
    throw 'Selected visual tests require rendering; omit -Headless.'
}
foreach ($name in $Tests) { if ($name -notmatch '^[a-z0-9_]+(?:/[a-z0-9_]+)?$' -or -not (Test-Path -LiteralPath (Join-Path $projectRoot "tests/$name.gd"))) { throw "Unknown test: $name" } }
function Read-RunningLog([string]$Path) {
    $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
    $reader = [IO.StreamReader]::new($stream)
    try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
}
function Test-GodotFailure([string]$Log) {
    if ($Log -match 'SCRIPT ERROR:|Assertion failed|Parse Error') { return $true }
    $lines = $Log -split "`n"
    for ($i = 0; $i -lt $lines.Length; $i++) {
        $line = $lines[$i].Trim()
        if ($line -notmatch '^ERROR:') { continue }
        # Known host restrictions, not gameplay errors. Still preserved in full logs.
        if ($line -match "^ERROR: Failed to open 'user://logs/" -or
            $line -eq 'ERROR: Failed to open log file for writing: user://logs/godot.log' -or
            $line -eq 'ERROR: Failed to read the root certificate store.') { continue }
        if ($line -eq 'ERROR: Condition "f.is_null()" is true.' -and $i + 1 -lt $lines.Length -and $lines[$i+1] -match '_save_to_cache') { continue }
        return $true
    }
    return $false
}
$failures = 0
foreach ($name in $Tests) {
    $logName = $name.Replace('/','-')
    $stdout = Join-Path $projectRoot "tests/run-$logName.stdout.log"
    $stderr = Join-Path $projectRoot "tests/run-$logName.stderr.log"
    $arguments = @('--path', ('"' + $projectRoot + '"'), '--script', ('"res://tests/' + $name + '.gd"'))
    if ($Headless -or ($name -notin $rendered -and $name -ne 'knife_step')) { $arguments = @('--headless') + $arguments }
    $process = Start-Process -FilePath $GodotPath -ArgumentList $arguments -WorkingDirectory $projectRoot -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
    # Windows PowerShell 5.1 only reports ExitCode when the handle was read while running.
    $null = $process.Handle
    try {
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $reason = ''
        while (-not $process.HasExited) {
            $errors = (Read-RunningLog $stderr)
            if ($errors -match 'SCRIPT ERROR:|Assertion failed|Parse Error|ERROR: Failed to (?:load|instantiate|parse)') { $reason = 'Godot script/resource error'; break }
            if ($clock.Elapsed.TotalSeconds -ge $TimeoutSeconds) { $reason = "timeout after ${TimeoutSeconds}s"; break }
            Start-Sleep -Milliseconds 100
            $process.Refresh()
        }
        if ($reason) {
            # The console executable may spawn the GUI engine. Stop only this process tree.
            try { $process.Kill($true) } catch { & taskkill /PID $process.Id /T /F 2>$null | Out-Null }
            $process.WaitForExit()
        } else { $process.WaitForExit() }
        $log = (Read-RunningLog $stdout) + "`n" + (Read-RunningLog $stderr)
        if (-not $reason -and (Test-GodotFailure $log)) { $reason = 'Godot script/resource error' }
        if (-not $reason -and $process.ExitCode -ne 0) { $reason = "exit code $($process.ExitCode)" }
        if (-not $reason -and $log -notmatch '(?m)^TEST_RESULT: PASS\s*$') { $reason = 'missing final success marker' }
        if ($reason) {
            $failures++
            Write-Output "FAIL $name ($reason). Logs: $stdout ; $stderr"
        } else { Write-Output ('PASS {0} ({1:N1}s)' -f $name, $clock.Elapsed.TotalSeconds) }
    } finally {
        if (-not $process.HasExited) {
            try { $process.Kill($true) } catch { & taskkill /PID $process.Id /T /F 2>$null | Out-Null }
            $process.WaitForExit()
        }
        $process.Dispose()
    }
}
Write-Output ("Results: {0} passed, {1} failed" -f ($Tests.Count - $failures), $failures)
if ($failures -gt 0) { exit 1 }
exit 0
