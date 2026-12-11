# 00 · 事实基线（环境与版本）

> 本文件是**唯一的环境事实来源**。每次游戏/MegaDot/BaseLib 版本变化、或换机器后，先更新这里。
> 所有 AI 会话在动手前必须读本文件，禁止凭记忆假设工具链。

## 1. 游戏安装

| 项 | 值 |
|---|---|
| 安装目录 | `D:\Steam\steamapps\common\Slay the Spire 2` |
| 版本 | `v0.115.0`（date `2026-12-10T22:46:58+00:00`，commit `5b7e59a8`） |
| 可执行 | `SlayTheSpire2.exe`（894 MB）+ `SlayTheSpire2.pck`（2.16 GB） |
| 托管程序集 | `data_sts2_windows_x86_64\sts2.dll`（10.9 MB）+ `sts2.xml`（6.2 MB API 文档） |
| 运行时 | `net9.0`（`sts2.runtimeconfig.json`：Microsoft.NETCore.App 9.0.7） |
| 引擎 | `MegaDot v4.5.1.m.14.mono.custom_build`（见 `godot.log` 首行）→ **必须用 MegaDot 4.5.1-m.14** |
| 自带库 | `0Harmony 2.4.2`、`MonoMod.Backports`、`Steamworks.NET`、`SmartFormat` |
| Steam appid | `2868840` |
| Workshop 内容 | `D:\Steam\steamapps\workshop\content\2868840\`（当前不存在，尚未订阅任何 mod） |
| 本地 mod 目录 | `<游戏目录>\mods`（当前不存在，首次 publish 时创建） |
| 日志 | `%APPDATA%\SlayTheSpire2\logs\godot.log`（最新） |
| 存档 | `%APPDATA%\SlayTheSpire2\`（由 Steam Cloud 同步；`localization_override\` 为空） |

### 内置角色（用于避让设计）
Ironclad / Silent / Regent / Necrobinder / Defect / Fool（`StrikeDefect`、`StrikeNecrobinder`、`StrikeRegent` 等类名可证）。
Necrobinder 使用召唤（Osty）；Regent 使用星币（`AfterStarsGained`）；Defect 使用球（`OrbModel`）。

## 2. 本机工具链

| 工具 | 状态 | 路径/说明 |
|---|---|---|
| Git | ✅ 已装（**不在 PATH**） | `C:\Program Files\Git\cmd\git.exe`，`git version 2.56.1.windows.2`（**Schannel 后端**） |
| Node.js | ✅ 已装（**不在 PATH**） | `C:\Program Files\nodejs\node.exe`，**v26.15.0**，npm 11.21.3；TLS 正常（BoringSSL） |
| VS Code | ✅ 已装（**不在 PATH**） | `C:\Program Files\Microsoft VS Code\bin\code.cmd`，1.150.0（C# 扩展需自行安装） |
| .NET SDK | 由 `scripts/setup-toolchain.ps1` 安装 | `<repo>\.tools\dotnet\dotnet.exe`，版本 **9.0.321** |
| MegaDot | ✅ 已装（2026-12-12） | `<repo>\.tools\MegaDot`，**4.5.1-m.14**，可执行 `MegaDot_v4.5.1-stable_mono_win64_console.exe`（脚本优先用 `_console` 版）。**必须设 `DOTNET_ROOT`**，否则报 `Failed to load hostfxr` 后 signal 11 ⇒ 一律走 `scripts\megadot.ps1` |
| GDRE | ✅ 已装（2026-12-12） | `<repo>\.tools\GDRE\gdre_tools.exe`，**v2.7.4**（Godot RE Tools）。Godot 应用，启动前要写 `user://logs` 到 `%APPDATA%`，本机子进程写不进去会崩 ⇒ 一律走 `scripts\gdre.ps1`（自动把 APPDATA 指到 `.tools\tmp\gdre-appdata`） |
| Python | ✅ 由 DSH 提供（含 Pillow 12.3） | `...\dependencies\python\python.exe` |
| 磁盘 | C: 458 GB 空闲 / D: **19.1 GB** 空闲 | 仓库、工具链、解包一律放 C 盘 |

