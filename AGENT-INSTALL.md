# AGENT-INSTALL.md — 交给 agent 执行的安装交接说明

> **给用户的用法**：把整个补丁文件夹交给你的 agent，然后发这一句：
> 「按 AGENT-INSTALL.md 安装这个中文补丁，装完告诉我改了哪些文件。」
>
> **给 agent 的用法**：本文件是自包含的任务说明，不需要再向用户确认细节。按「执行流程」一步步做，遇到「失败处理」里列出的情况才需要询问用户。

---

## 1. 任务目标

把 `apply-chinese-permission-patch.ps1` 应用到本机的 CodeBuddy ACP 打包文件上，使 DSH（deepseek-harness）和 WorkBuddy 里的权限弹窗、权限模式下拉、会话配置面板显示中文。

**成功标准**：脚本以 `-Apply` 运行完毕，输出 `=== 完成 ===`，且每个目标文件都报告了具体命中项（而不是「无需修改」）；随后 `-DryRun` 复跑应全部显示「无需修改」。

## 2. 环境前提

| 项 | 要求 |
| --- | --- |
| 操作系统 | Windows 10 / 11 |
| PowerShell | 系统自带 5.1 或更高，无需安装 |
| 执行身份 | **与平时运行 DSH 的同一个 Windows 用户，非管理员**。提权到其它账户会导致用户目录不同、路径判断出错 |
| 前置状态 | DSH 与 WorkBuddy 已完全退出（含托盘），否则文件被占用 |

先确认版本与进程：

```powershell
$PSVersionTable.PSVersion.ToString()
Get-Process | Where-Object { $_.ProcessName -match 'WorkBuddy|CodeBuddy|dsh' } | Select-Object ProcessName, Id
```

若有进程残留，提示用户手动退出；**不要**自行 `Stop-Process` 强杀编辑器，可能丢用户数据。

## 3. 目标文件

脚本只改下面 5 个文件（第 4 个可选），不碰其它任何文件：

| # | 文件 | 典型位置 | 必须 |
| --- | --- | --- | --- |
| 1 | `codebuddy.js` | `<DSH>\cli\node_modules\@tencent-ai\codebuddy-code\dist` | 是 |
| 2 | `codebuddy-headless.js` | 同上 | 是 |
| 3 | `codebuddy-lite-wb.mjs` | 同上 | 是 |
| 4 | `codebuddy-lite-wb.mjs` | `<WorkBuddy 安装目录>\resources\app.asar.unpacked\cli\dist` | 否 |
| 5 | `model-catalog.json` | `%USERPROFILE%\.dsh\dsh-ntr` | 是 |

`<DSH>` 是名为 `dsh-ntr` 的安装目录（如 `D:\dsh-ntr`）。**不要全盘扫描**，按下面的探测脚本查盘符根目录和它的一层子目录即可。

## 4. 执行流程

### 第 1 步：定位三个文件夹

在补丁目录下执行（只读探测，不写任何文件）：

```powershell
$roots = @(Get-PSDrive -PSProvider FileSystem | ForEach-Object { $_.Root.TrimEnd('\') })
$dshDist = ''; $wbDist = ''; $cacheDir = ''

foreach ($r in $roots) {
    $dirs = @(Get-ChildItem -LiteralPath $r -Directory -ErrorAction SilentlyContinue)
    foreach ($d1 in $dirs) {
        $dirs += @(Get-ChildItem -LiteralPath $d1.FullName -Directory -ErrorAction SilentlyContinue)
    }
    foreach ($d in $dirs) {
        if ($d.Name -ieq 'dsh-ntr') {
            $c = Join-Path $d.FullName 'cli\node_modules\@tencent-ai\codebuddy-code\dist'
            if ((Test-Path -LiteralPath (Join-Path $c 'codebuddy.js')) -and
                (Test-Path -LiteralPath (Join-Path $c 'codebuddy-headless.js')) -and
                (Test-Path -LiteralPath (Join-Path $c 'codebuddy-lite-wb.mjs'))) { $dshDist = $c }
        }
        if ($d.Name -ieq 'WorkBuddy') {
            $c = Join-Path $d.FullName 'resources\app.asar.unpacked\cli\dist'
            if (Test-Path -LiteralPath (Join-Path $c 'codebuddy-lite-wb.mjs')) { $wbDist = $c }
        }
    }
}

$c = Join-Path $env:USERPROFILE '.dsh\dsh-ntr'
if (Test-Path -LiteralPath (Join-Path $c 'model-catalog.json')) { $cacheDir = $c }

"dshDist  = $dshDist"
"wbDist   = $wbDist"
"cacheDir = $cacheDir"
```

判定规则：

- `dshDist` 和 `cacheDir` 都非空 → 继续第 2 步。
- `dshDist` 为空 → 说明 DSH 不在盘符两层以内。**停下来问用户**：「DSH 装在哪个盘/目录？」，拿到路径后按同样结构拼出 `…\cli\node_modules\@tencent-ai\codebuddy-code\dist` 并校验三个文件存在。不要自己全盘搜索。
- `cacheDir` 为空 → 说明 DSH 还没启动过或用户换过账户。提示用户「先启动一次 DSH，让它生成模型缓存，然后关掉再继续」。
- `wbDist` 为空 → 正常，用户没装 WorkBuddy 或装在其它的盘两层以外；跳过即可，不要追问。

### 第 2 步：写入路径配置

`patch-paths.json` 是个人文件，可以放心覆盖。用 `folders` 格式（顺序：DSH dist、WorkBuddy dist、缓存目录；没有的写空串）：

