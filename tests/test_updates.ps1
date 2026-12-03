$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\Update.ps1')
function Release($tag,$draft=$false,$asset=$true){
    @{tag_name=$tag;draft=$draft;assets=@(@{name=$(if($asset){'PCM26-ZH-'+$tag+'.zip'}else{'source.zip'});size=100})}
}
function Equal($a,$b){if($a -ne $b){throw "Expected [$b], got [$a]"}}
Equal (Find-NewRelease @((Release 'v0.10.0-preview'),(Release 'v0.9.0-preview')) 'v0.8.1-preview') 'v0.10.0-preview'
Equal (Find-NewRelease @((Release 'v0.8.1-preview'),(Release 'v0.8.0-preview')) 'v0.8.1-preview') $null
Equal (Find-NewRelease @((Release 'v0.9.0-preview' $true),(Release 'v0.9.1-preview' $false $false),(Release 'invalid')) 'v0.8.1-preview') $null
Equal (Find-NewRelease @((Release 'v0.8.1')) 'v0.8.1-preview') 'v0.8.1'
Equal (Compare-UpdateVersion (Convert-UpdateVersion 'v1.0.0-preview.10') (Convert-UpdateVersion 'v1.0.0-preview.2')) 1
function Invoke-RestMethod {throw 'Simulated offline/rate limit'}
Show-UpdateNotice
$env:PCM26_ZH_SKIP_UPDATE='1';Show-UpdateNotice
Remove-Item Env:PCM26_ZH_SKIP_UPDATE
Write-Host 'PASS: version ordering, prereleases, drafts, missing assets and offline fallback'
