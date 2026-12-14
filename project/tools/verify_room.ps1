param([string]$Godot = "godot")
$ErrorActionPreference = "Stop"
$project = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$local = Join-Path $project "../.local/godot/Godot_v4.7.2-stable_win64_console.exe"
if ($Godot -eq "godot" -and (Test-Path -LiteralPath $local)) {
    $Godot = (Resolve-Path -LiteralPath $local).Path
}
$port = Get-Random -Minimum 33000 -Maximum 45000
$group = @()
foreach ($seat in 0,1,2) {
    $log = Join-Path $project ".godot/room-$seat.log"
    if (Test-Path -LiteralPath $log) { Clear-Content -LiteralPath $log }
    $mode = if ($seat -eq 0) { "--host" } else { "--join" }
    $params = @("--headless", "--path", ('"{0}"' -f $project), "--log-file", ('"{0}"' -f $log),
        "--script", "res://tests/check_room.gd", "--", $mode, "--port=$port")
    $process = Start-Process -FilePath $Godot -ArgumentList $params -WindowStyle Hidden -PassThru
    $group += [PSCustomObject]@{Process=$process; Log=$log}
    if ($seat -eq 0) {
        $until = [DateTime]::UtcNow.AddSeconds(40)
        do {
            Start-Sleep -Milliseconds 300
            if ($process.HasExited -or [DateTime]::UtcNow -gt $until) { throw "Room host failed. See $log" }
        } until ((Test-Path -LiteralPath $log) -and (Select-String -LiteralPath $log -SimpleMatch "ROOM_READY" -Quiet))
    }
}
$failed = $false
foreach ($item in $group) {
    if (-not $item.Process.WaitForExit(70000)) { throw "Timeout. See $($item.Log)" }
    $lines = Get-Content -LiteralPath $item.Log
    $lines | Select-Object -Last 8
    if ($item.Process.ExitCode -ne 0 -or ($lines -match "ERROR:") -or -not ($lines -match "PASS local room")) {
        $failed = $true
    }
}
if ($failed) { throw "Local room check failed" }
