$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\Update.ps1')
$env:PCM26_ZH_MIRROR='1'
function Invoke-RestMethod {
 param($Uri,$Headers,$TimeoutSec,$ErrorAction)
 if($Uri -ne 'https://gh-proxy.com/https://api.github.com/repos/huolianJiao/pcm2026-zh/releases?per_page=100'){throw 'Unexpected route'}
 if($Headers.ContainsKey('Authorization')){throw 'Credentials leaked'}
 return @([pscustomobject]@{tag_name='v1.0.0';draft=$false;assets=@([pscustomobject]@{name='PCM26-ZH-v1.0.0.zip';size=100})})
}
$r=Get-UpdateReleases
if((Find-NewRelease $r 'v0.9.3-preview') -ne 'v1.0.0'){throw 'Mirror selection failed'}
function Invoke-RestMethod {return '<html>error</html>'}
$rejected=$false
try {Get-UpdateReleases | Out-Null}catch {$rejected=$true}
if(!$rejected){throw 'HTML was accepted as release data'}
Remove-Item Env:PCM26_ZH_MIRROR
Write-Host 'PASS: mirror route, no credentials, release selection, invalid response rejection'
