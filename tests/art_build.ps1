param([string]$GodotPath = $env:GODOT_BIN)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (-not $GodotPath) { $GodotPath = 'D:\PROJETOS\car-garage\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe' }
$art = [IO.Path]::GetFullPath((Join-Path $root 'scenes/environment/courtyard_art.tscn'))
$backup = $art + '.build-test-backup'
if (-not $art.StartsWith($root + [IO.Path]::DirectorySeparatorChar) -or -not $backup.StartsWith($root + [IO.Path]::DirectorySeparatorChar)) { throw 'Invalid build test paths' }
if (Test-Path -LiteralPath $backup) { throw 'Existing build test backup; restore it before running again' }
$expected = (Get-FileHash -LiteralPath $art).Hash
function Invoke-ArtBuild {
    $log = Join-Path $root 'tests/art-build-test.log'
    & $GodotPath --headless --path $root --quit-after 5 --script tools/build_courtyard_art.gd *> $log
    if ($LASTEXITCODE -ne 0 -or (Get-Content -LiteralPath $log -Raw) -match 'SCRIPT ERROR:|ERROR: Failed to (?:load|parse)|Could not save') { throw "Art build failed; see $log" }
    if (-not (Test-Path -LiteralPath $art) -or (Get-FileHash -LiteralPath $art).Hash -ne $expected) { throw 'Art build is not byte-for-byte reproducible' }
}
Push-Location $root
try {
    Invoke-ArtBuild
    Move-Item -LiteralPath $art -Destination $backup
    Invoke-ArtBuild
    Write-Output 'PASS: identical scene after rebuild and regeneration with output absent'
} finally {
    if (Test-Path -LiteralPath $backup) {
        Copy-Item -LiteralPath $backup -Destination $art -Force
        Remove-Item -LiteralPath $backup
    }
    Pop-Location
}
