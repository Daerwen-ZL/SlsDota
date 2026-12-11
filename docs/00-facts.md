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
| MegaDot | 由 `scripts/setup-toolchain.ps1` 安装 | `<repo>\.tools\MegaDot`，版本 **4.5.1-m.14** |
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
| 官方上传器 | `https://github.com/megacrit/sts2-mod-uploader` |

## 5. 官方 Mod API 要点（`sts2.xml` 与社区文档交叉确认）

- 入口：`[ModInitializer]` 标记的类；清单为 `<mod_id>.json`（放在 mod 文件夹根，**在 pck 之外**）。
- 清单字段：`id` `name` `author` `description` `version` `has_pck` `has_dll` `min_game_version`
  `dependencies:[{id,min_version}]` `affects_gameplay` `extra_dlls` `extra_pcks`。
- 关键 API：`ModHelper.AddModelToPool<TModel,TPool>`、`ModHelper.SubscribeForRunStateHooks/CombatStateHooks`、
  `ModHelper.OpenLink`、`ModHelper.GetGameVersion`、`ModStorage.For(id)`、`ModelDb.Card<T>()`。
- Hook 面（约 130 个）：`Hook.ModifyDamage`、`ModifyAttackHitCount`、`ModifyCardPlayCount`、`AfterCardPlayed`、
  `ShouldAllowTargeting`、`ShouldDie`、`BeforePreventingDeath`、`AfterSummon`、`AfterPowerAmountChanged`…
- 规则（Workshop 线）：仅 C#/GDScript；禁原生/P-Invoke；禁运行时 `Assembly.LoadFrom` /
  `ProjectSettings.LoadResourcePack`（改用 manifest 的 `extra_dlls`/`extra_pcks`）；禁 `DynamicMethod` 等运行时造码；
  Harmony prefix/postfix/transpiler/reverse patch 允许。

## 6. 素材与文本规范（实测自 `SlayTheSpire2.pck`）

- 文本：`res://localization/<eng|zhs>/<表>.json`，键为 `<MODEL_ID>.<field>`（如 `ABRASIVE.description`），
  支持 `{Damage:diff()}`、`{Energy:energyIcons()}`、`[gold]…[/gold]`、`{X:plural:one|many}`。
  zhs 与 eng 表齐全（zhs 47 个文件）。
- 卡图：`images/card_portraits/big/<snake_case>.png`（1000×760；全画幅 606×852）。
- 遗物：`images/relics/<name>.png`（94×94）+ `<name>_outline.png` + `images/relics/big/<name>.png`（256×256）。
- 能力：`images/powers/<name>.png`（64×64）+ `images/powers/big/<name>.png`（256×256）。
- 药水：`images/potions/<name>.png`（256×256）+ `images/potions/outline/<name>.png`。
- Godot 4 要求图片旁有 `*.import` 侧车文件（**必须提交**），`.godot/` 缓存不提交。

## 7. 待办（未完成的环境项）

- [ ] 安装 IDE（Rider 或 VS Code + C# DevKit）——需用户操作
- [ ] 订阅 Steam Workshop 的 BaseLib（或用本仓库脚本从 GitHub 安装到 `mods\`）
- [ ] 可选：把 `.tools\dotnet` 与 `C:\Program Files\Git\cmd` 加进用户 PATH（脚本已用绝对路径，非必需）