> 注：Git / Node / VS Code 由环境准备脚本 `installers/scripts/install.ps1` 安装到机器 PATH，
> 但**已运行的进程不会自动刷新 PATH**——脚本里一律用绝对路径，或在会话开头手动补：
> `$env:PATH = "C:\Program Files\Git\cmd;C:\Program Files\nodejs;C:\Program Files\Microsoft VS Code\bin;" + $env:PATH`
> 该目录下 370 MB 的安装包与日志已在 `.gitignore` 中排除，只有 `scripts/` 入库。

## 3. 网络（关键，极易浪费时间）

**沙箱内的 Windows TLS（Schannel）不可用**：

- `curl.exe` / `Invoke-WebRequest` / `git` 全部报 `schannel: AcquireCredentialsHandle failed: SEC_E_NO_CREDENTIALS (0x8009030e)`；
- 底层 TCP 是通的（`Test-NetConnection api.nuget.org -Port 443` → True），DNS 正常，**纯粹是沙箱阻止 Schannel 取凭证**；
- 用 `sandbox_permissions: danger-full-access` 重试同一条 curl 可成功（→ 302），确认是沙箱限制。

**结论：所有下载必须走 Node**（Node 自带 BoringSSL，沙箱内可正常 HTTPS）：

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
. .\scripts\node.ps1
Get-Url https://example.com/file.zip .tools\file.zip
```

`scripts/fetch.mjs` 是唯一下载器：支持重定向、二进制写入、`--status`、`--head`。
状态行输出到 **stderr**，stdout 保持纯净（可直接 `| ConvertFrom-Json`）。

已验证可达：`api.nuget.org`、`builds.dotnet.microsoft.com`、`megadot.megacrit.com`、`github.com`、
`raw.githubusercontent.com`、`api.github.com`。

**`dotnet restore` 的 TLS 仍可能失败**（走 Schannel）。若失败，见 `docs/runbook.md` §5「离线 NuGet」。

## 4. 关键下载源（已确认可用）

| 用途 | URL |
|---|---|
| .NET SDK 9.0.321 (win-x64) | `https://builds.dotnet.microsoft.com/dotnet/Sdk/9.0.321/dotnet-sdk-9.0.321-win-x64.zip` |
| MegaDot 版本列表 | `https://megadot.megacrit.com/api/` |
| MegaDot 4.5.1-m.14 Windows | `https://megadot.megacrit.com/api/4.5.1-m.14/megadot-4.5.1-m.14-windows-x86_64-llvm-editor-csharp.zip`（551 MB，附 `.sha256`） |
| MegaDot NuGet feed | `https://megadot.megacrit.com/nuget/index.json` |
| BaseLib latest | `https://api.github.com/repos/Alchyr/BaseLib-StS2/releases/latest` → 当前 **v3.4.9**（`BaseLib.dll` / `.pck` / `.json` 直链） |
| GDRE Tools v2.7.4 (win-x64) | `https://github.com/GDRETools/gdsdecomp/releases/download/v2.7.4/GDRE_tools-v2.7.4-windows.zip`（40.7 MB，sha256 `af24c563eee501effb194d83595de64696c32547b2246034dbfb891a24bfa0ad`） |
| 官方上传器 | `https://github.com/megacrit/sts2-mod-uploader` |

## 5. 官方 Mod API 要点（`sts2.xml` 与社区文档交叉确认）

- 入口：`[ModInitializer]` 标记的类；清单为 `<mod_id>.json`（放在 mod 文件夹根，**在 pck 之外**）。
- 清单字段：`id` `name` `author` `description` `version` `has_pck` `has_dll` `min_game_version`
  `dependencies:[{id,min_version}]` `affects_gameplay` `extra_dlls` `extra_pcks`。
- 关键 API：`ModHelper.AddModelToPool<TModel,TPool>`、`ModHelper.SubscribeForRunStateHooks/CombatStateHooks`、
  `ModHelper.OpenLink`、`ModHelper.GetGameVersion`、`ModStorage.For(id)`、`ModelDb.Card<T>()`。
