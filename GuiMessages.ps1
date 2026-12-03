function Convert-GuiMessage([string]$Text) {
    $messages=@{
        'PASS: DLL, overlay and original backup verified.'='检查通过：字体补丁、汉化包和原版备份均完整。'
        'Already installed; files and original backup verified.'='已安装当前版本，文件和原版备份均校验通过，无需重复安装。'
        'Installed and verified. Choose Dansk (Danish). English remains original.'='安装成功，校验通过。请在游戏中选择 Dansk（丹麦语），英语保持原文。'
        'Uninstalled and verified. Original DLL restored; backups retained.'='卸载成功：已恢复原版 DLL，并保留备份。'
        'Previous state restored and verified. Backups retained.'='恢复成功：已回到操作前状态，校验通过，备份已保留。'
        'No interrupted transaction.'='未发现中断的操作，无需恢复。'
        'Save and close PCM2026 first'='游戏正在运行，请保存进度并退出游戏后重试。'
        'Update check unavailable; continuing normally.'='暂时无法连接 GitHub，无法判断是否有更新。其他功能仍可使用。'
        'Update check unavailable; game files unchanged.'='暂时无法检查更新，游戏文件未改动。'
        'Check the supported Steam Build before installing. No files were downloaded.'='安装前请确认新版本支持你的游戏 Build。本工具没有下载或修改任何文件。'
        'Old overlay retained in update backup. If installation stops, game remains on new original DLL without old overlay.'='旧汉化包已保存到更新备份。接下来将安装新版补丁。'
        'Unknown version or existing mod; restore previous installation first'='游戏版本不匹配或存在其他补丁，已停止操作。请确认游戏 Build，并使用匹配版本的修复工具。'
        'Payload hash mismatch; extract package again'='安装包校验失败，请重新下载并完整解压。'
        'Installed files or original backup changed; preserve files and consult recovery instructions'='游戏文件或原版备份发生变化，可能是游戏更新。请保留备份并查看新版修复说明。'
        'Installer already running, or backup directory not writable'='另一个安装操作正在运行，或无法写入备份目录。请关闭其他工具；权限不足时可使用管理员身份运行。'
        'Interrupted operation detected. Run Recover.cmd before starting the game.'='发现上次操作中断，请先点击“中断恢复”，再启动游戏。'
    }
    if($messages.ContainsKey($Text)){return $messages[$Text]}
    if($Text -match '^No newer packaged release found\. Current: (.+)$'){return '未发现比当前安装包更新的已发布版本。当前版本：'+$Matches[1]}
    if($Text -match '^New Chinese patch available: (.+)$'){return '发现新版汉化：'+$Matches[1]}
    return $Text
}
