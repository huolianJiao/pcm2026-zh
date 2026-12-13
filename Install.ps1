param(
 [Parameter(Mandatory=$true)][string]$GamePath,
 [ValidateSet('Install','Check','Uninstall','Recover','Repair')][string]$Mode='Install',
 [string]$PayloadPath
)
$ErrorActionPreference='Stop'
if(!$PayloadPath){
 $PayloadPath=Join-Path $PSScriptRoot 'build\payload'
 if(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'payload\manifest.json')){
  $PayloadPath=Join-Path $PSScriptRoot 'payload'
 }
}
Set-StrictMode -Version Latest
function Hash([string]$p) {
 $s=[IO.File]::OpenRead($p);$a=[Security.Cryptography.SHA256]::Create()
 try {([BitConverter]::ToString($a.ComputeHash($s))).Replace('-','').ToLowerInvariant()}
 finally {$s.Dispose();$a.Dispose()}
}
function Plain([string]$path) {
 $p=[IO.Path]::GetFullPath($path)
 while($p){
  if(Test-Path -LiteralPath $p){if(([IO.File]::GetAttributes($p) -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw ('Linked/junction path unsupported: '+$p)}}
  $parent=[IO.Path]::GetDirectoryName($p);if($p -eq $parent){break};$p=$parent
 }
}
function Current([string]$p) {if(Test-Path -LiteralPath $p){Hash $p}else{'absent'}}
function AtomicCopy([string]$source,[string]$dest,[string]$expected,[string]$previous='') {
 Plain $source;Plain $dest
 if((Hash $source) -ne $expected){throw ('Source hash mismatch: '+$source)}
 $temp=$dest+'.pcm26-'+[Guid]::NewGuid().ToString('N')+'.tmp'
 [IO.File]::Copy($source,$temp,$false)
 try {
 $f=[IO.File]::Open($temp,[IO.FileMode]::Open,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try {$f.Flush($true)} finally {$f.Dispose()}
 if((Hash $temp) -ne $expected){throw 'Staged file hash mismatch'}
 if($previous -and (Current $dest) -ne $previous){throw ('Target changed before replacement: '+$dest)}
 if(Test-Path -LiteralPath $dest){[IO.File]::Replace($temp,$dest,[NullString]::Value)}else{[IO.File]::Move($temp,$dest)}
 if((Hash $dest) -ne $expected){throw ('Target hash mismatch: '+$dest)}
 } finally {if([IO.File]::Exists($temp)){[IO.File]::Delete($temp)}}
}
function AtomicJson($object,[string]$dest) {
 Plain $dest;$temp=$dest+'.'+[Guid]::NewGuid().ToString('N')+'.tmp'
 [IO.File]::WriteAllText($temp,($object | ConvertTo-Json -Depth 12),[Text.UTF8Encoding]::new($false))
 $f=[IO.File]::Open($temp,[IO.FileMode]::Open,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try {$f.Flush($true)} finally {$f.Dispose()}
 if(Test-Path -LiteralPath $dest){[IO.File]::Replace($temp,$dest,[NullString]::Value)}else{[IO.File]::Move($temp,$dest)}
}
function Closed {if(Get-Process -Name 'PCM-Win64-Shipping','PCM' -ErrorAction SilentlyContinue){throw 'Save and close PCM2026 first'}}
# Only this verified overlay has the following uncompressed OfficialLocal entry.
# Keep profile changes separate from the game transaction, after commit only.
function Sync-DefaultDatabase {
 if($m.sha256 -ne '057e8bf8d1d9b8115f8bbf1994eccbd04d53fa8f782e3d4736f080a986330a49'){
  Write-Host '当前汉化包未适配默认语言库修复，已跳过。'
  return
 }
 $stock='f4ca491217d7390b9d16b5be88eb5bc22bcc137c89eab48bab76389d9ba7b7af'
 $translated='e35fd8e8d04625d939a3a57a45a900c8cb1cd26e1b3ffc805ebd19e873246dfe'
 $stage=$null
 try {
  if(!$env:APPDATA -or ![IO.Path]::IsPathRooted($env:APPDATA)){throw '找不到当前用户的 AppData 目录'}
  $root=Join-Path $env:APPDATA 'Pro Cycling Manager 2026'
  $db=Join-Path $root 'Mod\Default\OfficialLocal.cdb'
  $saved=Join-Path $root 'PCM26-ZH-Backup-26869579\OfficialLocal.original.cdb'
  Plain $db
  $found=Current $db
  if($found -eq 'absent'){Write-Host '默认语言库尚未生成，保留游戏首次启动时的初始化流程。';return}
  if($found -notin @($translated,$stock)){
   Write-Host ('默认语言库版本未知，可能经过自定义修改，已保留原文件。请核对 '+$db)
   return
  }
  if($Mode -eq 'Uninstall'){
   Plain $saved
   if($found -ne $translated -or (Current $saved) -eq 'absent'){return}
   if((Current $saved) -ne $stock){throw '原版语言库备份校验失败'}
   Closed
   AtomicCopy $saved $db $stock $translated
   Write-Host '默认语言库已恢复为修复前的原版，备份已保留。'
   return
  }
  if($found -eq $translated){Write-Host '默认语言库已是中文，未重复写入。';return}
  if($Mode -eq 'Check'){Write-Host '默认语言库仍是原版，选车队时可能显示丹麦语。请退出游戏后点击“自动修复”。';return}
  Closed
  if(([IO.File]::GetAttributes($db) -band [IO.FileAttributes]::ReadOnly) -ne 0){throw '默认语言库为只读，请确认文件属性后重试'}
  Plain $saved
  [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($saved)) | Out-Null
  if((Current $saved) -eq 'absent'){AtomicCopy $db $saved $stock 'absent'}
  if((Current $saved) -ne $stock){throw '原版语言库备份校验失败，已停止覆盖'}
  $reader=[IO.BinaryReader]::new([IO.File]::OpenRead($pak))
  try {
   $reader.BaseStream.Position=1458558
   $bytes=$reader.ReadBytes(1453323)
  } finally {$reader.Dispose()}
  $stage=$saved+'.'+[Guid]::NewGuid().ToString('N')+'.tmp'
  $stream=[IO.File]::Open($stage,[IO.FileMode]::CreateNew)
  try {$stream.Write($bytes,0,$bytes.Length)} finally {$stream.Dispose()}
  Closed
  AtomicCopy $stage $db $translated $stock
  Write-Host ('默认语言库已修复并校验。原版备份位于 '+$saved)
 } catch {
  throw ('默认语言库操作未完成，游戏主文件操作结果不受影响。请检查文件权限、占用及备份。'+$_.Exception.Message)
 } finally {
  if($stage -and [IO.File]::Exists($stage)){[IO.File]::Delete($stage)}
 }
}

function Manifest($m) {
 if($m.pak -ne 'pakchunk99-PCM2026ZH_P.pak'){throw 'Unexpected pak filename'}
 foreach($h in @($m.dll_before,$m.dll_after,$m.sha256)){if($h -cnotmatch '^[a-f0-9]{64}$'){throw 'Invalid manifest hash'}}
}
$game=[IO.Path]::GetFullPath((Resolve-Path -LiteralPath $GamePath).Path)
$dll=Join-Path $game 'PCM\Binaries\Win64\GameCyclingDLL_Master.dll'
$pak=Join-Path $game 'PCM\Content\Paks\pakchunk99-PCM2026ZH_P.pak'
$backup=Join-Path $game 'PCM26-ZH-Backup-26869579'
$original=Join-Path $backup 'GameCyclingDLL_Master.original.dll'
$statePath=Join-Path $backup 'installed.json'
$pending=Join-Path $backup 'pending.json'
$lockPath=Join-Path $backup 'installer.lock'
foreach($p in @($dll,$pak,$backup,$original,$statePath,$pending,$lockPath)){Plain $p}
if(!(Test-Path -LiteralPath $dll -PathType Leaf) -or !(Test-Path -LiteralPath (Split-Path $pak) -PathType Container)){throw 'Not a PCM2026 installation folder'}

# Journal recovery never needs the downloaded payload and never replaces unknown files.
function Rollback {
 Closed
 $j=Get-Content -LiteralPath $pending -Raw -Encoding UTF8 | ConvertFrom-Json
 if($j.schema -ne 1 -or $j.mode -notin @('Install','Uninstall') -or $j.transaction -cnotmatch '^txn-[a-f0-9]{32}$' -or $j.game -ne $game){throw 'Invalid recovery journal'}
 $dir=Join-Path $backup $j.transaction;Plain $dir
 if($j.before.dll -cnotmatch '^[a-f0-9]{64}$' -or $j.after.dll -cnotmatch '^[a-f0-9]{64}$'){throw 'Invalid DLL recovery state'}
 if($j.mode -eq 'Install'){
  if($j.before.pak -ne 'absent' -or $j.before.state -ne 'absent' -or $j.after.pak -eq 'absent' -or $j.after.state -eq 'absent'){throw 'Invalid install recovery state'}
 }elseif($j.after.pak -ne 'absent' -or $j.after.state -ne 'absent' -or $j.before.pak -eq 'absent' -or $j.before.state -eq 'absent'){throw 'Invalid uninstall recovery state'}
 $items=@(@('dll',$dll,'before.dll'),@('pak',$pak,'before.pak'),@('state',$statePath,'before.json'))
 $observed=@{}
 foreach($item in $items){
  $key=$item[0];$before=$j.before.$key;$after=$j.after.$key
  foreach($h in @($before,$after)){if($h -cnotmatch '^(absent|[a-f0-9]{64})$'){throw 'Invalid recovery hash'}}
  Plain $item[1]
  $observed[$key]=Current $item[1]
  if($observed[$key] -notin @($before,$after)){throw ('Recovery refused: external change: '+$item[1])}
  if($before -ne 'absent'){
   $saved=Join-Path $dir $item[2];Plain $saved
   if((Hash $saved) -ne $before){throw ('Recovery backup damaged: '+$saved)}
  }
 }
 foreach($item in $items){
  $before=$j.before.($item[0]);$dest=$item[1]
  if((Current $dest) -eq $before){continue}
  if($before -eq 'absent'){
   if((Current $dest) -ne $observed[$item[0]]){throw 'File changed during recovery'}
   [IO.File]::Move($dest,(Join-Path $dir ('rollback-'+$item[0]+'-'+[Guid]::NewGuid().ToString('N'))))
  }else{AtomicCopy (Join-Path $dir $item[2]) $dest $before $observed[$item[0]]}
 }
 foreach($item in $items){if((Current $item[1]) -ne $j.before.($item[0])){throw 'Rollback verification failed'}}
 [IO.File]::Move($pending,(Join-Path $dir 'rolled-back.json'))
 Write-Host 'Previous state restored and verified. Backups retained.'
}
if($Mode -ne 'Check'){Closed}
[IO.Directory]::CreateDirectory($backup) | Out-Null
$lock=$null
try {
 try {$lock=[IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}
 catch {throw 'Installer already running, or backup directory not writable'}
 if($Mode -eq 'Recover'){
  if(!(Test-Path -LiteralPath $pending)){Write-Host 'No interrupted transaction.';exit}
  Rollback;exit
 }
 if(Test-Path -LiteralPath $pending){throw 'Interrupted operation detected. Run Recover.cmd before starting the game.'}
 if($Mode -in @('Install','Repair')){
  $payload=(Resolve-Path -LiteralPath $PayloadPath).Path;Plain $payload
  $manifestPath=Join-Path $payload 'manifest.json';Plain $manifestPath
  $m=Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json;Manifest $m
  $newDll=Join-Path $payload 'GameCyclingDLL_Master.dll';$newPak=Join-Path $payload $m.pak
  Plain $newDll;Plain $newPak
  if((Hash $newDll) -ne $m.dll_after -or (Hash $newPak) -ne $m.sha256){throw 'Payload hash mismatch; extract package again'}
  if($Mode -eq 'Repair'){
   if((Current $dll) -eq $m.dll_before -and (Test-Path -LiteralPath $pak)){
    if(Test-Path -LiteralPath $statePath){throw 'Current-build state exists; use normal recovery or uninstall first'}
    if(!($m.PSObject.Properties.Name -contains 'replaces_overlay_sha256')){throw 'No verified legacy overlay list in this release'}
    $legacy=Current $pak
    if($legacy -notin $m.replaces_overlay_sha256){throw 'Unknown old overlay; refusing update repair'}
    $quarantine=Join-Path $backup ('update-'+[Guid]::NewGuid().ToString('N'))
    [IO.Directory]::CreateDirectory($quarantine) | Out-Null
    AtomicJson @{dll_original=$m.dll_before;overlay_before=$legacy;note='Steam update repair; old overlay quarantined before clean installation'} (Join-Path $quarantine 'repair.json')
    Closed
    if((Current $dll) -ne $m.dll_before -or (Current $pak) -ne $legacy){throw 'Game files changed during repair preparation'}
    [IO.File]::Move($pak,(Join-Path $quarantine 'previous-overlay.pak'))
    Write-Host 'Old overlay retained in update backup. If installation stops, game remains on new original DLL without old overlay.'
   }
   $Mode='Install'
  }
  if((Current $dll) -eq $m.dll_after -and (Current $pak) -eq $m.sha256){
   if(!(Test-Path -LiteralPath $statePath) -or (Current $original) -ne $m.dll_before){throw 'Unmanaged old installation: restore with old installer first'}
   $state=Get-Content -LiteralPath $statePath -Raw -Encoding UTF8 | ConvertFrom-Json;Manifest $state
   if($state.dll_before -ne $m.dll_before -or $state.dll_after -ne $m.dll_after -or $state.sha256 -ne $m.sha256){throw 'Installer state mismatch'}
   Write-Host 'Already installed; files and original backup verified.';Sync-DefaultDatabase;exit
  }
  if((Current $dll) -ne $m.dll_before -or (Test-Path -LiteralPath $pak) -or (Test-Path -LiteralPath $statePath)){throw 'Unknown version or existing mod; restore previous installation first'}
 }else{
  if(!(Test-Path -LiteralPath $statePath)){throw 'Installer state missing; do not overwrite files manually'}
  $m=Get-Content -LiteralPath $statePath -Raw -Encoding UTF8 | ConvertFrom-Json;Manifest $m
  if((Current $dll) -ne $m.dll_after -or (Current $pak) -ne $m.sha256 -or (Current $original) -ne $m.dll_before){throw 'Installed files or original backup changed; preserve files and consult recovery instructions'}
  if($Mode -eq 'Check'){Write-Host 'PASS: DLL, overlay and original backup verified.';Sync-DefaultDatabase;exit}
 }
 $volume=[IO.DriveInfo]::new([IO.Path]::GetPathRoot($game))
 $bytes=(Get-Item -LiteralPath $dll).Length
 if($Mode -eq 'Install'){$bytes+=(Get-Item -LiteralPath $newPak).Length+(Get-Item -LiteralPath $newDll).Length}
 else{$bytes+=(Get-Item -LiteralPath $pak).Length}
 if($volume.AvailableFreeSpace -lt (4*$bytes+64MB)){throw 'Insufficient free space for verified staging and rollback backups'}
 if(Test-Path -LiteralPath $original){if((Hash $original) -ne $m.dll_before){throw 'Original backup damaged; refusing replacement'}}
 else{AtomicCopy $dll $original $m.dll_before}
 $name='txn-'+[Guid]::NewGuid().ToString('N');$dir=Join-Path $backup $name
 [IO.Directory]::CreateDirectory($dir) | Out-Null
 $before=@{dll=(Current $dll);pak=(Current $pak);state=(Current $statePath)}
 AtomicCopy $dll (Join-Path $dir 'before.dll') $before.dll
 if($before.pak -ne 'absent'){AtomicCopy $pak (Join-Path $dir 'before.pak') $before.pak}
 if($before.state -ne 'absent'){AtomicCopy $statePath (Join-Path $dir 'before.json') $before.state}
 if($Mode -eq 'Install'){
  AtomicCopy $newDll (Join-Path $dir 'next.dll') $m.dll_after
  AtomicCopy $newPak (Join-Path $dir 'next.pak') $m.sha256
  AtomicJson $m (Join-Path $dir 'next.json')
  $after=@{dll=$m.dll_after;pak=$m.sha256;state=(Hash (Join-Path $dir 'next.json'))}
 }else{$after=@{dll=$m.dll_before;pak='absent';state='absent'}}
 $journal=@{schema=1;transaction=$name;game=$game;mode=$Mode;before=$before;after=$after}
 Closed
 if((Current $dll) -ne $before.dll -or (Current $pak) -ne $before.pak -or (Current $statePath) -ne $before.state){throw 'Files changed during preparation'}
 AtomicJson $journal $pending
 try {
  if($Mode -eq 'Install'){
   AtomicCopy (Join-Path $dir 'next.dll') $dll $after.dll $before.dll
   AtomicCopy (Join-Path $dir 'next.pak') $pak $after.pak $before.pak
   AtomicCopy (Join-Path $dir 'next.json') $statePath $after.state $before.state
  }else{
   AtomicCopy $original $dll $after.dll $before.dll
   if((Current $pak) -ne $before.pak){throw 'Overlay changed during uninstall'}
   [IO.File]::Move($pak,(Join-Path $dir 'disabled-overlay.pak'))
   if((Current $statePath) -ne $before.state){throw 'Installer state changed during uninstall'}
   [IO.File]::Move($statePath,(Join-Path $dir 'uninstalled.json'))
  }
  if((Current $dll) -ne $after.dll -or (Current $pak) -ne $after.pak -or (Current $statePath) -ne $after.state){throw 'Final verification failed'}
  [IO.File]::Move($pending,(Join-Path $dir 'completed.json'))
 }catch{
  $failure=$_.Exception.Message
  try {Rollback} catch {throw ('Failed: '+$failure+'; recovery incomplete: '+$_.Exception.Message+'. Keep backups and run Recover.cmd after fixing the cause.')}
  throw ('Operation failed; previous state restored: '+$failure)
 }
 if($Mode -eq 'Install'){Write-Host 'Installed and verified. Choose Dansk (Danish). English remains original.'}
 else{Write-Host 'Uninstalled and verified. Original DLL restored; backups retained.'}
 Sync-DefaultDatabase
} finally {if($null -ne $lock){$lock.Dispose()}}
