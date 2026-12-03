# Notification only: never downloads or executes release assets.
function Convert-UpdateVersion([string]$Tag) {
    if($Tag -notmatch '^v?(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?$'){return $null}
    try {
        $suffix=$Matches[4]
        $core=[version]::new([int]$Matches[1],[int]$Matches[2],[int]$Matches[3])
        return @{Core=$core;Suffix=$suffix;Tag=$Tag}
    } catch {return $null}
}
function Compare-UpdateVersion($A,$B) {
    $c=$A.Core.CompareTo($B.Core);if($c){return $c}
    if(!$A.Suffix -and !$B.Suffix){return 0}
    if(!$A.Suffix){return 1};if(!$B.Suffix){return -1}
    $aa=$A.Suffix.Split('.');$bb=$B.Suffix.Split('.')
    for($i=0;$i -lt [Math]::Min($aa.Count,$bb.Count);$i++){
        $x=$aa[$i];$y=$bb[$i];$xn=$x -match '^\d+$';$yn=$y -match '^\d+$'
        if($xn -and $yn){
            $x=$x.TrimStart('0');$y=$y.TrimStart('0');$c=$x.Length.CompareTo($y.Length)
            if(!$c){$c=[string]::CompareOrdinal($x,$y)}
        } elseif($xn){$c=-1} elseif($yn){$c=1} else {$c=[string]::CompareOrdinal($x,$y)}
        if($c){return $c}
    }
    return $aa.Count.CompareTo($bb.Count)
}
function Find-NewRelease($Releases,[string]$Current) {
    $currentVersion=Convert-UpdateVersion $Current
    if(!$currentVersion){throw 'Unknown local version'}
    $best=$currentVersion;$result=$null
    foreach($r in $Releases){
        if($r.draft){continue}
        $v=Convert-UpdateVersion $r.tag_name
        if(!$v){continue}
        $expected='PCM26-ZH-'+$r.tag_name+'.zip'
        if(!@($r.assets | Where-Object {$_.name -eq $expected -and $_.size -gt 0}).Count){continue}
        if((Compare-UpdateVersion $v $best) -gt 0){$best=$v;$result=$r.tag_name}
    }
    return $result
}
function Get-UpdateReleases {
    $params=@{Uri='https://api.github.com/repos/huolianJiao/pcm2026-zh/releases?per_page=100';Headers=@{'User-Agent'='PCM26-ZH-UpdateCheck';Accept='application/vnd.github+json'};TimeoutSec=6;ErrorAction='Stop'}
    if($env:PCM26_ZH_MIRROR -eq '1'){
        Write-Host '正在使用第三方镜像 gh-proxy.com 检查更新（不发送账号或 Token）…'
        $params.Uri='https://gh-proxy.com/'+$params.Uri
        $result=Invoke-RestMethod @params
        if($result -is [string] -or $null -eq $result){throw 'Mirror returned invalid release data'}
        foreach($r in @($result)){
            if(!($r.PSObject.Properties.Name -contains 'tag_name') -or !($r.PSObject.Properties.Name -contains 'assets')){throw 'Mirror returned invalid release data'}
        }
        return $result
    }
    if($env:PCM26_ZH_PROXY){
        $proxy=[uri]$env:PCM26_ZH_PROXY
        if(!$proxy.IsAbsoluteUri -or $proxy.Scheme -notin @('http','https') -or $proxy.UserInfo){throw 'Invalid proxy URL'}
        Write-Host '正在通过指定代理检查更新…'
        return Invoke-RestMethod @params -Proxy $proxy.AbsoluteUri
    }
    $saved=[Net.WebRequest]::DefaultWebProxy
    try {
        # Explicitly use Windows system/PAC proxy, then try direct if it fails.
        [Net.WebRequest]::DefaultWebProxy=[Net.WebRequest]::GetSystemWebProxy()
        try {return Invoke-RestMethod @params} catch {
            Write-Host '系统网络连接失败，正在尝试直连…'
            [Net.WebRequest]::DefaultWebProxy=$null
            return Invoke-RestMethod @params
        }
    } finally {[Net.WebRequest]::DefaultWebProxy=$saved}
}
function Show-UpdateNotice {
    try {
        if($env:PCM26_ZH_SKIP_UPDATE -eq '1'){return}
        $manifest=Join-Path $PSScriptRoot 'payload\manifest.json'
        $current=if(Test-Path -LiteralPath $manifest){
            (Get-Content -LiteralPath $manifest -Raw -Encoding UTF8 | ConvertFrom-Json).release_version
        }else{'v0.8.1'}
        [Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $releases=Get-UpdateReleases
        $new=Find-NewRelease $releases $current
        if($new){
            Write-Host ('New Chinese patch available: '+$current+' -> '+$new) -ForegroundColor Yellow
            Write-Host 'https://github.com/huolianJiao/pcm2026-zh/releases'
            if($env:PCM26_ZH_MIRROR -eq '1'){
                Write-Host '镜像下载（第三方来源，请核对官方发布信息）：'
                Write-Host ('https://gh-proxy.com/https://github.com/huolianJiao/pcm2026-zh/releases/download/'+$new+'/PCM26-ZH-'+$new+'.zip')
                Write-Host '镜像可能存在缓存延迟；镜像提供的校验文件不能独立证明文件来自作者。'
            }
            Write-Host 'Check the supported Steam Build before installing. No files were downloaded.'
        }else{
            Write-Host ('No newer packaged release found. Current: '+$current)
            if($env:PCM26_ZH_MIRROR -eq '1'){Write-Host '此结果来自第三方镜像，可能存在缓存延迟。'}
        }
    }catch{
        Write-Host '暂时无法检查更新，不能据此判断是否为最新版。安装、卸载和恢复仍可离线使用。'
        Write-Host '可启用系统代理，或在窗口中填写 HTTP 代理地址后重试（例如 http://127.0.0.1:7890，请以你的代理软件设置为准）。'
        Write-Host '手动下载：https://github.com/huolianJiao/pcm2026-zh/releases'
    }
}