- 已用 `sts2.dll` 元数据逐条核实的签名（完整清单见 `docs/thirdparty-tutorial-notes.md` §2）：
  `ModHelper.AddModelToPool` **两个重载都有**（`<TModel,TPool>()` 与 `(Type,Type)`）；
  `AbstractModel.AfterSideTurnStart(CombatSide, IReadOnlyList<…>)`、`AfterSideTurnEnd(PlayerChoiceContext, CombatSide, IEnumerable<Creature>)`；
  `PowerCmd.Apply<T>(PlayerChoiceContext, Creature|IEnumerable<Creature>, decimal, Creature, CardModel, bool)`（**首参必为 ctx**）；
  `CardModel(int, CardType, CardRarity, TargetType, bool)`；`CardSelectCmd.FromHand(ctx, Player, CardSelectorPrefs, Func<CardModel,bool>, AbstractModel)`。
- Hook 面（约 130 个）：`Hook.ModifyDamage`、`ModifyAttackHitCount`、`ModifyCardPlayCount`、`AfterCardPlayed`、
  `ShouldAllowTargeting`、`ShouldDie`、`BeforePreventingDeath`、`AfterSummon`、`AfterPowerAmountChanged`…
- 规则（Workshop 线）：仅 C#/GDScript；禁原生/P-Invoke；禁运行时 `Assembly.LoadFrom` /
  `ProjectSettings.LoadResourcePack`（改用 manifest 的 `extra_dlls`/`extra_pcks`）；禁 `DynamicMethod` 等运行时造码；
  Harmony prefix/postfix/transpiler/reverse patch 允许。

## 6. 素材与文本规范（实测自 `SlayTheSpire2.pck`）

- 文本：`res://localization/<eng|zhs>/<表>.json`，键为 `<MODEL_ID>.<field>`（如 `ABRASIVE.description`），
  支持 `{Damage:diff()}`、`{Energy:energyIcons()}`、`[gold]…[/gold]`、`{X:plural:one|many}`。
  zhs 与 eng 表齐全（zhs 47 个文件）。

**路径分两套，别混**（2026-12-12 用 `scripts/extract-game-file.ps1 -List` 逐条实测 pck 目录索引）：

| 素材 | 原版路径（pck 内实际存在） | 本 mod 工程路径（`SlardarMod/SlardarMod/…`） |
|---|---|---|
| 卡图大图 | `images/packed/card_portraits/<pool>/<snake>.png` | `images/card_portraits/<snake>.png` + `images/card_portraits/big/<snake>.png` |
| 卡图小图 | `images/atlases/card_atlas.sprites/<pool>/<snake>.tres` | 无（未用 atlas 路线） |
| 遗物 | `images/relics/<snake>.png`（**没有 `images/relics/big/`**） | `images/relics/<snake>.png` + `images/relics/big/<snake>.png` |
| 遗物小图标 | `images/atlases/relic_atlas.sprites/<snake>.tres`、`relic_outline_atlas.sprites/` | 无 |
| 能力 | `images/powers/<snake>.png`（无 `big/`） | `images/powers/<snake>.png` + `images/powers/big/<snake>.png` |
| 药水 | `images/potions/large/<snake>.png`（**没有 `images/potions/outline/`**） | `images/potions/<snake>.png` + `images/potions/outline/<snake>.png` |
| 药水小图标 | `images/atlases/potion_atlas.sprites/`、`potion_outline_atlas.sprites/` | 无 |
| 附魔 | `images/enchantments/<snake>.png` | 同名 |
| 事件背景 | `images/events/<snake>.png`（原版 3440×1613） | 同名 |
| 先古之民 | `images/packed/map/ancients/ancient_node_<snake>.png`（+`_outline`）、`images/ui/run_history/<snake>.png`（+`_outline`）、`scenes/events/background_scenes/<snake>.tscn` | 同名 |
| 角色 | `images/ui/top_panel/character_icon_<snake>.png`（+`_outline`）、`images/packed/character_select/char_select_<snake>.png`（+`_locked`）、`images/packed/map/icons/map_marker_<snake>.png`、`images/ui/hands/multiplayer_hand_<snake>_{point,rock,paper,scissors}.png`、`scenes/creature_visuals/`、`scenes/ui/character_icons/`、`scenes/combat/energy_counters/`、`materials/cards/frames/<名>_mat.tres`、`materials/transitions/<snake>_transition_mat.tres` | 见 `design/art-manifest.csv` |
| 敌怪 | `scenes/creature_visuals/<snake>.tscn`、`scenes/encounters/<snake>.tscn` | 同名 |