```powershell
# 先 cd 到补丁所在目录，再执行（$PSScriptRoot 在交互式终端里为空，用 Get-Location 更稳）
$cfg = [ordered]@{ folders = @($dshDist, $wbDist, $cacheDir) } | ConvertTo-Json -Depth 3
[System.IO.File]::WriteAllText((Join-Path (Get-Location).Path 'patch-paths.json'), $cfg, (New-Object System.Text.UTF8Encoding($false)))
```

注意用无 BOM 的 UTF-8 写入（脚本按 UTF-8 读取，BOM 会导致 JSON 解析失败）。

### 第 3 步：先预览，再应用

```powershell
# 预览：只打印命中项，不写文件
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-chinese-permission-patch.ps1 -DryRun

# 确认预览有命中项后，再实际应用
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-chinese-permission-patch.ps1 -Apply
```

判断预览结果：

- 每个必须文件都出现 `CodeBuddy 主程序 : name:"Allow" x2 | ...` 这类命中明细 → 可以 `-Apply`。
- 出现 `无需修改（已是中文或版本不匹配）` → 见「失败处理」第 3 条，**不要**硬着头皮 `-Apply` 后宣称成功。

> **不要**用 `-Auto` 代替上面两步：`-Auto` 在自动识别失败时会弹出交互式提问（`Read-Host`），在非交互终端里会直接挂住。`-Auto -Apply` 只适合用户自己双击 `.cmd` 的场景。

### 第 4 步：验收

```powershell
# 复跑预览：应全部显示「无需修改」
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-chinese-permission-patch.ps1 -DryRun

# 确认备份存在
Get-ChildItem -Path $dshDist, $cacheDir -Filter *.bak | Select-Object FullName, Length, LastWriteTime
```

验收通过需同时满足：

1. 复跑预览时，每个改过的文件都是「无需修改」。
2. 每个被修改的文件旁边都有同名 `.bak`，且 `.bak` 里不含中文（说明备份的是英文原版）。
3. 没有出现「路径找不到文件」的警告。

最后提示用户：**重新打开 DSH，界面即变为中文**。

## 5. 向用户汇报的格式

```
已安装完成。

修改的文件：
- codebuddy.js              命中 21 处
- codebuddy-headless.js     命中 21 处
- codebuddy-lite-wb.mjs     命中 21 处
- model-catalog.json        命中 14 处
（WorkBuddy 版：未安装，已跳过）

备份：以上文件同级目录下的 .bak
验收：复跑预览全部「无需修改」
下一步：重新打开 DSH 即可看到中文界面
回滚：双击「卸载中文补丁.cmd」，或 powershell -File .\apply-chinese-permission-patch.ps1 -Restore
```

命中数按脚本真实输出填写，**不要凑数、不要把「无需修改」写成成功**。

## 6. 失败处理

| 现象 | 处理 |
| --- | --- |
| `无法加载文件 … 未数字签名` | 用 `powershell -NoProfile -ExecutionPolicy Bypass -File …` 调用（上面命令已含）。这是本机执行策略限制，不改系统设置 |
| `拒绝访问` / 写入失败 | 文件被 DSH/WorkBuddy 占用。让用户完全退出后重试；不要强杀进程 |
| 某文件「无需修改」但其它文件命中 | 版本不匹配。如实报告「该文件未匹配到对应的英文原文」，说明需要更新脚本里的映射表，不要伪造成功 |
| 全部「无需修改」 | 用户可能已打过补丁（看 `.bak` 是否存在），或 CodeBuddy 版本已变。先查 `.bak`；无 `.bak` 则判定为版本不匹配，停止并报告 |
| 找不到 `model-catalog.json` | 让用户启动一次 DSH 再退出，缓存会自动生成 |
| 找不到 DSH dist 三件套 | 让用户提供 DSH 安装目录，只校验该目录，不要全盘搜索 |
| 用户中途想撤销 | 立即 `-Restore` 还原，再说明现状 |

## 7. 硬性约束（必须遵守）

1. **只允许**修改第 3 节列出的 5 个文件，以及生成它们对应的 `.bak` 和 `patch-paths.json`。不改系统设置、不改注册表、不动其它 `dist` 文件。
2. **不要用编辑器手工改 bundle 文件**。必须通过脚本执行，否则没有 `.bak`、映射也不一致，无法回滚。
3. **不要删除或覆盖已有的 `.bak`**（除非脚本自己判断版本更新后刷新）。那是唯一的还原依据。
4. **不要用管理员权限**运行，不要切换到别的账户。
5. **不要联网下载**任何东西，补丁本身不依赖网络。
6. 不做「顺便优化」：不重装、不升级 DSH、不改 PATH、不清理缓存。
7. 失败就说失败：报告「哪些文件没改成、当前是什么状态、需要用户做什么」，不要用「应该可以了」收尾。

## 8. 回滚

任何时候执行下面任一方式即可恢复英文：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-chinese-permission-patch.ps1 -Restore
```

或双击 `卸载中文补丁.cmd`。还原逻辑是 `.bak` → 原文件覆盖，不依赖网络、不依赖补丁是否被升级覆盖过。

---

## 附：脚本行为速查

| 命令 | 行为 |
| --- | --- |
| `-DryRun`（默认） | 只读，打印每个文件的命中项与次数 |
| `-Apply` | 写 `.bak` 备份 → 替换 → 报告 |
| `-Setup` | 交互式询问三个文件夹，写 `patch-paths.json`，不修改目标文件 |
| `-Auto` | 自动识别路径并写配置；失败时转交互式提问（勿用于非交互环境） |
| `-Restore` | 用 `.bak` 覆盖回原文件 |

替换是按「长串优先」的精确字符串匹配 + 变量名正则兜底，不改变代码结构，只改显示文本。
