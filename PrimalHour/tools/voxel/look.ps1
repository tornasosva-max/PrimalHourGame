# Studded models of the survival run. .\look.ps1 key:views,key:views [-Size 500] makes them again and draws a sheet (out\sheet.png)
param([Parameter(Position = 0)][string[]]$Jobs, [int]$Size = 480, [switch]$NoMake, [int]$Cols = 3)
$blender = $env:BLENDER_EXE
if (-not $blender) { $blender = (Get-ChildItem 'C:\Program Files\Blender Foundation\*\blender.exe' | Sort-Object FullName -Descending | Select-Object -First 1).FullName }
py -c "import sys; sys.path.insert(0, r'$PSScriptRoot'); import vox; vox.stud_png()"
if (-not $NoMake) { py "$PSScriptRoot\vox.py" make @($Jobs | ForEach-Object { $_.Split(':')[0] }) }
$log = Join-Path $PSScriptRoot 'out\preview.log'
Start-Process -FilePath $blender -Wait -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError "$log.err" -ArgumentList (@('-b', '--factory-startup', '--python', "`"$PSScriptRoot\preview.py`"", '--', $Size) + $Jobs)
Get-Content $log, "$log.err" | Select-String -CaseSensitive 'Traceback|Error|  File|_OK' | ForEach-Object { $_.Line }
$list = @(); foreach ($j in $Jobs) { $k, $v = $j.Split(':'); if (-not $v) { $v = 'a' }; foreach ($c in $v.ToCharArray()) { $list += "$PSScriptRoot\out\${k}_$c.png" } }
py -c "import sys; from PIL import Image; a=[Image.open(p).convert('RGB') for p in sys.argv[3:]]; c=min(int(sys.argv[2]),len(a)); w,h=a[0].size; r=-(-len(a)//c); S=Image.new('RGB',(w*c,h*r)); [S.paste(x,(i%c*w,i//c*h)) for i,x in enumerate(a)]; S.save(sys.argv[1])" "$PSScriptRoot\out\sheet.png" $Cols @list