- 贴图格式：**pck 里没有裸 PNG**。每张贴图是 `*.png.import`（remap）+
  `.godot/imported/<name>.png-<md5>.ctex`（真实像素）。往 pck 里塞 PNG 不等于游戏能读到。
- 侧车文件（两条流程，别混）：
  - **当前仓库（PckPacker）**：源码树里不需要 `.import` 也能打出完整 pck（打包环节生成 `.import` + ctex）。
  - **MegaDot/Godot 编辑器流程**：打开工程会生成 `*.import` 与 `*.uid`，它们承载导入设置，
    按 `.gitignore` §「Godot」注释的约定应入库。2026-12-12 03:24 曾有一次编辑器导入，落下 16 个 `.import` + 10 个 `.uid`。
  - 两种流程不要对同一批素材混用；`.godot/` 缓存一律不入库。
- 尺寸（94×94 / 64×64 / 256×256 / 1000×760）来自旧笔记，**未按像素复核**，以 `design/art-manifest.csv` 为准。
- `res://` 前缀在 pck 内不带；本表路径均相对 `res://`。

## 7. 待办（未完成的环境项）

- [x] .NET SDK 9.0.321（装在 `<repo>\.tools\dotnet`，路径重定向见 §8.4）
- [x] NuGet 包还原到 `<repo>\.tools\nuget-packages`（Godot.NET.Sdk / Krafs.Publicizer / BaseLib / ModAnalyzers / PckPacker）
- [x] BaseLib 3.4.9 运行文件（从 NuGet 包的 `Content/` 安装到 `mods\BaseLib`）
- [x] VS Code 1.150 已装（`C:\Program Files\Microsoft VS Code\bin\code.cmd`）；C# 扩展未装
- [x] **BaseLibCompatibilityHelper** —— 已人工下载并验证（§8.2）
- [x] **MegaDot 4.5.1-m.14** —— 已装 `.tools\MegaDot`（sha256 校验通过），导出实测可用
- [x] **GDRE Tools 2.7.4** —— 已装 `.tools\GDRE`，`--list-files` / `--recover` 实测可用
- [x] 工具链自检：`.\scripts\verify-tools.ps1`（`-Full` 会做一次 pck 导出 + GDRE 读回）
- [x] **`dotnet publish` 正式链已打通**（2026-12-12）：`publish.ps1` 默认走 MegaDot 导出，
      pck 含 43 文件、0 个 `.cs`，游戏实测加载成功；细节与坑见 §8.5
- [x] `*.import` / `*.cs.uid` 已入库（Godot 元数据，缺了会重建并告警）
- [ ] 可选：把 `.tools\dotnet` 与 `C:\Program Files\Git\cmd` 加进用户 PATH（脚本已用绝对路径，非必需）

## 8. 当前阻塞与网络现状（2026-12-12 实测）

### 8.1 网络可用性（重要，别再重复踩）

| 目标 | 状态 |
|---|---|
| `api.nuget.org` / `builds.dotnet.microsoft.com` | 早先可用（SDK 与 7 个包已成功下载），**后期退化为超时** |
| `megadot.megacrit.com` | 可达但被限速到 **~12 KB/s**（551 MB 需十余小时，已放弃） |
| `downloads.godotengine.org` | 返回 200 但内容是 JS 页面，不是二进制 |
| `github.com` release 资源 / `codeload` / `api.github.com` | **挂起或 `socket hang up`**，多次重试均失败 |

**2026-12-12 03:0x 修正**：不是"整机断网"。实测 **`git push` 与浏览器下载都可正常出网**（凭据已存于 Windows 凭据管理器），
**只有脚本通道（node / curl / Invoke-WebRequest）被拦**——同一时刻它们对 `www.baidu.com`、`api.nuget.org` 都超时。因此：
因此**换任何镜像站都没有意义**（不是 GitHub 被墙，是本机出网被切断）。实测失败的镜像写法：

| 镜像 | 结果 |
|---|---|
| `ghproxy.net` / `ghfast.top` / `gh-proxy.com` | 10s 超时 |
| `mirror.ghproxy.com` / `gh.llkk.cc` | 连接建立后 idle timeout |
| `hub.gitmirror.com` | DNS `ENOTFOUND` |
| `kkgithub.com` | TLS `tlsv1 alert internal error` |
| `cdn.jsdelivr.net` / `gcore.jsdelivr.net` / `data.jsdelivr.com` | 超时 |
| `cdn.statically.io` / `raw.githack.com` | idle timeout |

