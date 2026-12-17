#Requires -Version 5.1
param(
    [string]$GamePath = 'C:\Program Files (x86)\Steam\steamapps\common\Battlefield 1',
    [string]$FrostyDir = '.\FrostyModManager',
    [string]$OutDir = (Join-Path (Split-Path $PSScriptRoot -Parent) 'release'),
    [switch]$KeepProject
)
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$ErrorActionPreference = 'Stop'

try {
    $sdk = (Resolve-Path -LiteralPath $FrostyDir).Path
    if (!(Test-Path -LiteralPath (Join-Path $sdk 'FrostySdk.dll'))) {
        throw "Missing FrostySdk.dll in $sdk (requires Frosty Mod Manager 1.0.6.3)"
    }
    if (!(Test-Path -LiteralPath (Join-Path $GamePath 'Data'))) {
        throw "Invalid Battlefield 1 GamePath: $GamePath"
    }
    [void][IO.Directory]::CreateDirectory($OutDir)
    $OutDir = (Resolve-Path -LiteralPath $OutDir).Path

    $cfgPath = Join-Path $sdk 'offline-check.json'
    if (!(Test-Path -LiteralPath $cfgPath)) {
        [IO.File]::WriteAllText($cfgPath, '{}')
    }

    Set-Location -LiteralPath $sdk
    [Environment]::CurrentDirectory = $sdk
    foreach ($f in @('ThirdParty/Newtonsoft.Json.dll','FrostyHash.dll','FrostySdk.dll','Profiles/BF1SDK.dll','FrostyCore.dll','FrostyModSupport.dll','FrostyModManager.exe')) {
        [void][Reflection.Assembly]::LoadFrom((Join-Path $sdk $f))
    }
    [void][FrostySdk.ProfilesLibrary]::Initialize([FrostySdk.Profile[]]@())
    [void][FrostySdk.ProfilesLibrary]::Initialize('bf1')
    Add-Type -TypeDefinition 'using System;using System.Reflection;public class BfResolve{public static void Set(Assembly bf){AppDomain.CurrentDomain.AssemblyResolve+=(s,a)=>a.Name.Split((char)44)[0]=="EbxClasses"?bf:null;}}'
    [BfResolve]::Set([Reflection.Assembly]::LoadFrom((Join-Path $sdk 'Profiles/BF1SDK.dll')))
    [FrostySdk.TypeLibrary]::Initialize($true)

    $fs = [FrostySdk.FileSystem]::new($GamePath)
    foreach ($s in [FrostySdk.ProfilesLibrary]::Sources) { $fs.AddSource($s.Path, $s.SubDirs) }
    $fs.Initialize($null)
    $rm = [FrostySdk.Managers.ResourceManager]::new($fs); $rm.Initialize()
    $am = [FrostySdk.Managers.AssetManager]::new($fs, $rm); $am.Initialize($false, $null)
    if ($fs.Head -ne 1386013) { throw "Unexpected Battlefield 1 patch head: $($fs.Head) (expected 1386013)" }

    [Frosty.Core.App]::AssetManager = $am
    [Frosty.Core.App]::FileSystem = $fs
    [Frosty.Core.App]::ResourceManager = $rm
    [Frosty.Core.Config]::Load($cfgPath)
    [Frosty.Core.App]::PluginManager = [Frosty.Core.PluginManager]::new($null, [Frosty.Core.PluginManagerType]::Editor)

    $zhName = [string]::new([char[]]@(0x8FDE, 0x53D1, 0x7206, 0x70B8, 0x9A6C, 0x63D0, 0x5C3C))

    $proj = [Frosty.Core.FrostyProject]::new()
    $proj.ModSettings.Title = 'Repeating Explosive Martini-Henry (25-Round, 1.85s Reload)'
    $proj.ModSettings.Version = '1.0.0'
    $proj.ModSettings.Author = 'Afires'
    $proj.ModSettings.Category = 'Weapons'
    $proj.ModSettings.Description = 'Self-contained repeating explosive Martini-Henry: 25-round mag (x9), semi-auto (fltSingleFire), 1000 m/s velocity, 1.85s smooth single-cycle reload, tighter spread (0.15x hip / 0.08x ADS), -45% recoil (5.0 recovery), and 100-damage 3m/5m explosive payload. 5 EBX assets, all-map weaponsbundlecommon safe.'

    Add-Type -TypeDefinition 'public class TypeMatch{public static bool Is(object o,string name){return o!=null&&o.GetType().Name==name;}}'
    function Obj($a, $name) { $a.Objects | Where-Object { [TypeMatch]::Is($_, $name) } }
    function Fire($a) { (Obj $a SoldierWeaponData).WeaponFiring.Internal.PrimaryFire.Internal }
    function Asset($name) {
        $e = $am.GetEbxEntry([string]$name)
        if (!$e) { throw "Asset missing: $name" }
        $am.GetEbx($e, $false)
    }
    function Save-Asset($a) {
        $name = ([string]$a.RootObject.Name).ToLowerInvariant()
        $am.ModifyEbx($name, $a)
        Write-Output "Edit $name"
    }
    function Add-Internal($a, $o) {
        $o.SetInstanceGuid([FrostySdk.Ebx.AssetClassGuid]::new([int]-1))
        $a.AddObject($o, $false)
        [FrostySdk.Ebx.PointerRef]::new([object]$o)
    }

    # 1. Martini-Henry weapon firing & 1.85s smooth single-cycle 25-round reload
    $path = 'gameplay/weapons/singleaction/martinihenry/martinihenry'
    $a = Asset $path
    $primary = Fire $a
    if ($primary.Ammo.MagazineCapacity -ne 1 -or $primary.Ammo.NumberOfMagazines -ne 30 -or $primary.FireLogic.FireLogicType.ToString() -ne 'fltSingleFireWithBoltAction' -or [math]::Abs($primary.Shot.InitialSpeed.z - 440) -gt 0.1) {
        throw 'Unexpected vanilla Martini-Henry baseline'
    }
    $primary.Shot.InitialSpeed.z = [single]1000
    $primary.Shot.NumberOfBulletsPerBurst = 1
    $primary.Ammo.MagazineCapacity = 25
    $primary.Ammo.NumberOfMagazines = 9
    $primary.Ammo.StripperClipSize = -1

    $logic = $primary.FireLogic
    if ($logic.ReloadInfoArray.Count -ne 1 -or $logic.ReloadInfoArray[0].ReloadType.ToString() -ne 'rtMagazine') {
        throw 'Unexpected Martini-Henry reload layout'
    }
    $logic.FireLogicType = 'fltSingleFire'
    $logic.ClosedBolt = $false
    $logic.ForceReloadActionOnFireTrigger = $false
    $logic.HoldOffReloadUntilFireRelease = $false
    $logic.HoldOffReloadUntilZoomRelease = $false
    $logic.AlwaysAutoReload = $true
    $logic.OnlyReloadStripperClipSize = $false
    $logic.ReloadInfoIgnoreAmmoToFillMagCheck = $false
    (Obj $a SoldierWeaponData).WeaponFiring.Internal.ReloadWholeMags = $false

    $r = $logic.ReloadInfoArray[0]
    $r.MinAmmoCountInWeapon = -1
    $r.MaxAmmoCountInWeapon = -1
    $r.ReloadType = 'rtMagazine'
    $r.ReloadThreshold = [single]0.85
    $r.ReloadDelay = [single]0
    $r.BridgeDelay = [single]0
    $r.ReloadTime = [single]1.85
    $r.ReloadTimeBulletsLeft = [single]-1
    $r.PostReloadDelay = [single]0
    if ($r.ReloadTimerArray.Count -ne 4) { throw "Unexpected ReloadTimerArray count: $($r.ReloadTimerArray.Count)" }
    $r.ReloadTimerArray[0] = [single]0.55
    $r.ReloadTimerArray[1] = [single]1.4
    $r.ReloadTimerArray[2] = [single]1.75
    $r.ReloadTimerArray[3] = [single]1.85
    Save-Asset $a

    # 2 & 3. Infantry & Sniper UI unlock assets (25 x 9)
    foreach ($id in 'u_martinihenry', 'u_martinihenry_wep_longrange') {
        $ui = Asset ('gameplay/weapons/singleaction/martinihenry/' + $id)
        $wd = $ui.RootObject.WeaponData
        if ($wd.MagCapacity -ne 1 -or $wd.MagCount -ne 30 -or $ui.RootObject.NonStreamedBlueprint.External.FileGuid -ne $a.FileGuid) {
            throw "Variant mismatch: $id"
        }
        $wd.MagCapacity = 25
        $wd.MagCount = 9
        Save-Asset $ui
    }

    # 4. GunSway: tighter dispersion (0.15x hip / 0.08x ADS) and -45% recoil (5.0 recovery)
    $gun = Asset ($path + '_gunsway')
    if ((Obj $a SoldierWeaponData).WeaponFiring.Internal.WeaponSway.External.FileGuid -ne $gun.FileGuid) {
        throw 'Unexpected sway file'
    }
    $gd = Obj $gun GunSwayData
    if ($gd.Dispersion.Count -ne 24) { throw 'Unexpected dispersion table' }
    if ($gd.Recoil.Count -ne 6) { throw "Unexpected recoil table $($gd.Recoil.Count)" }

    $seen = New-Object 'System.Collections.Generic.HashSet[object]'
    function Set-SpreadOnce($item, [double]$scale) {
        if ($seen.Add($item)) {
            foreach ($field in 'MinAngle', 'MaxAngle', 'IncreasePerShot') {
                $item.$field = [single][math]::Round($item.$field * $scale, 4)
            }
        }
    }
    function Set-RecoilOnce($item, [double]$scale, [double]$dec) {
        if ($seen.Add($item)) {
            foreach ($field in 'RecoilAmplitudeMax','RecoilAmplitudeIncPerShot','HorizontalRecoilAmplitudeIncPerShotMin','HorizontalRecoilAmplitudeIncPerShotMax','HorizontalRecoilAmplitudeMax') {
                $item.$field = [single][math]::Round($item.$field * $scale, 4)
            }
            $item.RecoilAmplitudeDecreaseFactor = [single]$dec
        }
    }

    $rows = @('Stand', 'Crouch', 'Prone')
    $cats = @('BaseValue', 'Moving', 'Jumping', 'Sprinting')
    for ($stance = 0; $stance -lt 3; $stance++) {
        foreach ($zoom in 0, 1) {
            $state = @('NoZoom', 'Zoom')[$zoom]
            $scale = @(0.15, 0.08)[$zoom]
            for ($move = 0; $move -lt 4; $move++) {
                $category = $cats[$move]
                $slot = $stance * 8 + $zoom * 4 + $move
                $flat = $gd.Dispersion[$slot]
                $named = if ($gd.($rows[$stance]).$state.PSObject.Properties[$category]) { $gd.($rows[$stance]).$state.$category } else { $null }
                if ($move -lt 2 -and ($flat.MinAngle -ne $named.MinAngle -or $flat.MaxAngle -ne $named.MaxAngle)) {
                    throw "Spread mismatch at slot $slot"
                }
                Set-SpreadOnce $flat $scale
                if ($null -ne $named) { Set-SpreadOnce $named $scale }
            }
            $rslot = $stance * 2 + $zoom
            $rflat = $gd.Recoil[$rslot]
            $rnamed = $gd.($rows[$stance]).$state.Recoil
            if ($rflat.RecoilAmplitudeIncPerShot -ne $rnamed.RecoilAmplitudeIncPerShot) {
                throw "Recoil mismatch at slot $rslot"
            }
            Set-RecoilOnce $rflat 0.55 5.0
            Set-RecoilOnce $rnamed 0.55 5.0
        }
    }
    Save-Asset $gun

    # 5. Explosive .577/450 projectile (self-contained riflegrenade_frag payload: 100 blast, 3m/5m)
    $bulletAsset = Asset 'gameplay/weapons/common/bullets/martinihenry577_450'
    $bullet = Obj $bulletAsset BulletEntityData
    if ($bullet.Explosion.Type.ToString() -ne 'Null') { throw 'Unexpected base Martini-Henry round' }
    $fragExp = Obj (Asset 'gameplay/gadgets/medic/riflelauncher/riflegrenade_frag') VeniceExplosionEntityData
    if ($fragExp.BlastDamage -ne 100) { throw 'Unexpected grenade damage' }
    $fragExp.InnerBlastRadius = [single]3
    $fragExp.ShockwaveWindForce = Add-Internal $bulletAsset $fragExp.ShockwaveWindForce.Internal
    $bullet.Explosion = Add-Internal $bulletAsset $fragExp
    $bullet.TimeToArmExplosion = [single]0
    Save-Asset $bulletAsset

    $modPath = Join-Path $OutDir ($zhName + '.fbmod')
    $projPath = if ($KeepProject) { Join-Path $OutDir ($zhName + '.fbproject') } else { Join-Path $env:TEMP ("RepeatingMartini_" + [guid]::NewGuid().ToString('N') + '.fbproject') }
    $proj.Save($projPath, $true)
    $wr = [Frosty.Core.IO.FrostyModWriter]::new([IO.File]::Create($modPath), $null)
    try {
        $wr.WriteProject($proj, $false, [Threading.CancellationToken]::None)
    } finally {
        $wr.Dispose()
        if (!$KeepProject -and (Test-Path -LiteralPath $projPath)) {
            Remove-Item -LiteralPath $projPath -Force -ErrorAction SilentlyContinue
        }
    }

    $hash = (Get-FileHash -LiteralPath $modPath -Algorithm SHA256).Hash
    Write-Output "Exported: $modPath"
    Write-Output "SHA256:   $hash"
} catch {
    $_.Exception.ToString()
    $_.ScriptStackTrace
    exit 1
}
