# Brief 019: exports the Windows build and zips it as
# build/TrenchSim-<yyyy-mm-dd>-<short git hash>.zip (build/ is gitignored).
# Needs the Godot 4.7.2 export templates installed for the editor in Godot/.
# Run from anywhere: powershell -ExecutionPolicy Bypass -File tools/build_windows.ps1
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$godot = Join-Path $root "Godot/Godot_v4.7.2-stable_win64_console.exe"
if (-not (Test-Path $godot)) { throw "Godot console executable not found: $godot" }
$hash = (git rev-parse --short HEAD).Trim()
if ($LASTEXITCODE -ne 0) { throw "git rev-parse failed" }
$id = "{0}-{1}" -f (Get-Date -Format "yyyy-MM-dd"), $hash
$name = "TrenchSim-$id"

$build = Join-Path $root "build"
$stage = Join-Path $build "stage"
$zip = Join-Path $build "$name.zip"
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force $stage | Out-Null
if (Test-Path $zip) { Remove-Item -Force $zip }

Copy-Item -Force (Join-Path $PSScriptRoot "windows_export_preset.cfg") (Join-Path $root "export_presets.cfg")
$idFile = Join-Path $root "build_id.txt"
[System.IO.File]::WriteAllText($idFile, $id)
try {
	& $godot --headless --path $root --export-release "Windows Desktop" (Join-Path $stage "TrenchSim.exe")
	$code = $LASTEXITCODE
} finally {
	Remove-Item -Force $idFile -ErrorAction SilentlyContinue
}
if ($code -ne 0 -or -not (Test-Path (Join-Path $stage "TrenchSim.exe")) -or -not (Test-Path (Join-Path $stage "TrenchSim.pck"))) {
	throw "Export failed (exit code $code)"
}

# One top-level folder in the zip, so unzipping does not scatter files.
$folder = Join-Path $build $name
if (Test-Path $folder) { Remove-Item -Recurse -Force $folder }
Rename-Item $stage $name
# Windows' own tar (bsdtar) writes a zip with forward-slash paths.
& "$env:SystemRoot\System32\tar.exe" -a -c -f $zip -C $build $name
if ($LASTEXITCODE -ne 0) { throw "Zipping failed" }
Remove-Item -Recurse -Force $folder
$size = (Get-Item $zip).Length / 1MB
Write-Host ("Built {0} ({1:N0} MB), build id {2}" -f $zip, $size, $id)