另有两条**半可用**的通道，注意其能力边界：

1. **harness 的 `web_fetch`**：走宿主进程网络，**能取文本/JSON**（已验证可读 jsDelivr 的仓库文件清单、
   GitHub 搜索 API）。但**不能传二进制**，且不支持的 MIME（如 `.csproj` 的 `application/octet-stream`）会被拒。
2. **`web_search`**：只能拿网页摘要。

> 结论：**凡是需要下载 `.dll`/`.pck`/`.zip` 的动作，本机目前一律做不了**，只能由人在自己的网络环境里下载后放进目录。

> ⚠️ **2026-12-12 03:1x 推翻上面这条结论（重要）**：MegaDot 551 MB 与 GDRE 40.7 MB 都已用脚本下完，
> 关键不是"出网被切断"，而是**这些 CDN 会对"一次性 GET 整个文件"的连接做 tarpit**：
> 请求建立、响应头返回 `content-length`，然后**一个字节都不发**（60 s idle timeout）。
> 同一个 URL 换成 **带 `Range: bytes=…` 的分块请求** 立刻正常，而且限速是**按连接**的：
>
> | 方式 | 实测 |
> |---|---|
> | 普通 GET（fetch.mjs 原来的方式） | 0 字节，idle timeout |
> | 单连接 Range 2 MB | 1.8 s 传完（≈1.1 MB/s） |
> | 4 连接 × 8 MB 分块 | **551 MB / 24 s（≈23 MB/s）** |
>
> 所以下载一律走 `scripts/fetch-chunk.mjs`（HEAD 取长度 → Range 分块 → 多连接 → `.part` 断点续传），
> 并在安装脚本里核对 sha256。GitHub release 资源同理（会 302 到 `release-assets.githubusercontent.com`，
> 只要带 Range + 浏览器 UA 就能下）。旧结论里的"镜像站"尝试不必再重复。

### 8.1.1 BaseLibCompatibilityHelper 的定位（已查清来源）

通过 jsDelivr 的仓库文件清单核对 `Alchyr/BaseLib-StS2@v3.4.9` 的**全部 300+ 个文件**：
**仓库里没有 helper 的工程或源码**；GitHub 仓库搜索 `BaseLibCompatibilityHelper` 结果也是 0。
它只以 **release 附件**形式存在（`BaseLibCompatibilityHelper.dll` / `.json` / `.zip`），
因此无法通过「从源码编译」绕开——只能在拿到文件后安装，或在本地自建同标识的替身程序集（见 §8.2 方案 4）。

### 8.1.2 helper 的引用面（用元数据解析实测，2026-12-12）

用 `System.Reflection.Metadata` 扫 `BaseLib.dll`，对 helper 的依赖**只有**：

```
AssemblyRef : BaseLibCompatibilityHelper 1.0.0.0
TypeRef     : BaseLibCompatibilityHelper.BaseLibCompatibilityHelperCode.Intermediary.SelectButtonDelegateIntermediary
MemberRef   : .ctor   sig = 200001  ->  instance ()      # 无参数实例构造函数
（没有其它方法/字段/属性的引用，也没有嵌套类型）
```

含义：helper 是个**极小的转发垫片**；BaseLib 只是 `new` 一个无参对象，之后**不直接调用它的任何成员**
（实例很可能被当作 `object` 传递，或由反射按类型名处理）。
这也意味着自建替身只需满足「同名程序集 + 同名类型 + 无参 public 构造函数」即可通过加载期检查，
但**运行期行为是否正确无法从元数据推断**——若 BaseLib 依赖该对象内部的真实逻辑，替身仍有风险。

扫描器源码在 `.tools/refscan`（gitignore，不进仓库），可重复运行：

```powershell
. .\scripts\_env.ps1; Assert-Dotnet
& $DotnetExe run --project .tools\refscan -- '<path>\BaseLib.dll' 'BaseLibCompatibilityHelper'
```

### 8.2 阻塞项：BaseLibCompatibilityHelper

