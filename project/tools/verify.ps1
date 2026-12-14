param([string]$Godot = "godot")
$ErrorActionPreference = "Stop"
$project = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$localEditor = Join-Path $project "../.local/godot/Godot_v4.7.2-stable_win64_console.exe"
if ($Godot -eq "godot" -and (Test-Path -LiteralPath $localEditor)) {
    $Godot = $localEditor
}
function Invoke-GameCheck {
    param([string[]]$Arguments)
    $output = & $Godot --headless --path $project --log-file "$project/.godot/check.log" @Arguments 2>&1
    $code = $LASTEXITCODE
    $output | Select-Object -Last 22
    if ($code -ne 0 -or ($output -match "ERROR:")) {
        throw "Godot check failed: $Arguments"
    }
}
Invoke-GameCheck -Arguments @("--import")
Invoke-GameCheck -Arguments @("--script", "res://tests/check_rounds.gd")
Invoke-GameCheck -Arguments @("--script", "res://tests/check_pedestrians.gd")
foreach ($route in "bay", "marina", "north", "west", "east", "arcades", "garden", "mall", "grocer") {
    Write-Output "Checking $route"
    Invoke-GameCheck -Arguments @("--fixed-fps", "60", "--script", "res://tests/check_bay.gd", "--", "--$route")
}
