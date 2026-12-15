[CmdletBinding()]
param([string]$GodotPath = $env:GODOT_BIN)
$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (-not $GodotPath) {
    $GodotPath = 'D:\PROJETOS\car-garage\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
    if (-not (Test-Path -LiteralPath $GodotPath)) { $GodotPath = (Get-Command godot -ErrorAction Stop).Source }
}
$buildOutput = & $GodotPath --headless --path $projectRoot --script res://tools/build_character_layers.gd 2>&1
$buildOutput | Write-Output
if ($LASTEXITCODE -ne 0 -or ($buildOutput -join "`n") -match 'SCRIPT ERROR:|Assertion failed|Parse Error') {
    throw 'Character layer build failed.'
}
# Godot's SVG rasterizer omits SVG text. Add the PNG legend with the native
# Windows drawing library; the SVG keeps selectable text for desktop editors.
Add-Type -AssemblyName System.Drawing
$guidePath = Join-Path $projectRoot 'assets/characters/templates/uv-regions.png'
$source = [Drawing.Image]::FromFile($guidePath)
$canvas = [Drawing.Bitmap]::new($source)
$source.Dispose()
$graphics = [Drawing.Graphics]::FromImage($canvas)
$font = [Drawing.Font]::new('Arial', 15, [Drawing.FontStyle]::Bold, [Drawing.GraphicsUnit]::Pixel)
$foreground = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255, 17, 44, 64))
$background = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(225, 255, 255, 255))
try {
    foreach ($label in @(
        @(20, 12, 'HEAD / HAIR'), @(650, 12, 'SHOES'), @(850, 12, 'SOLES'), @(840, 535, 'HANDS'),
        @(20, 540, 'TORSO / ARMS'), @(680, 775, 'TROUSERS'),
        @(275, 700, 'COLLAR'), @(275, 190, 'FACE'),
        @(275, 535, 'BACK'), @(275, 930, 'FRONT'),
        @(45, 730, 'SLEEVE'), @(490, 730, 'SLEEVE')
    )) {
        $size = $graphics.MeasureString($label[2], $font)
        $graphics.FillRectangle($background, [single]$label[0], [single]$label[1], $size.Width + 4, $size.Height + 2)
        $graphics.DrawString($label[2], $font, $foreground, [single]($label[0] + 2), [single]($label[1] + 1))
    }
    $graphics.Dispose()
    $canvas.Save($guidePath, [Drawing.Imaging.ImageFormat]::Png)
} finally {
    $graphics.Dispose()
    $font.Dispose()
    $foreground.Dispose()
    $background.Dispose()
    $canvas.Dispose()
}
Write-Output 'Labeled UV reference saved to assets/characters/templates/uv-regions.png'