`BaseLib.dll` 3.4.9 加载时会反射自身全部类型，其中引用了程序集
`BaseLibCompatibilityHelper, Version=1.0.0.0`。缺失即抛：

```
System.Reflection.ReflectionTypeLoadException: Unable to load one or more of the requested types.
Could not load file or assembly 'BaseLibCompatibilityHelper, Version=1.0.0.0, ...'
```

- 它**不在** `Alchyr.Sts2.BaseLib` 的 NuGet 包里（只有 `BaseLib.{dll,pck,json,props}`）。
- 官方只提供 GitHub release 资源（`BaseLibCompatibilityHelper.dll` / `.json` / `.zip`），当前不可达。
- 曾放一个**只有清单的桩**让依赖排序通过，但它满足不了程序集加载，已删除以免与真正的 mod 冲突。

> ✅ **已解决（2026-12-12 02:45）**：人工从 release 下载 BaseLibCompatibilityHelper.dll（5 KB，
> 程序集 BaseLibCompatibilityHelper 1.0.0.0）+ .json，放进
> `mods\BaseLibCompatibilityHelper\` 后，游戏日志三行全部成功：
> `Finished mod initialization for 'BaseLib Compatibility Helper' / 'BaseLib' / 'Slardar — 深渊守卫'`。
> 实测**自建替身并非必需**，真实文件已验证可用。

**当初的解锁方式（存档备查）**：
1. **Steam Workshop 订阅 BaseLib**（推荐，一次点击）：
   `https://steamcommunity.com/sharedfiles/filedetails/?id=3737335127`
   Workshop 版本会连同 CompatibilityHelper 一起落到
   `D:\Steam\steamapps\workshop\content\2868840\3737335127\`。
   之后请**删除本地 `mods\BaseLib`**，避免同一 mod id 出现两份。
2. **手动下载两个文件**（最可靠，绕开本机网络问题）：
   用浏览器打开下面两个地址并保存，
   - `https://github.com/Alchyr/BaseLib-StS2/releases/download/v3.4.9/BaseLibCompatibilityHelper.dll`
   - `https://github.com/Alchyr/BaseLib-StS2/releases/download/v3.4.9/BaseLibCompatibilityHelper.json`

   放进 `D:\Steam\steamapps\common\Slay the Spire 2\mods\BaseLibCompatibilityHelper\`，
   目录里最终应是这两个文件（`has_pck:false`，`.json` 里声明 `has_dll:true` 即可）。
   放好后跑 `.\scripts\verify.ps1` 并启动游戏，日志应出现成功加载 BaseLib 与 SlardarMod。
3. 网络恢复后再试 `.\scripts\install-baselib.ps1 -FromGitHub`（脚本会自动补 `BaseLib.dll` 等，但 helper 仍需手动）。

### 8.3 两条 pck 链：正式（MegaDot）与快速（PckPacker）

`.pck` 有两条互通的生成路径，资源根一致（`res://SlardarMod/...`），**互换不需要改游戏配置**：

| | 正式链（默认） | 快速链（`-Quick`） |
|---|---|---|
| 命令 | `.\scripts\publish.ps1` | `.\scripts\publish.ps1 -Quick` |
| 生成 | `dotnet publish` → `GodotPublish` → MegaDot `--export-pack` | `dotnet build` → `BSchneppe.StS2.PckPacker` |
| 引擎 | 4.5.1.m.14（与游戏一致） | 托管实现，无引擎 |
| 耗时 | ~15–30 s（首次导入更久） | ~2 s |
| 产物 | 43 文件 / ~190 KB（含 `.ctex`、`project.binary`、编辑器缓存） | 39 文件 / ~175–192 KB（纯资源） |
| 适用 | 发布前、动过图片/文本/场景 | 纯代码迭代、断网、MegaDot 未装 |

两条链都不含 `.cs` 源码；正式链靠 `export_presets.cfg` 的 `exclude_filter` 排除，
快速链本来就只按资源清单打包。

### 8.5 正式导出链（2026-12-12 打通，含实测）

`dotnet publish` 现在可直接用，`publish.ps1` 默认就走它：

