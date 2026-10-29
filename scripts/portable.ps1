[CmdletBinding()]
param([switch]$SkipBuild)
# Stages dist\LuminAMI-portable (LuminAMI.exe + Export.bat) and zips it. The folder needs no install:
# Export.bat keeps the drivers, the driver choice and every export next to itself.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $SkipBuild) { & (Join-Path $root 'build.ps1') -Test }
$staging = Join-Path $root 'dist\LuminAMI-portable'
New-Item -ItemType Directory -Path $staging -Force | Out-Null
# Only these two files are replaced; exports already made inside the folder are left alone.
$files = @((Join-Path $root 'build\LuminAMI.exe'), (Join-Path $root 'portable\Export.bat'), (Join-Path $root 'portable\Import.bat'))
Copy-Item -LiteralPath $files -Destination $staging -Force
# The repo's portable folder is also copy-and-paste ready, so it gets the same exe (git-ignored).
Copy-Item -LiteralPath (Join-Path $root 'build\LuminAMI.exe') -Destination (Join-Path $root 'portable') -Force
# The ZIP holds one LuminAMI-portable folder, so extracting it never scatters loose files into Downloads.
$zipStage = Join-Path $root 'dist\zip-stage'
Remove-Item -LiteralPath $zipStage -Recurse -Force -ErrorAction SilentlyContinue
$zipFolder = Join-Path $zipStage 'LuminAMI-portable'
New-Item -ItemType Directory -Path $zipFolder -Force | Out-Null
Copy-Item -LiteralPath $files -Destination $zipFolder -Force
$archive = Join-Path $root 'dist\LuminAMI-portable.zip'
Compress-Archive -LiteralPath $zipFolder -DestinationPath $archive -Force
Remove-Item -LiteralPath $zipStage -Recurse -Force
$hash = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Output "Portable folder: $staging"
Write-Output "Portable ZIP: $archive"
Write-Output "SHA256: $hash"
