param([string]$GodotPath = $env:GODOT_BIN, [switch]$Return, [switch]$Freeze)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $GodotPath) {
    $known = 'D:\PROJETOS\car-garage\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
    $GodotPath = if (Test-Path -LiteralPath $known) { $known } else { (Get-Command godot -ErrorAction Stop).Source }
}
$codeFile = Join-Path $root 'tests/run-room-code-27821.log'
if (Test-Path -LiteralPath $codeFile) { Remove-Item -LiteralPath $codeFile }
$processes = @()
# -Return tests players who leave and come back. -Freeze tests connections that go silent.
$roles = if ($Return -or $Freeze) { 'host','guest','leaver' } else { 'host','guest' }
$script = if ($Freeze) { 'tests/fixtures/room_freeze.gd' } elseif ($Return) { 'tests/fixtures/room_return.gd' } else { 'tests/fixtures/room_peer.gd' }
function Start-TestPeer($name, $arguments) {
    Start-Process -FilePath $GodotPath -ArgumentList $arguments -WorkingDirectory $root -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $root "tests/run-network-$name.stdout.log") `
        -RedirectStandardError (Join-Path $root "tests/run-network-$name.stderr.log")
}
try {
    $processes += Start-TestPeer 'server' (@('--headless','--script','tests/fixtures/room_server.gd','--','--room-server','--port=27821') + $(if ($Freeze) { '--limit=60','--stall' } else { '--limit=6' }))
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
    while ((Get-Content (Join-Path $root 'tests/run-network-server.stdout.log') -Raw -ErrorAction SilentlyContinue) -notmatch 'ROOM_SERVER_READY') {
        if ([DateTime]::UtcNow -ge $deadline -or $processes[0].HasExited) { throw 'Room server failed to start.' }
        Start-Sleep -Milliseconds 100
    }
    foreach ($role in $roles) {
        $processes += Start-TestPeer $role @('--headless','--script',$script,'--',"--role=$role", "`"--code-file=$codeFile`"")
    }
    Wait-Process -Id ($processes | Select-Object -Skip 1).Id -Timeout 290
    foreach ($role in $roles) {
        $stdout = Get-Content (Join-Path $root "tests/run-network-$role.stdout.log") -Raw
        $stderr = Get-Content (Join-Path $root "tests/run-network-$role.stderr.log") -Raw
        Write-Host $stdout
        if ($stdout -notmatch 'TEST_RESULT: PASS' -or $stderr -match 'SCRIPT ERROR:|Assertion failed|Parse Error') { throw "Network $role failed: $stderr" }
    }
    $stderr = Get-Content (Join-Path $root 'tests/run-network-server.stderr.log') -Raw
    if ($stderr -match 'SCRIPT ERROR:|Assertion failed|Parse Error') { throw "Network server failed: $stderr" }
    Write-Host 'TEST_RESULT: PASS'
} finally {
    foreach ($process in $processes) { if (-not $process.HasExited) { Stop-Process -Id $process.Id -ErrorAction SilentlyContinue } }
}