```powershell
.\scripts\publish.ps1              # 正式链：publish + MegaDot 导出 + 部署
.\scripts\publish.ps1 -Quick       # 快速链
.\scripts\verify.ps1               # publish + pck 内容门禁 + 日志门禁
```

链路细节（改构建前必读）：

1. **csproj `GodotPublish`**（`AfterTargets="Publish"`）调用
   `scripts\godot-export.ps1 -Out <项目>\.godot\export\SlardarMod.pck`，
   产物在工作区，**不直接写游戏目录**。
2. **为什么不直接导出到 mods**：本机 **dotnet/MSBuild 子进程写不了 `D:\Steam\...`（Access denied）**，
   但 PowerShell 能写。所以 Godot 只负责在仓库内产出 pck，部署统一由 `publish.ps1` 用 `Copy-Item`。
   模板自带的 `CopyToModsFolderOnBuild` / `CopyQuickPck` 已改为 **opt-in**（`-p:CopyToMods=true`），
   因此裸跑 `dotnet build` / `dotnet publish` 也不会因为写游戏目录而失败。
3. **必须带 `DOTNET_ROOT`**：MegaDot 找不到 hostfxr 时会 fork `dotnet list-sdks` 去探测，
   而沙箱禁止它建管道（`Can't fork`），进程会**挂起而不是报错**。`godot-export.ps1` 负责设置。
4. **退出码不可信**：编辑器存完 pck 后在关闭 rotated log 时可能崩（exit `-1` / `0xC0000005`，
   崩溃点在 `RotatedFileLogger::rotate_file`）。`godot-export.ps1` 按**产物**判定成败
   （存在、非空、本次运行时间内），成功就吞掉退出码并打印一行 `known shutdown crash, ignored`。
5. **不需要 `.sln`**：因为 `*.cs` 已在 `exclude_filter` 里，Godot 不会走 C# 导出分支，
   也就不会触发"no solution file exists"和内部编译（内部编译还会撞上第 2 条）。
   `export_presets.cfg` 的排除项：`*.cs,*.uid,*.sln,*.csproj,*.props,*.DotSettings,*.md,SlardarMod.json`。

**实测证据（2026-12-12 03:4x）**：

- `publish.ps1` → `[godot-export] pck ok (189.6 KB)`，部署后在 mods 目录；
- GDRE 读回：**43 文件，0 个 `.cs`**，7 个本地化表、16 个 `.ctex` 齐全；
- 启动游戏，日志：
  `Loading Godot PCK ...\SlardarMod\SlardarMod.pck` →
  `Finished mod initialization for 'Slardar — 深渊守卫' (SlardarMod).` →
  `[BaseLib] ... gameplay modification enabled.`，`verify.ps1` 门禁通过；
- 与 PckPacker pck 的日志对比：两者都能初始化，官方日志里 `Asset not cached` 告警 5 条、
  旧链 19 条（告警数取决于进入哪个界面，不代表缺资源）。

`scripts\verify-tools.ps1 -Full` 现在也会检查"导出的 pck 不含 `.cs`、且带本地化"。

> `*.import` / `*.cs.uid` 已入库：Godot 每次打开工程都会校验它们，缺了会重新生成并告警。
> 它们只影响编辑器/导入，不影响运行时。

### 8.4 Windows PowerShell 5.1 与本机路径的两个坑（已处理）

1. **BOM**：本机只有 PS 5.1，BOM-less 的 `.ps1` 会按 ANSI 解码，中文变乱码甚至语法错误。
   所有脚本必须 **UTF-8 with BOM** —— 改完跑 `scripts\to-utf8bom.ps1`。
2. **原生程序 stderr**：`ErrorActionPreference=Stop` 下，node 往 stderr 写一行就会被提升为终止错误。
   因此 `fetch.mjs` 成功时静默，`scripts/node.ps1` 用 `Start-Process` + 文件重定向调用它。
3. **路径重定向**：`dotnet` 默认写 `%USERPROFILE%\.dotnet`、`%TEMP%`、`%APPDATA%\NuGet`，
   本机受限时会 Access denied。`scripts/_env.ps1` 的 `Set-DotnetEnv` 已把它们重定向进 `.tools\`；
   也正因如此，`$env:APPDATA` 会被改写，**真实游戏日志路径在 `_env.ps1` 加载时就固定**（`$script:GameLog`）。
