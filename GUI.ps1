param([switch]$SelfTest)
$ErrorActionPreference='Stop'
$operationNames=@{Install='安装汉化';Repair='自动修复';Check='检查文件';Uninstall='卸载汉化';Recover='中断恢复';Update='检查更新'}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$form=New-Object Windows.Forms.Form
$form.Text='PCM26 简体中文 · 补丁管理器'
$form.Size=New-Object Drawing.Size(880,650)
$form.MinimumSize=$form.Size
$form.StartPosition='CenterScreen'
$form.Font=New-Object Drawing.Font('Microsoft YaHei UI',10)
$form.BackColor=[Drawing.Color]::FromArgb(245,247,250)
$title=New-Object Windows.Forms.Label
$title.Text='PCM26 简体中文'
$title.Font=New-Object Drawing.Font('Microsoft YaHei UI',20,[Drawing.FontStyle]::Bold)
$title.SetBounds(24,18,700,44);$form.Controls.Add($title)
$hint=New-Object Windows.Forms.Label
$hint.Text='汉化使用 Dansk（丹麦语） · 操作前请保存并退出游戏'
$hint.SetBounds(26,68,800,28);$form.Controls.Add($hint)
$path=New-Object Windows.Forms.TextBox
$path.SetBounds(26,116,665,30);$path.Anchor='Top,Left,Right';$form.Controls.Add($path)
$browse=New-Object Windows.Forms.Button
$browse.Text='选择目录';$browse.SetBounds(705,113,125,36);$browse.Anchor='Top,Right';$form.Controls.Add($browse)
$status=New-Object Windows.Forms.Label
$status.Text='就绪 · 选择游戏根目录后执行操作'
$status.SetBounds(26,246,800,30);$status.Anchor='Top,Left,Right';$form.Controls.Add($status)
$log=New-Object Windows.Forms.TextBox
$log.Multiline=$true;$log.ReadOnly=$true;$log.ScrollBars='Both';$log.WordWrap=$false
$log.Font=New-Object Drawing.Font('Consolas',10)
$log.SetBounds(26,282,804,280);$log.Anchor='Top,Bottom,Left,Right';$form.Controls.Add($log)
$footer=New-Object Windows.Forms.Label
$footer.Text='先备份，再替换。检查更新只提示版本，不自动下载或安装。'
$footer.SetBounds(26,574,804,30);$footer.Anchor='Bottom,Left,Right';$form.Controls.Add($footer)
$script:job=$null;$script:outTask=$null;$script:errTask=$null;$script:controls=@($path,$browse)
$proxyLabel=New-Object Windows.Forms.Label
$proxyLabel.Text='更新代理（留空使用系统设置）：';$proxyLabel.SetBounds(26,230,270,24);$form.Controls.Add($proxyLabel)
$proxyBox=New-Object Windows.Forms.TextBox
$proxyBox.SetBounds(300,228,530,28);$proxyBox.Anchor='Top,Left,Right'
$proxyBox.Text=$env:PCM26_ZH_PROXY;$form.Controls.Add($proxyBox);$script:controls+=$proxyBox
$status.Top=268;$log.Top=302;$log.Height=260
$mirror=New-Object Windows.Forms.CheckBox
$mirror.Text='使用第三方镜像 gh-proxy.com（无需本地代理，可能有缓存延迟）'
$mirror.SetBounds(26,262,800,28);$form.Controls.Add($mirror);$script:controls+=$mirror
$status.Top=294;$log.Top=328;$log.Height=234
$mirror.Add_CheckedChanged({$proxyBox.Enabled=!$mirror.Checked})
$timer=New-Object Windows.Forms.Timer;$timer.Interval=150
function Begin-Operation([string]$Mode){
    if($script:job){return}
    try {
        $game=$path.Text.Trim().Trim('"')
        if($Mode -ne 'Update'){
            if(!(Test-Path -LiteralPath (Join-Path $game 'PCM\Binaries\Win64\GameCyclingDLL_Master.dll'))){throw '请选择游戏根目录（包含 PCM 子目录），不要选择 Win64。'}
            if($Mode -in @('Install','Repair','Uninstall','Recover')){
                $answer=[Windows.Forms.MessageBox]::Show($form,'请确认游戏已退出。安装和修复会同时检查默认语言库，替换前保留备份。卸载会恢复本工具备份的原版文件。','确认操作','OKCancel','Information')
                if($answer -ne 'OK'){return}
            }
        }
        # Data is base64 JSON, never interpolated as PowerShell code.
        $data=@{Root=$PSScriptRoot;Game=$game;Mode=$Mode;Proxy=$proxyBox.Text.Trim();Mirror=$mirror.Checked} | ConvertTo-Json -Compress
        $encoded=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($data))
        $code=@'
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$d=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('__DATA__')) | ConvertFrom-Json
$env:PCM26_ZH_PROXY=$d.Proxy
$env:PCM26_ZH_MIRROR=if($d.Mirror){'1'}else{'0'}
. (Join-Path $d.Root 'GuiMessages.ps1')
function Write-Host {
 param([Parameter(Position=0)]$Object,$ForegroundColor,$BackgroundColor,[switch]$NoNewline)
 [Console]::WriteLine((Convert-GuiMessage ([string]$Object)))
}
try {
 if($d.Mode -eq 'Update'){& (Join-Path $d.Root 'Check-Update.ps1')}
 else {& (Join-Path $d.Root 'Install.ps1') -GamePath $d.Game -Mode $d.Mode -PayloadPath (Join-Path $d.Root 'payload')}
 exit 0
} catch {[Console]::WriteLine((Convert-GuiMessage $_.Exception.Message));exit 1}
'@
        $code=$code.Replace('__DATA__',$encoded)
        $info=New-Object Diagnostics.ProcessStartInfo
        $info.FileName=Join-Path $PSHOME 'powershell.exe'
        $info.Arguments='-NoProfile -NonInteractive -OutputFormat Text -ExecutionPolicy Bypass -EncodedCommand '+[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($code))
        $info.UseShellExecute=$false;$info.CreateNoWindow=$true
        $info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
        $info.StandardOutputEncoding=[Text.Encoding]::UTF8;$info.StandardErrorEncoding=[Text.Encoding]::UTF8
        $script:job=New-Object Diagnostics.Process;$script:job.StartInfo=$info
        [void]$script:job.Start()
        $script:outTask=$script:job.StandardOutput.ReadToEndAsync();$script:errTask=$script:job.StandardError.ReadToEndAsync()
        foreach($c in $script:controls){$c.Enabled=$false}
        $status.Text='正在执行：'+$operationNames[$Mode]+' …';$log.AppendText("`r`n【"+$operationNames[$Mode]+"】`r`n")
        $timer.Start()
    }catch {
        if($script:job){$script:job.Dispose();$script:job=$null}
        [Windows.Forms.MessageBox]::Show($form,$_.Exception.Message,'无法执行','OK','Warning') | Out-Null
    }
}
$timer.Add_Tick({
    if($script:job -and $script:job.HasExited -and $script:outTask.IsCompleted -and $script:errTask.IsCompleted){
        $timer.Stop();$exitCode=$script:job.ExitCode
        $log.AppendText($script:outTask.Result+$script:errTask.Result)
        $status.Text=if($exitCode -eq 0){'操作已结束，请查看下方结果。'}else{'操作未完成。请查看错误；保留备份，不要手动覆盖 DLL。'}
        $script:job.Dispose();$script:job=$null
        foreach($c in $script:controls){$c.Enabled=$true}
        $proxyBox.Enabled=!$mirror.Checked
        if($SelfTest){
            $script:testExit=$exitCode
            $form.Close()
        }
    }
})
$labels=@('安装汉化','自动修复','检查文件','卸载汉化','中断恢复','检查更新')
$modes=@('Install','Repair','Check','Uninstall','Recover','Update')
for($i=0;$i -lt $labels.Count;$i++){
    $button=New-Object Windows.Forms.Button
    $button.Text=$labels[$i];$button.Tag=$modes[$i];$button.SetBounds((26+$i*135),178,128,48)
    $button.Add_Click({param($sender,$eventArgs) Begin-Operation ([string]$sender.Tag)})
    $form.Controls.Add($button);$script:controls+=$button
}
$browse.Add_Click({
    $dialog=New-Object Windows.Forms.FolderBrowserDialog
    $dialog.Description='选择 Pro Cycling Manager 2026 游戏根目录';$dialog.ShowNewFolderButton=$false
    if($dialog.ShowDialog($form) -eq 'OK'){$path.Text=$dialog.SelectedPath};$dialog.Dispose()
})
$form.Add_FormClosing({param($sender,$e)
    if($script:job){$e.Cancel=$true;[Windows.Forms.MessageBox]::Show($form,'操作仍在进行，请等待完成后关闭窗口。','请稍候') | Out-Null}
})
# Discover Steam libraries without changing registry or configuration.
$roots=@()
foreach($key in @('HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam')){
    $r=Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
    if($r){if($r.SteamPath){$roots+=$r.SteamPath};if($r.InstallPath){$roots+=$r.InstallPath}}
}
$libraries=@($roots)
foreach($root in $roots){
    $vdf=Join-Path $root 'steamapps\libraryfolders.vdf'
    if(Test-Path -LiteralPath $vdf){foreach($m in [regex]::Matches([IO.File]::ReadAllText($vdf),'"path"\s+"([^"]+)"')){$libraries+=$m.Groups[1].Value.Replace('\\','\')}}
}
$found=@($libraries | Select-Object -Unique | ForEach-Object {
    $candidate=Join-Path $_ 'steamapps\common\Pro Cycling Manager 2026'
    if(Test-Path -LiteralPath (Join-Path $candidate 'PCM\Binaries\Win64\GameCyclingDLL_Master.dll')){$candidate}
})
if($found.Count -eq 1){$path.Text=$found[0]}
if($SelfTest){
    if($script:controls.Count -ne 10){throw 'Missing operation controls'}
    $env:PCM26_ZH_SKIP_UPDATE='1'
    $script:testExit=-1
    $form.Add_Shown({Begin-Operation 'Update'})
}
try {[void]$form.ShowDialog()}finally {$timer.Dispose();$form.Dispose()}
if($SelfTest -and $script:testExit -ne 0){throw 'GUI child process self-test failed'}
