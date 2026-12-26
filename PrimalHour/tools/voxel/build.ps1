# Everything of the studded models again (v181):
#   1. Studio, Edit, places/Survival.rbxlx: require(game.ServerStorage.Build.Run.RunSkin).RecordAsync(), save the place
#   2. .\build.ps1            -> reads the blocks, makes every model, exports/RunVox*.glb + RunSkinData + PropSkinData
#   3. upload the .glb files, insert them into ServerStorage as Kit_RunVox<Kit>, PlaceSetup.RunAsync() installs them
# Pictures: .\look.ps1 HallLab:ai,PlaceBarn
$ErrorActionPreference = 'Stop'
& "$PSScriptRoot\..\props\build_props.ps1" dump
foreach ($m in 'extract', 'make', 'kits') { py "$PSScriptRoot\vox.py" $m; if ($LASTEXITCODE) { throw $m } }
# uploaded (v181): Things 132908070317241, HallsA 138838044933242, HallsB 130514823121561, Places 89003139185966
