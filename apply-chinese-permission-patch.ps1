#Requires -Version 5.1
<#
  中文界面补丁
  - 翻译 CodeBuddy ACP 权限弹窗 / 会话配置面板里的英文选项名与说明文字
  - 支持 -Setup（引导填写路径）/ -Apply / -Restore / -DryRun（默认 DryRun）
  - 路径保存在同目录 patch-paths.json；换电脑后双击「配置路径.cmd」重新指一次即可
  - 第一次应用生成 .bak 备份；软件升级后再运行本脚本即可重新打补丁
#>
param(
    [switch]$Auto,
    [switch]$Setup,
    [switch]$Apply,
    [switch]$Restore,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path $scriptDir 'patch-paths.json'
$utf8 = New-Object System.Text.UTF8Encoding($false)

# 只让用户指 3 个文件夹；脚本在这三个文件夹里拼固定文件名，不搜索、不猜测
$userProfile = [Environment]::GetFolderPath('UserProfile')
$defaultFolders = @(
    '',
    '',
    $(if ([string]::IsNullOrWhiteSpace($userProfile)) { '' } else { Join-Path $userProfile '.dsh\dsh-ntr' })
)

$folderPrompts = @(
    '第 1 步（必须）：DSH 桥接用的"程序文件夹"',
    '第 2 步（可选）：WorkBuddy 自带的"程序文件夹"',
    '第 3 步（必须）：DSH 的"缓存文件夹"'
)

$folderHowTo = @(
    '找到 dsh-ntr 所在位置 → cli → node_modules → @tencent-ai → codebuddy-code → 最后这个 dist 文件夹，把 dist 拖进窗口',
    'WorkBuddy 安装目录 → resources → app.asar.unpacked → cli → dist，把 dist 拖进窗口；没装 WorkBuddy 就输入 skip',
    '用户目录（C:\Users\你的用户名）→ .dsh → dsh-ntr，把这个 dsh-ntr 文件夹拖进来；看不到 .dsh 时，在资源管理器点「查看」→「显示」→ 勾选「隐藏的项目」'
)

function Read-FolderPath {
    param([string]$Default, [string]$PromptText, [string]$HowTo, [bool]$Required)
    for ($try = 0; $try -lt 5; $try++) {
        Write-Host ''
        Write-Host $PromptText
        Write-Host ("  怎么找: " + $HowTo)
        if ($Default) { Write-Host ("  默认: " + $Default) } else { Write-Host '  默认: （无）' }
        Write-Host '  把文件夹拖到本窗口后按回车；直接回车=用默认值；输入 skip=跳过'
        $raw = Read-Host '  文件夹'
        $v = if ($null -eq $raw) { '' } else { ([string]$raw).Trim().Trim([char]34).TrimEnd([char]92) }
        if ([string]::IsNullOrWhiteSpace($v)) { $v = [string]$Default }
        if ($v -ieq 'skip') {
            if ($Required) { Write-Host '  这一项是必须的，不能跳过。请找到后拖进来。'; continue }
            return ''
        }
        if (-not [string]::IsNullOrWhiteSpace($v)) {
            if (Test-Path -LiteralPath $v -PathType Container) {
                Write-Host ("  [OK] 找到文件夹: " + (Get-Item -LiteralPath $v).FullName)
                return $v
            }
            Write-Host '  [找不到] 这里没有这个文件夹，请重新拖入'
            $Default = ''
        }
    }
    return ''
}

function Build-TargetsFromFolders {
    param([array]$Folders)
    $result = @()
    if (-not [string]::IsNullOrWhiteSpace($Folders[0])) {
        $result += @((Join-Path $Folders[0] 'codebuddy.js'), (Join-Path $Folders[0] 'codebuddy-headless.js'), (Join-Path $Folders[0] 'codebuddy-lite-wb.mjs'))
    }
    if (-not [string]::IsNullOrWhiteSpace($Folders[1])) { $result += (Join-Path $Folders[1] 'codebuddy-lite-wb.mjs') }
    if (-not [string]::IsNullOrWhiteSpace($Folders[2])) { $result += (Join-Path $Folders[2] 'model-catalog.json') }
    return $result
}

function Save-Folders {
    param([array]$Folders)
    $json = [ordered]@{ folders = @($Folders) } | ConvertTo-Json -Depth 3
    [System.IO.File]::WriteAllText($configPath, $json, $utf8)
    Write-Host "已记住这 3 个文件夹，配置保存在: $configPath"
}

function Get-FriendlyName {
    param([string]$Path)
    if ($Path -match 'model-catalog\.json$') { return 'DSH 模型缓存' }
    if ($Path -match 'WorkBuddy') { return 'WorkBuddy 自带程序' }
    if ($Path -match 'codebuddy-headless') { return 'CodeBuddy 后台程序' }
    if ($Path -match 'codebuddy-lite-wb') { return 'CodeBuddy 轻量程序' }
    if ($Path -match 'codebuddy\.js$') { return 'CodeBuddy 主程序' }
    return (Split-Path -Leaf $Path)
}

function Test-HasChinese {
    param([string]$Text)
    return ($Text -match '[\u4e00-\u9fff]')
}

function Load-TargetsFromConfig {
    if (-not (Test-Path -LiteralPath $configPath)) { return @() }
    try {
        $cfg = [System.IO.File]::ReadAllText($configPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        if ($cfg.PSObject.Properties.Name -contains 'folders') { return @(Build-TargetsFromFolders -Folders @($cfg.folders)) }
        if ($cfg.PSObject.Properties.Name -contains 'targets') { return @($cfg.targets) }
    } catch {
        Write-Host ("[警告] 路径配置读不了：" + $_.Exception.Message)
    }
    return @()
}

function Initialize-Targets {
    param([bool]$ForceSetup = $false)
    if ($ForceSetup -or $Setup -or -not (Test-Path -LiteralPath $configPath)) {
        Write-Host '========================================'
        Write-Host '这个补丁的作用：把软件界面里的英文换成中文。'
        Write-Host '只需要你告诉我 3 个文件夹在哪里。'
        Write-Host '怎么拖：用鼠标按住文件夹 → 拖到本窗口黑色区域 → 松开 → 路径自动出现 → 按回车。'
        Write-Host '========================================'
        $folders = @()
        for ($i = 0; $i -lt $defaultFolders.Count; $i++) {
            $required = ($i -ne 1)
            $folders += [string](Read-FolderPath -Default $defaultFolders[$i] -PromptText $folderPrompts[$i] -HowTo $folderHowTo[$i] -Required $required)
        }
        Save-Folders -Folders $folders
        $t = @(Build-TargetsFromFolders -Folders $folders)
        Write-Host ''
        Write-Host '正在检查需要修改的文件...'
        foreach ($p in $t) {
            if (Test-Path -LiteralPath $p) { Write-Host ("  [OK] " + (Get-FriendlyName $p)) }
            else { Write-Host ("  [跳过] 没找到 " + (Get-FriendlyName $p) + "：" + $p) }
        }
        Write-Host ''
        Write-Host '下一步：关掉本窗口，双击「安装中文补丁.cmd」，然后重启 DSH。'
        return $t
    }
    return @(Load-TargetsFromConfig)
}

function Get-AutoTargets {
    # 只查盘符根目录和它的下一层，按文件夹名匹配；不扫全盘、不递归
    $roots = @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | ForEach-Object { $_.Root })
    $cb = @()
    $wb = @()

    foreach ($r in $roots) {
        if ([string]::IsNullOrWhiteSpace($r)) { continue }
        # 先把根目录的直接子目录取出来，再逐个取它们的子目录，两段式，避免边遍历边扩容
        $level1 = @(Get-ChildItem -LiteralPath $r -Directory -ErrorAction SilentlyContinue)
        if ($level1.Count -eq 0) { continue }
        $candidates = @($level1)
        foreach ($d1 in $level1) {
            $candidates += @(Get-ChildItem -LiteralPath $d1.FullName -Directory -ErrorAction SilentlyContinue)
        }
        foreach ($dir in $candidates) {
            $d = ''
            if ($dir.Name -ieq 'dsh-ntr') {
                $d = Join-Path $dir.FullName 'cli\node_modules\@tencent-ai\codebuddy-code\dist'
            } elseif ($dir.Name -ieq 'WorkBuddy') {
                $d = Join-Path $dir.FullName 'resources\app.asar.unpacked\cli\dist'
            }
            if (-not $d) { continue }
            if (-not (Test-Path -LiteralPath $d -PathType Container)) { continue }
            $main = Join-Path $d 'codebuddy.js'
            $head = Join-Path $d 'codebuddy-headless.js'
            $lite = Join-Path $d 'codebuddy-lite-wb.mjs'
            if ((Test-Path -LiteralPath $main) -and (Test-Path -LiteralPath $head) -and (Test-Path -LiteralPath $lite)) {
                $cb += @($main, $head, $lite)
            } elseif ((Test-Path -LiteralPath $lite) -and ($dir.Name -ieq 'WorkBuddy')) {
                $wb += $lite
            }
        }
    }

    $cache = @()
    if (-not [string]::IsNullOrWhiteSpace($userProfile)) {
        $cp = [System.IO.Path]::Combine($userProfile, '.dsh\dsh-ntr\model-catalog.json')
        if (Test-Path -LiteralPath $cp) { $cache += $cp }
    }

    if ($cb.Count -eq 0) { return @() }
    if ($cache.Count -eq 0) {
        # 缓存文件要 DSH 启动过一次才会生成；缺了不阻断，先补程序文件
        Write-Host '[自动识别] 没找到 DSH 模型缓存（model-catalog.json），先只补程序文件；启动一次 DSH 后再运行一次即可补上缓存。'
    }

    $all = @(@($cb) + @($wb) + @($cache) | Select-Object -Unique)
    $json = [ordered]@{ targets = @($all) } | ConvertTo-Json -Depth 3
    [System.IO.File]::WriteAllText($configPath, $json, $utf8)
    $cbSets = [int][math]::Round($cb.Count / 3)
    Write-Host ("[自动识别] 已找到 CodeBuddy 程序 " + $cbSets + " 份、WorkBuddy 程序 " + $wb.Count + " 份、DSH 缓存 " + $cache.Count + " 份，共 " + $all.Count + " 个文件。")
    return $all
}

if ($Restore) {
    # 还原只依赖备份，不弹任何询问
    $targets = @(Load-TargetsFromConfig)
    if ($targets.Count -eq 0) { $targets = @(Get-AutoTargets) }
    if ($targets.Count -eq 0) { Write-Output '找不到可还原的文件：没有路径配置，也没有自动识别到程序文件。' }
} elseif ($Auto) {
    $autoTargets = @(Get-AutoTargets)
    if ($autoTargets.Count -gt 0) {
        $targets = $autoTargets
    } else {
        # 自动识别失败：忽略旧配置，强制走人工指路，然后照常打补丁
        Write-Host '[自动识别] 没找到完整的程序文件或缓存，转为人工指路（本次会问你几个文件夹）。'
        $targets = @(Initialize-Targets -ForceSetup $true)
    }
} else {
    $targets = Initialize-Targets
}

# 顺序：长串在前，避免短串先替换造成干扰
$mapping = [ordered]@{
    'name:"Allow for this session"'                     = 'name:"本次会话允许"'
    'name:"Allow once"'                                 = 'name:"允许一次"'
    'name:"Always Allow"'                               = 'name:"始终允许"'
    'name:"Allow"'                                      = 'name:"允许"'
    'name:"Reject"'                                     = 'name:"拒绝"'
    'name:"Exit plan mode"'                             = 'name:"退出计划模式"'
    'message:`Approval required for ${eA.name}`'        = 'message:`需要批准：${eA.name}`'
    'summary:"Approval required for the final tool action."' = 'summary:"需要批准最后一步工具操作。"'

    # 会话配置面板：思考强度 / 上下文 / 沙箱 / 多任务 / 主 Agent
    'name:"Deep Thinking"'                              = 'name:"深度思考"'
    'description:"Choose reasoning effort level for this session"' = 'description:"选择本会话的推理强度"'
    'name:"Minimal"'                                    = 'name:"最低"'
    'description:"Briefest reasoning"'                  = 'description:"最简短的推理"'
    'name:"Low"'                                        = 'name:"低"'
    'description:"Light reasoning"'                     = 'description:"轻度推理"'
    'name:"Medium"'                                     = 'name:"中"'
    'description:"Balanced reasoning"'                  = 'description:"均衡推理"'
    'name:"High"'                                       = 'name:"高"'
    'description:"Deep reasoning"'                      = 'description:"深入推理"'
    'name:"X-High"'                                     = 'name:"极高"'
    'description:"Very deep reasoning"'                 = 'description:"极强的推理"'
    'name:"Max"'                                        = 'name:"最大"'
    'description:"Maximum reasoning effort"'            = 'description:"最高推理强度"'
    'name:"Off"'                                        = 'name:"关闭"'
    'description:"Standard response without extended thinking"' = 'description:"标准回答，不启用扩展思考"'
    'name:"On (default)"'                               = 'name:"开启（默认）"'
    'description:"Use the model default effort"'        = 'description:"使用模型默认推理强度"'
    'name:"Context"'                                    = 'name:"上下文"'
    'description:"Choose context window budget for this session"' = 'description:"选择本会话的上下文预算"'
    'description:`${formatContextWindowOption(eA)} context budget`' = 'description:`${formatContextWindowOption(eA)} 上下文预算`'
    'description:`${i} context budget`'                 = 'description:`${i} 上下文预算`'
    'name:"Sandbox"'                                    = 'name:"沙箱"'
    'description:"Run shell commands inside the sandbox-cli isolation layer"' = 'description:"在 sandbox-cli 隔离层中运行 Shell 命令"'
    'name:"Sandbox Environment"'                        = 'name:"沙箱环境"'
    'description:"Bash/PowerShell commands run inside the sandbox and require escalation to touch the host"' = 'description:"Bash/PowerShell 命令在沙箱中运行，访问主机需要提权"'
    'name:"Local Environment"'                          = 'name:"本地环境"'
    'description:"Commands run with full user permissions (no sandbox isolation)"' = 'description:"命令以当前用户完整权限运行（无沙箱隔离）"'
    'name:"Multitask"'                                  = 'name:"多任务"'
    'description:"Coordinate detached workers while keeping the current agent mode"' = 'description:"在当前 Agent 模式下协调后台子任务"'
    'name:"Main Agent"'                                 = 'name:"主 Agent"'
    'description:"Select the agent this session runs as"' = 'description:"选择本会话使用的 Agent"'
    'name:"Delegate"'                                   = 'name:"委派"'
    'description:"Coordinator only dispatches workers; permission mode is unchanged"' = 'description:"协调者只派发子任务，权限模式不变"'

    # DSH 缓存的 model-catalog.json（带空格的 JSON 写法，里面部分模型的选项仍是旧英文）
    '"name": "Deep Thinking"'                            = '"name": "深度思考"'
    '"description": "Choose reasoning effort level for this session"' = '"description": "选择本会话的推理强度"'
    '"name": "Minimal"'                                  = '"name": "最低"'
    '"description": "Briefest reasoning"'                = '"description": "最简短的推理"'
    '"name": "Low"'                                      = '"name": "低"'
    '"description": "Light reasoning"'                   = '"description": "轻度推理"'
    '"name": "Medium"'                                   = '"name": "中"'
    '"description": "Balanced reasoning"'                = '"description": "均衡推理"'
    '"name": "High"'                                     = '"name": "高"'
    '"description": "Deep reasoning"'                    = '"description": "深入推理"'
    '"name": "X-High"'                                   = '"name": "极高"'
    '"description": "Very deep reasoning"'               = '"description": "极强的推理"'
    '"name": "Max"'                                      = '"name": "最大"'
    '"description": "Maximum reasoning effort"'          = '"description": "最高推理强度"'
    '"name": "Off"'                                      = '"name": "关闭"'
    '"description": "Standard response without extended thinking"' = '"description": "标准回答，不启用扩展思考"'
    '"name": "On (default)"'                             = '"name": "开启（默认）"'
    '"description": "Use the model default effort"'      = '"description": "使用模型默认推理强度"'
    '"name": "Context"'                                  = '"name": "上下文"'
    '"description": "Choose context window budget for this session"' = '"description": "选择本会话的上下文预算"'
    '"name": "Sandbox"'                                  = '"name": "沙箱"'
    '"description": "Run shell commands inside the sandbox-cli isolation layer"' = '"description": "在 sandbox-cli 隔离层中运行 Shell 命令"'
    '"name": "Sandbox Environment"'                      = '"name": "沙箱环境"'
    '"description": "Bash/PowerShell commands run inside the sandbox and require escalation to touch the host"' = '"description": "Bash/PowerShell 命令在沙箱中运行，访问主机需要提权"'
    '"name": "Local Environment"'                        = '"name": "本地环境"'
    '"description": "Commands run with full user permissions (no sandbox isolation)"' = '"description": "命令以当前用户完整权限运行（无沙箱隔离）"'
    '"name": "Main Agent"'                               = '"name": "主 Agent"'
    '"description": "Select the agent this session runs as"' = '"description": "选择本会话使用的 Agent"'
    '"name": "Delegate"'                                 = '"name": "委派"'
    '"description": "Coordinator only dispatches workers; permission mode is unchanged"' = '"description": "协调者只派发子任务，权限模式不变"'

    # 权限模式下拉（CodeBuddy bundle 与 DSH 缓存两种写法）
    'name:"Permission Mode"'                            = 'name:"权限模式"'
    'name:"Always Ask"'                                 = 'name:"每次询问"'
    'name:"Accept Edits"'                               = 'name:"自动接受编辑"'
    'name:"Plan"'                                       = 'name:"计划模式"'
    'name:"Auto"'                                       = 'name:"自动审查"'
    'name:"Don''t Ask"'                                 = 'name:"不再询问"'
    'name:"Bypass Permissions"'                         = 'name:"跳过权限确认"'
    'name:"Full Access"'                                = 'name:"完全访问"'
    'description:"Prompts for permission on first use of each tool"' = 'description:"每个工具首次使用时询问权限"'
    'description:"Automatically accepts file edit permissions for the session"' = 'description:"本会话自动接受文件编辑权限"'
    'description:"Claude can analyze but not modify files or execute commands"' = 'description:"可以分析但不能修改文件或执行命令"'
    'description:"Agent can analyze but not modify files or execute commands"' = 'description:"可以分析但不能修改文件或执行命令"'
    'description:"An AI reviewer checks each action that would otherwise ask for approval and approves or denies it. A failed review blocks only that action; it never falls back to a prompt or leaves auto mode."' = 'description:"AI 审查器会检查每个本该询问的操作并批准或拒绝；审查失败只阻止该操作，不回退到询问，也不退出自动模式"'
    'description:"Never shows permission prompts; runs pre-approved and safe actions, denies anything that would require approval"' = 'description:"不显示权限提示；运行已预批准且安全的操作，拒绝其他需要批准的操作"'
    'description:"Does not show permission prompts; pre-approved and safe read-only actions run, everything else that would prompt is denied"' = 'description:"不显示权限提示；运行已预批准的只读安全操作，其他需要批准的操作一律拒绝"'
    'description:"Skips all permission prompts"'        = 'description:"跳过所有权限提示"'
    'description:"Skips ALL permission checks including dangerous commands for all agents"' = 'description:"跳过所有权限检查，包括所有 Agent 的危险命令"'
    '"name": "Permission Mode"'                         = '"name": "权限模式"'
    '"name": "Always Ask"'                              = '"name": "每次询问"'
    '"name": "Accept Edits"'                            = '"name": "自动接受编辑"'
    '"name": "Plan"'                                    = '"name": "计划模式"'
    '"name": "Auto"'                                    = '"name": "自动审查"'
    '"name": "Don''t Ask"'                              = '"name": "不再询问"'
    '"name": "Bypass Permissions"'                      = '"name": "跳过权限确认"'
    '"name": "Full Access"'                             = '"name": "完全访问"'
    '"description": "Prompts for permission on first use of each tool"' = '"description": "每个工具首次使用时询问权限"'
    '"description": "Automatically accepts file edit permissions for the session"' = '"description": "本会话自动接受文件编辑权限"'
    '"description": "Agent can analyze but not modify files or execute commands"' = '"description": "可以分析但不能修改文件或执行命令"'
    '"description": "Claude can analyze but not modify files or execute commands"' = '"description": "可以分析但不能修改文件或执行命令"'
    '"description": "An AI reviewer checks each action that would otherwise ask for approval and approves or denies it. A failed review blocks only that action; it never falls back to a prompt or leaves auto mode."' = '"description": "AI 审查器会检查每个本该询问的操作并批准或拒绝；审查失败只阻止该操作，不回退到询问，也不退出自动模式"'
    '"description": "Never shows permission prompts; runs pre-approved and safe actions, denies anything that would require approval"' = '"description": "不显示权限提示；运行已预批准且安全的操作，拒绝其他需要批准的操作"'
    '"description": "Does not show permission prompts; pre-approved and safe read-only actions run, everything else that would prompt is denied"' = '"description": "不显示权限提示；运行已预批准的只读安全操作，其他需要批准的操作一律拒绝"'
    '"description": "Skips all permission prompts"'     = '"description": "跳过所有权限提示"'
    '"description": "Skips ALL permission checks including dangerous commands for all agents"' = '"description": "跳过所有权限检查，包括所有 Agent 的危险命令"'
}

$mode = if ($Restore) { 'RESTORE' } elseif ($Apply -and -not $DryRun) { 'APPLY' } else { 'DRY-RUN' }
Write-Output "=== 中文界面补丁 [$mode] ==="

$failed = @()

foreach ($path in $targets) {
    if ([string]::IsNullOrWhiteSpace($path)) { continue }
    $name = Get-FriendlyName -Path $path
    if (-not (Test-Path -LiteralPath $path)) {
        Write-Output "跳过（文件不存在）：$path"
        continue
    }

    try {
        if ($Restore) {
            $bak = "$path.bak"
            if (Test-Path -LiteralPath $bak) {
                if ($DryRun) {
                    Write-Output "预览还原：$path <= $bak"
                } else {
                    Copy-Item -LiteralPath $bak -Destination $path -Force
                    Write-Output "已还原：$path"
                }
            } else {
                Write-Output "无备份，跳过：$path"
            }
            continue
        }

        $content = [System.IO.File]::ReadAllText($path, $utf8)
        $new = $content
        $hits = @()

        foreach ($key in $mapping.Keys) {
            if ($new.IndexOf($key, [System.StringComparison]::Ordinal) -lt 0) { continue }
            $n = [regex]::Matches($new, [regex]::Escape($key)).Count
            $new = $new.Replace($key, $mapping[$key])
            $hits += "$key x$n"
        }

        # 不同 bundle 里变量名不同（eA / t / ...），用通配处理剩余提示语
        $generic = 'Approval required for \$\{(\w+)\.name\}'
        $n = [regex]::Matches($new, $generic).Count
        if ($n -gt 0) {
            $new = [regex]::Replace($new, $generic, {
                param($m)
                '需要批准：${' + $m.Groups[1].Value + '.name}'
            })
            $hits += "Approval required for `${var.name} x$n"
        }

        if ($hits.Count -eq 0) {
            if (Test-HasChinese $content) {
                Write-Output "$name : 无需修改（已是中文）"
            } else {
                Write-Output "$name : 未匹配到任何条目（CodeBuddy 可能改了英文原文，请反馈）"
            }
            continue
        }

        # 替换后仍残留的英文条目数：说明有新版本新增文案，或脚本识别不到
        $residual = 0
        foreach ($key in $mapping.Keys) {
            if ($new.IndexOf($key, [System.StringComparison]::Ordinal) -ge 0) { $residual++ }
        }

        Write-Output "$name : $($hits -join ' | ')"
        if ($residual -gt 0) {
            Write-Output "  提示：还有 $residual 条英文条目没有对应译文（可能是新版本新增的界面文案）"
        }

        if ($Apply -and -not $DryRun) {
            $bak = "$path.bak"
            $hadChinese = Test-HasChinese $content
            if (-not (Test-Path -LiteralPath $bak)) {
                [System.IO.File]::WriteAllText($bak, $content, $utf8)
                Write-Output "  已备份 -> $bak"
            } elseif (-not $hadChinese) {
                # 备份已存在但当前文件是纯英文，说明软件升级过：用新版英文原文刷新备份
                [System.IO.File]::WriteAllText($bak, $content, $utf8)
                Write-Output "  已更新备份（检测到新版本）-> $bak"
            } else {
                Write-Output "  备份已存在且当前文件已含中文，保留原备份（需要彻底还原请重装软件）"
            }

            [System.IO.File]::WriteAllText($path, $new, $utf8)

            # JSON 文件写完校验一次，坏了就用备份回滚，避免把 DSH 弄成起不来
            if ($path -match '\.json$') {
                $ok = $true
                try { [void]($new | ConvertFrom-Json) } catch { $ok = $false }
                if (-not $ok) {
                    if (Test-Path -LiteralPath $bak) {
                        Copy-Item -LiteralPath $bak -Destination $path -Force
                        Write-Output "  [回滚] 替换后 JSON 校验失败，已用备份还原"
                    } else {
                        Write-Output "  [警告] 替换后 JSON 校验失败，且没有备份，请手动还原"
                    }
                    $failed += $path
                    continue
                }
            }

            Write-Output "  已打补丁"
        }
    } catch {
        Write-Output "[失败] $name : $($_.Exception.Message)"
        $failed += $path
    }
}

$missing = @($targets | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and -not (Test-Path -LiteralPath $_) })
if ($missing.Count -gt 0) {
    Write-Output "警告：以下 $($missing.Count) 个路径找不到文件，补丁未应用到它们："
    foreach ($m in $missing) { Write-Output "  $m" }
    if ($Restore) {
        Write-Output "这些路径找不到文件，无法还原；请确认对应软件是否还在原位置。"
    } else {
        Write-Output "请双击「配置路径.cmd」重新指定，或确认对应软件/插件已安装。"
    }
}

if ($failed.Count -gt 0) {
    Write-Output "有 $($failed.Count) 个文件处理失败（可能被占用）："
    foreach ($f in $failed) { Write-Output "  $f" }
    Write-Output "请完全退出 DSH 和 WorkBuddy（含托盘图标）后重试。"
}

Write-Output "=== 完成 ==="
if ($mode -eq 'DRY-RUN') {
    if ($Restore) {
        Write-Output "这是预览。要实际还原请双击「卸载中文补丁.cmd」。"
    } else {
        Write-Output "这是预览。要实际安装请双击「一键安装.cmd」（自动识别）或「安装中文补丁.cmd」（用已保存路径）。"
    }
}
