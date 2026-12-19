# dsh-ntr-zh-patch

> **⚠️ 已被上游内置中文取代（2026-12-19）。** dsh-ntr 已接受并合入内置中文界面（commit `58c7332`，随下个版本发布）：新版用户**无需安装本补丁**。之前打过补丁的，升级 dsh-ntr 后先双击「卸载中文补丁.cmd」还原英文文件，再在 dsh-ntr 界面语言里切换中文即可。本仓库仅保留给尚未升级的旧版。
>
> 上游内置覆盖：权限弹窗、权限模式下拉、会话配置面板及说明文字。`Approval required for …` 等无稳定 id 的自由文本按上游约定保持原文。

> **自制汉化补丁。** 上游项目：[GDWhisper/dsh-ntr](https://github.com/GDWhisper/dsh-ntr)（Apache-2.0）。
> 本仓库**只包含补丁脚本与安装说明，不包含上游的任何源码**。

把 **dsh-ntr（DSH）** 和 **WorkBuddy** 内嵌 CodeBuddy ACP 的英文界面文案换成中文。

- 适配版本：**CodeBuddy CLI 2.188.1**（实测 dsh-ntr 0.6.1 环境）
- 平台：Windows 10 / 11（系统自带 PowerShell 5.1 即可）
- 协议：[Apache-2.0](LICENSE)，与上游一致
- 下载：[最新版本](https://github.com/Tao-BlueChubbyFish/dsh-ntr-zh-patch/releases/latest) · [直接下载 ZIP](https://github.com/Tao-BlueChubbyFish/dsh-ntr-zh-patch/archive/refs/heads/main.zip)

只替换界面上的文字，不改任何逻辑、协议和功能。纯本地 PowerShell 脚本：无依赖、不联网、不留后台进程。

---

## 它翻译了什么

| 位置 | 原文 | 译文 |
| --- | --- | --- |
| 权限确认弹窗 | Allow once / Allow for this session / Always Allow / Allow / Reject | 允许一次 / 本次会话允许 / 始终允许 / 允许 / 拒绝 |
| 权限模式下拉 | Always Ask / Accept Edits / Plan / Auto / Don't Ask / Bypass Permissions / Full Access | 每次询问 / 自动接受编辑 / 计划模式 / 自动审查 / 不再询问 / 跳过权限确认 / 完全访问 |
| 会话配置面板 | Deep Thinking（Minimal → Max、Off）、Context、Sandbox、Multitask、Main Agent、Delegate | 深度思考（最低 → 最大、关闭）、上下文、沙箱、多任务、主 Agent、委派 |
| 提示语 | Approval required for …、Exit plan mode、Approval required for the final tool action. | 需要批准：…、退出计划模式、需要批准最后一步工具操作。 |

每一项下拉选项的**说明文字**也一并翻译，不只是标题。

## 它会改哪些文件

| 文件 | 所在位置 | 是否必须 |
| --- | --- | --- |
| `codebuddy.js`<br>`codebuddy-headless.js`<br>`codebuddy-lite-wb.mjs` | DSH 内置 CLI：`…\dsh-ntr\cli\node_modules\@tencent-ai\codebuddy-code\dist` | 必须 |
| `codebuddy-lite-wb.mjs` | WorkBuddy 安装目录：`…\WorkBuddy\resources\app.asar.unpacked\cli\dist` | 可选（没装 WorkBuddy 就跳过） |
| `model-catalog.json` | 用户缓存：`C:\Users\<用户名>\.dsh\dsh-ntr` | 必须 |

第一次应用时，每个文件旁边会生成一份 `xxx.bak` 原始备份。

---

## 安装

> 动手前请**完全退出 DSH 和 WorkBuddy**（含托盘图标），否则文件被占用会写不进去。

### 方式一：手动安装（普通用户）

1. 下载本仓库（`Code` → `Download ZIP`），解压到任意目录。
2. 双击 **`一键安装.cmd`**。
   - 脚本会自动在**盘符根目录及其下一层**查找名为 `dsh-ntr` 和 `WorkBuddy` 的文件夹，命中就写入配置并打补丁。
   - 不会全盘扫描，不会访问网络。
3. 若提示「自动识别不到」，按窗口里的三步指引操作：把对应文件夹**拖进黑窗口**后回车。
   - 第 2 步是 WorkBuddy，没装就输入 `skip`。
4. 看到 `=== 完成 ===` 后重新打开 DSH，界面就是中文了。

也可以拆成两步：先双击 **`配置路径.cmd`** 指定三个文件夹，再双击 **`安装中文补丁.cmd`** 应用。

### 方式二：交给 agent 安装

把整个补丁文件夹交给你的 agent（WorkBuddy、Claude Code、Cursor、Codex 等均可），然后说一句：

> 按 AGENT-INSTALL.md 安装这个中文补丁。

`AGENT-INSTALL.md` 是专门写给 agent 的交接说明，已经写清了：怎么定位目标文件、以什么顺序执行、验收标准、失败怎么处理、哪些事不许做。agent 不需要再回来问你细节。

### 方式三：命令行 / 脚本调用

```powershell
# 1) 预览：只打印将被修改的字符串和命中次数，不写文件
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-chinese-permission-patch.ps1 -DryRun

# 2) 自动识别路径并应用
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-chinese-permission-patch.ps1 -Auto -Apply

# 3) 使用已保存的路径应用（patch-paths.json）
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-chinese-permission-patch.ps1 -Apply

# 4) 交互式指定三个文件夹
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-chinese-permission-patch.ps1 -Setup

# 5) 还原
powershell -NoProfile -ExecutionPolicy Bypass -File .\apply-chinese-permission-patch.ps1 -Restore
```

参数一览：

| 参数 | 作用 |
| --- | --- |
| 无参数 / `-DryRun` | 预览模式（默认），只报告不修改 |
| `-Apply` | 实际写入，并生成 `.bak` 备份 |
| `-Setup` | 交互式指定文件夹，写入 `patch-paths.json` |
| `-Auto` | 自动识别路径；识别失败会自动转人工指路 |
| `-Restore` | 用 `.bak` 还原原文件 |

---

## 卸载与升级

| 场景 | 做法 |
| --- | --- |
| 卸载，恢复英文 | 双击 `卸载中文补丁.cmd`（等价于 `-Restore`），从 `.bak` 还原 |
| dsh-ntr / WorkBuddy 升级后又变英文 | 重新双击 `一键安装.cmd` 即可。脚本检测到文件已变回英文原版时会自动刷新 `.bak`，不会把旧版本备份留着 |
| 只想看看会改什么 | 双击 `配置路径.cmd` 或直接跑 `-DryRun` |

`.bak` 是唯一的回滚依据，**请不要手动删除**。

---

## 与上游的关系

- 本补丁**在安装时**对本地已安装的文件做字符串替换，**不重新分发** dsh-ntr 的任何代码。仓库里只有脚本、映射表和文档。
- 补丁会在每个被修改文件旁留下 `.bak`，对被改动文件留痕；原文版权归上游作者 GDWhisper 所有，见 [NOTICE](NOTICE)。
- 上游若愿意接收，这套映射表可以直接搬进 dsh-ntr 的 `locale/`，届时本补丁即可停止维护。
- 上游发版节奏较快，英文原文一变就可能匹配不到。匹配不到时脚本只报告「无需修改」，不会误改，但需要同步更新映射表。

## 工作原理

- CodeBuddy 的 ACP 前后端被内联打包进 `codebuddy.js` / `codebuddy-lite-wb.mjs`，界面文案以字符串常量形式存在于其中。
- 脚本按**从长到短**的顺序做精确字符串替换，避免短串先命中造成错译；变量名的差异（`eA.name` / `t.name`）用正则兜底。
- DSH 首次启动时会把模型与会话选项快照到 `model-catalog.json`，所以那里也要同步替换一遍。
- 每处修改前先写 `.bak`；替换后不改变任何代码结构，只改变显示文本。

## 常见问题

**双击后窗口一闪就没了？**
脚本里已经加了 `pause`。若仍然闪退，在该目录打开 PowerShell 手动执行上面的命令，报错信息会留在窗口里。

**提示「无需修改（已是中文或版本不匹配）」？**
两种可能：已经打过补丁；或者 dsh-ntr / CodeBuddy 版本升级后英文原文变了，`apply-chinese-permission-patch.ps1` 里的映射表需要同步更新。

**会破坏功能吗？**
不会改逻辑，也不联网。但它是**非官方修改**，软件升级会覆盖掉，也不受官方支持。

**杀毒软件报警？**
PowerShell 脚本读写本地文件容易被启发式规则误报。源码只有一个 `.ps1`，可以直接打开逐行看；建议先跑 `-DryRun` 确认改动范围。

**换电脑了怎么办？**
`patch-paths.json` 里存的是**本机绝对路径**，换机器后不要直接复制。双击 `配置路径.cmd` 重新指一次即可。

---

## 目录结构

```
.
├── apply-chinese-permission-patch.ps1   # 主脚本：替换 / 备份 / 还原
├── 一键安装.cmd                          # 自动识别路径 + 应用
├── 安装中文补丁.cmd                      # 用已保存路径应用
├── 配置路径.cmd                          # 交互式指定三个文件夹
├── 卸载中文补丁.cmd                      # 从 .bak 还原
├── README.md                            # 本文件
├── AGENT-INSTALL.md                     # 交给 agent 的安装交接说明
├── LICENSE                              # Apache-2.0
└── NOTICE                               # 上游版权与来源归属
```

`patch-paths.json` 是本机路径配置，含个人目录，不随仓库分发（已写入 `.gitignore`）。

## 许可证

- 本仓库的脚本与文档：**Apache License 2.0**，全文见 [LICENSE](LICENSE)。
- 上游 dsh-ntr：Copyright 2026 GDWhisper，同样为 Apache-2.0，见[上游 LICENSE](https://github.com/GDWhisper/dsh-ntr/blob/main/LICENSE)。
- **应用补丁后的 dsh-ntr 成品仍受上游许可证约束**，本仓库不改变这一点。

## 声明

非官方补丁，与 GDWhisper / dsh-ntr / 腾讯 / WorkBuddy 均无隶属关系。汉化不保证完全准确，按现状提供、不附带任何担保，使用风险自负。
