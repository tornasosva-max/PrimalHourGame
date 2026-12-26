# Camp props in headless Blender (props.py). Writes src/shared/Modules/PropData.luau and pictures into out\
# Usage: .\build_props.ps1 all | export | render [names ...]
param([string]$Mode = 'all', [Parameter(ValueFromRemainingArguments = $true)][string[]]$Names)
$blender = $env:BLENDER_EXE
if (-not $blender) { $blender = (Get-ChildItem 'C:\Program Files\Blender Foundation\*\blender.exe' | Sort-Object FullName -Descending | Select-Object -First 1).FullName }
$log = Join-Path ([IO.Path]::GetTempPath()) "ph_props.log"
$list = @('-b', '--factory-startup', '--python', "`"$PSScriptRoot\props.py`"", '--', $Mode) + @($Names | Where-Object { $_ })
Start-Process -FilePath $blender -Wait -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError "$log.err" -ArgumentList $list
Get-Content $log, "$log.err" | Select-String -CaseSensitive 'Traceback|Error|  File|_OK' | ForEach-Object { $_.Line }
