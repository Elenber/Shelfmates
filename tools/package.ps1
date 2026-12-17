# Builds the archive for playtesters: build\Shelfmates-test-<version>.zip
# Usage: powershell -ExecutionPolicy Bypass -File tools\package.ps1 -Godot <path to the Godot console exe>
param([string]$Godot = 'godot')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$line = Select-String -Path "$root\project.godot" -Pattern '^config/version="(.+)"'
$version = $line.Matches[0].Groups[1].Value
$dir = "$root\build\test"
$zip = "$root\build\Shelfmates-test-$version.zip"

if (Test-Path $dir) { Remove-Item $dir -Recurse -Force }
New-Item -ItemType Directory -Force $dir | Out-Null
& $Godot --headless --path $root --export-release Windows "$dir\Shelfmates.exe" | Select-String 'ERROR'
if (-not (Test-Path "$dir\Shelfmates.exe")) { throw 'Export failed' }
& $Godot --headless --path $root -s tools/licenses.gd -- "$dir\LICENSES.txt" | Out-Null
if (-not (Test-Path "$dir\LICENSES.txt")) { throw 'License file was not written' }
Copy-Item "$root\docs\tester-readme.txt" "$dir\README.txt"
Compress-Archive -Path "$dir\*" -DestinationPath $zip -Force
Copy-Item "$dir\Shelfmates.exe" "$root\build\Shelfmates.exe" -Force
Get-Item $zip | Select-Object Name, Length
