param(
    [Parameter(Mandatory)][ValidatePattern('^[a-z][a-z0-9_]*$')][string]$Id,
    [ValidateSet('new','inspect','build','check','review','reference')][string]$Mode='check',
    [string]$Source, [ValidateSet('short','long')][string]$Profile='long',
    [string]$Godot=$env:GODOT_BIN
)
$ErrorActionPreference='Stop'
if (!$Godot) {
    $binary=Get-Command godot -ErrorAction SilentlyContinue
    if ($binary) { $Godot=$binary.Source }
    else { $Godot='D:/PROJETOS/car-garage/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe' }
}
if (!(Test-Path -LiteralPath $Godot)) { throw 'Set GODOT_BIN to the Godot console executable.' }
function Invoke-CharacterStage($Script,$Expected,[switch]$Render,[string[]]$Extra=@()) {
    $flags=if ($Render) { @('--resolution','1000x360') } else { @('--headless','--log-file',".godot/$Id-pipeline.log") }
    if ($Mode -eq 'reference') { $flags=@('--resolution','1600x600') }
    if ($Script -eq 'tests/explorer15_neck') { $flags=@('--resolution','1440x240') }
    if ($Script -eq 'tests/surfer15_faces') { $flags=@('--resolution','1040x480') }
    $output=& $Godot @flags --quit-after 600 --script "$Script.gd" -- $Id @Extra 2>&1
    if ($LASTEXITCODE -or !($output -match $Expected) -or ($output -match 'SCRIPT ERROR|Assertion failed|SHADER ERROR|^ERROR: (?!Failed to read the root certificate store)')) {
        $output | Select-Object -First 25 | Out-Host
        throw "Failed $Script"
    }
    $output | Select-String $Expected | ForEach-Object { $_.Line }
}
Push-Location "$PSScriptRoot/.."
try {
    if ($Mode -eq 'reference') {
        $Id='base15'
        Invoke-CharacterStage tools/character_review 'REVIEW base15' -Render
        return
    }
    if ($Mode -eq 'new') {
        $target="assets/characters/${Id}_source.glb"
        $recipe="tools/characters/$Id.json"
        foreach ($file in $target,$recipe,"assets/characters/$Id.tscn","assets/characters/appearances/$Id.res","assets/characters/$Id.scn") {
            if (Test-Path -LiteralPath $file) { throw "Already exists $file" }
        }
        if (!$Source -or [IO.Path]::GetExtension($Source) -ne '.glb' -or !(Test-Path -LiteralPath $Source -PathType Leaf)) { throw 'Provide -Source <absolute GLB path>' }
        [IO.File]::Copy((Resolve-Path -LiteralPath $Source).Path,(Join-Path $PWD $target),$false)
        try {
            Invoke-CharacterStage tools/build_character '^HY3D' -Extra @('inspect')
        } catch {
            Remove-Item -LiteralPath $target
            throw
        }
        [ordered]@{profile=$Profile;paint='plain';hair='side_part';hair_tint='906443';height=3.8;width=1;depth=1;yaw=0
            colors=[ordered]@{skin='e99a5f';brows='694227';shirt='378590';pants='495874';boots='704128'}
        } | ConvertTo-Json | Set-Content -LiteralPath $recipe -Encoding ascii
        Write-Output "Created $recipe"
        return
    }
    if ($Mode -eq 'inspect') {
        Invoke-CharacterStage tools/build_character '^HY3D' -Extra @('inspect')
        return
    }
    if ($Mode -eq 'build') { Invoke-CharacterStage tools/build_character '^BUILT' }
    if ($Mode -ne 'review') {
        Invoke-CharacterStage tests/base15_library '^PASS '
        Invoke-CharacterStage tests/explorer15_neck 'PASS: neckline' -Render
        Invoke-CharacterStage tests/surfer15_faces 'Independent expressions' -Render
    }
    Invoke-CharacterStage tools/character_review '^REVIEW' -Render
    Write-Output "tests/$Id-review.png"
} finally { Pop-Location }



