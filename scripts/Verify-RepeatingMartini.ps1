#Requires -Version 5.1
param(
    [string]$ModPath = '',
    [string]$FrostyDir = '.\FrostyModManager',
    [string]$GamePath = ''
)
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$ErrorActionPreference = 'Stop'

try {
    if ([string]::IsNullOrWhiteSpace($ModPath)) {
        $zhName = [string]::new([char[]]@(0x8FDE, 0x53D1, 0x7206, 0x70B8, 0x9A6C, 0x63D0, 0x5C3C))
        $ModPath = Join-Path (Join-Path (Split-Path $PSScriptRoot -Parent) 'release') ($zhName + '.fbmod')
    }
    $ModPath = (Resolve-Path -LiteralPath $ModPath).Path
    $sdk = (Resolve-Path -LiteralPath $FrostyDir).Path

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
    Add-Type -TypeDefinition 'public class TypeMatch{public static bool Is(object o,string name){return o!=null&&o.GetType().Name==name;}}'
    function Obj($a, $name) { $a.Objects | Where-Object { [TypeMatch]::Is($_, $name) } }
    function Fire($a) { (Obj $a SoldierWeaponData).WeaponFiring.Internal.PrimaryFire.Internal }
    function Check($cond, $label) {
        if (!$cond) { throw "FAIL: $label" }
        Write-Output "PASS $label"
    }

    $mod = [Frosty.Core.Mod.FrostyMod]::new($ModPath)
    Check ($mod.NewFormat) 'Frosty NewFormat .fbmod'
    Check ($mod.ModDetails.Title -like '*Martini-Henry*') "ModDetails.Title ($($mod.ModDetails.Title))"
    Check ($mod.ModDetails.Version -eq '1.0.0' -and $mod.ModDetails.Author -eq 'Afires') 'ModDetails Version=1.0.0 Author=Afires'

    $buf = [IO.File]::ReadAllBytes($ModPath)
    $toc = [BitConverter]::ToInt32($buf, 12)
    $num = [BitConverter]::ToInt32($buf, 20)
    Check ($num -eq 5) "Exactly 5 packed EBX resources (got $num)"

    $byName = @{}
    for ($k = 0; $k -lt $num; $k++) {
        $off = [BitConverter]::ToInt32($buf, $toc + 16 * $k) + $toc + 16 * $num
        $len = [BitConverter]::ToInt32($buf, $toc + 16 * $k + 8)
        $cas = [FrostySdk.IO.CasReader]::new([IO.MemoryStream]::new($buf[$off..($off + $len - 1)]), $null)
        $raw = $cas.Read(); $cas.Dispose()
        $ebx = [FrostySdk.IO.EbxReader]::CreateReader([IO.MemoryStream]::new($raw), $null, $false)
        $asset = [FrostySdk.IO.EbxReader].GetMethod('ReadAsset').MakeGenericMethod([FrostySdk.IO.EbxAsset]).Invoke($ebx, @())
        $ebx.Dispose()
        $byName[([string]$asset.RootObject.Name).ToLowerInvariant()] = $asset
    }

    $expectedNames = @(
        'gameplay/weapons/singleaction/martinihenry/martinihenry',
        'gameplay/weapons/singleaction/martinihenry/u_martinihenry',
        'gameplay/weapons/singleaction/martinihenry/u_martinihenry_wep_longrange',
        'gameplay/weapons/singleaction/martinihenry/martinihenry_gunsway',
        'gameplay/weapons/common/bullets/martinihenry577_450'
    )
    foreach ($en in $expectedNames) { Check ($byName.ContainsKey($en)) "Packed asset present: $en" }

    $mh = $byName['gameplay/weapons/singleaction/martinihenry/martinihenry']
    $wf = (Obj $mh SoldierWeaponData).WeaponFiring.Internal
    $f = $wf.PrimaryFire.Internal
    $r = $f.FireLogic.ReloadInfoArray[0]
    Check ([math]::Abs($f.Shot.InitialSpeed.z - 1000) -lt 0.01 -and $f.Shot.NumberOfBulletsPerBurst -eq 1) 'Muzzle velocity 1000 m/s, 1 bullet per burst'
    Check ($f.FireLogic.FireLogicType.ToString() -eq 'fltSingleFire' -and $f.FireLogic.RateOfFire -eq 900) 'Semi-auto fltSingleFire at 900 RPM'
    Check ($f.Ammo.MagazineCapacity -eq 25 -and $f.Ammo.NumberOfMagazines -eq 9 -and $f.Ammo.StripperClipSize -eq -1) 'Magazine 25 x 9 (25/200 HUD)'
    Check (!$f.FireLogic.ClosedBolt -and !$f.FireLogic.ForceReloadActionOnFireTrigger -and !$f.FireLogic.HoldOffReloadUntilFireRelease -and !$f.FireLogic.HoldOffReloadUntilZoomRelease -and !$wf.ReloadWholeMags -and $f.FireLogic.AlwaysAutoReload) 'No bolt-lock or force-reload-after-shot'
    Check ($f.FireLogic.ReloadInfoArray.Count -eq 1 -and $r.ReloadType.ToString() -eq 'rtMagazine' -and $r.ReloadTimerArray.Count -eq 4 -and [math]::Abs($r.ReloadTime - 1.85) -lt 0.0001 -and [math]::Abs($r.ReloadDelay) -lt 0.0001 -and [math]::Abs($r.PostReloadDelay) -lt 0.0001 -and [math]::Abs($r.ReloadThreshold - 0.85) -lt 0.0001 -and [math]::Abs($r.ReloadTimerArray[0] - 0.55) -lt 0.0001 -and [math]::Abs($r.ReloadTimerArray[1] - 1.4) -lt 0.0001 -and [math]::Abs($r.ReloadTimerArray[2] - 1.75) -lt 0.0001 -and [math]::Abs($r.ReloadTimerArray[3] - 1.85) -lt 0.0001) 'Single-cycle rtMagazine 1.85s reload (0.55/1.4/1.75/1.85)'

    foreach ($uid in 'gameplay/weapons/singleaction/martinihenry/u_martinihenry', 'gameplay/weapons/singleaction/martinihenry/u_martinihenry_wep_longrange') {
        $ui = $byName[$uid].RootObject
        Check ($ui.NonStreamedBlueprint.External.FileGuid -eq $mh.FileGuid -and $ui.WeaponData.MagCapacity -eq 25 -and $ui.WeaponData.MagCount -eq 9) "UI $uid 25 x 9 linked"
    }

    $sway = $byName['gameplay/weapons/singleaction/martinihenry/martinihenry_gunsway']
    $gd = Obj $sway GunSwayData
    Check ($wf.WeaponSway.External.FileGuid -eq $sway.FileGuid -and $gd.Dispersion.Count -eq 24 -and $gd.Recoil.Count -eq 6) 'GunSway linked (24 dispersion, 6 recoil)'
    $cats = @('BaseValue', 'Moving', 'Jumping', 'Sprinting')
    foreach ($i in 0..2) {
        $row = @('Stand', 'Crouch', 'Prone')[$i]
        foreach ($j in 0..1) {
            $z = @('NoZoom', 'Zoom')[$j]
            $scale = @(0.15, 0.08)[$j]
            foreach ($k in 0..3) {
                $part = $cats[$k]
                $table = $gd.Dispersion[($i * 8 + $j * 4 + $k)]
                if ($j -eq 0) {
                    if ($k -eq 0) { $sMin = 2.5 - 0.5 * $i; $sMax = 3.5 - 0.5 * $i; $sInc = 1 }
                    elseif ($k -eq 1) { $sMin = 4.0 - 0.5 * $i; $sMax = 5.0 - 0.5 * $i; $sInc = 1 }
                    elseif ($k -eq 2) { $sMin = 5; $sMax = 5; $sInc = 0 }
                    else { $sMin = 4; $sMax = 5; $sInc = 0 }
                } else {
                    if ($k -eq 0) { $sMin = 0; $sMax = 2; $sInc = 0 }
                    elseif ($k -eq 1) { $sMin = 1; $sMax = 3; $sInc = 0 }
                    elseif ($k -eq 2) { $sMin = 3; $sMax = 3; $sInc = 0 }
                    else { $sMin = 4; $sMax = 5; $sInc = 0 }
                }
                $min = [math]::Round($sMin * $scale, 4); $max = [math]::Round($sMax * $scale, 4); $inc = [math]::Round($sInc * $scale, 4)
                if ([math]::Abs($min - $table.MinAngle) -gt 0.0001 -or [math]::Abs($max - $table.MaxAngle) -gt 0.0001 -or [math]::Abs($inc - $table.IncreasePerShot) -gt 0.0001) {
                    throw "FAIL: spread flat $row $z $part"
                }
                if ($gd.$row.$z.PSObject.Properties[$part]) {
                    $record = $gd.$row.$z.$part
                    if ($i -eq 0 -and $j -eq 1 -and $k -eq 3) { $nMin = 0.24; $nMax = 0.24; $nInc = 0 } else { $nMin = $min; $nMax = $max; $nInc = $inc }
                    if ([math]::Abs($nMin - $record.MinAngle) -gt 0.0001 -or [math]::Abs($nMax - $record.MaxAngle) -gt 0.0001 -or [math]::Abs($nInc - $record.IncreasePerShot) -gt 0.0001) {
                        throw "FAIL: spread named $row $z $part"
                    }
                }
            }
            $rflat = $gd.Recoil[($i * 2 + $j)]
            $rnamed = $gd.$row.$z.Recoil
            foreach ($rv in $rflat, $rnamed) {
                if ([math]::Abs($rv.RecoilAmplitudeMax - 5.5) -gt 0.0001 -or [math]::Abs($rv.RecoilAmplitudeIncPerShot - 5.5) -gt 0.0001 -or [math]::Abs($rv.HorizontalRecoilAmplitudeIncPerShotMin + 0.55) -gt 0.0001 -or [math]::Abs($rv.HorizontalRecoilAmplitudeIncPerShotMax - 0.55) -gt 0.0001 -or [math]::Abs($rv.HorizontalRecoilAmplitudeMax - 5.5) -gt 0.0001 -or [math]::Abs($rv.RecoilAmplitudeDecreaseFactor - 5.0) -gt 0.0001) {
                    throw "FAIL: recoil $row $z"
                }
            }
        }
    }
    Write-Output 'PASS all 24 dispersion slots (0.15x/0.08x) and 6 recoil tables (0.55x / 5.0 recovery)'

    $round = $byName['gameplay/weapons/common/bullets/martinihenry577_450']
    $b = Obj $round BulletEntityData
    $exp = $b.Explosion.Internal
    Check ($f.Shot.ProjectileData.External.FileGuid -eq $round.FileGuid -and $b.Explosion.Type.ToString() -eq 'Internal' -and $exp.BlastDamage -eq 100 -and $exp.InnerBlastRadius -eq 3 -and $exp.BlastRadius -eq 5 -and $b.TimeToArmExplosion -eq 0 -and $exp.DetonationEffect.External.FileGuid -eq 'f2f3e792-f0f9-4f27-827b-539f122ac3b3' -and $exp.ShockwaveWindForce.Type.ToString() -eq 'Internal') 'Explosive .577/450 bullet (100 blast, 3m/5m, instant arm, frag FX)'

    if (![string]::IsNullOrWhiteSpace($GamePath)) {
        $fs = [FrostySdk.FileSystem]::new($GamePath)
        foreach ($s in [FrostySdk.ProfilesLibrary]::Sources) { $fs.AddSource($s.Path, $s.SubDirs) }
        $fs.Initialize($null)
        $rm = [FrostySdk.Managers.ResourceManager]::new($fs); $rm.Initialize()
        $am = [FrostySdk.Managers.AssetManager]::new($fs, $rm); $am.Initialize($false, $null)
        foreach ($en in $expectedNames) {
            $base = $am.GetEbx($am.GetEbxEntry($en), $false)
            Check ($byName[$en].FileGuid -eq $base.FileGuid) "FileGuid matches vanilla $en"
        }
    }

    $hash = (Get-FileHash -LiteralPath $ModPath -Algorithm SHA256).Hash
    Write-Output "SHA256: $hash"
    Write-Output 'ALL CHECKS PASSED'
} catch {
    $_.Exception.ToString()
    $_.ScriptStackTrace
    exit 1
}
