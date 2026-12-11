# 运行手册（Runbook）

> 每天的开发循环都在这里。任何一步失败，先查本文「失败签名」再动代码。

## 1. 前置

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
. .\scripts\node.ps1          # 下载能力（沙箱内唯一可用的 HTTPS）
```

工具链：`<repo>\.tools\dotnet\dotnet.exe`（SDK 9.0.321）、`<repo>\.tools\MegaDot`（4.5.1-m.14）。
缺失时跑 `.\scripts\setup-toolchain.ps1`。

## 2. 日常循环（每张牌 / 每个机制）

```
写码  →  .\scripts\verify.ps1  →  游戏内 dev console 验证  →  提交
```

1. **写码**：`SlardarMod\src\...`，先在 `design/cards.csv` 更新规格行。
2. **构建+发布**：
   ```powershell
   .\scripts\build.ps1        # 只编译 C#，最快，用于代码迭代
   .\scripts\publish.ps1      # 正式链：dotnet publish + MegaDot 导出 pck + 复制到 mods（改了文本/图片必须用这个）
   .\scripts\publish.ps1 -Quick  # 快速链：PckPacker 直接拼 pck（秒级，不含场景/动画时够用）
   .\scripts\verify.ps1       # publish + pck 内容门禁 + 扫日志
   .\scripts\screenshot.ps1   # 截当前游戏窗口，用于核对 UI（.tools\shots）
   ```
   > 只改 `.cs` 时用 `build.ps1`；**任何文本/图片/场景改动都必须 `publish.ps1`**，
   > 否则游戏里看不到变化——这是新手最常犯的错。
   > 默认走 MegaDot 4.5.1 正式导出（与游戏同版本引擎）；`-Quick` 走 PckPacker，
   > 两者产出的资源路径一致（`res://SlardarMod/...`），正式链额外带 `project.binary` 等编辑器文件。
3. **游戏内验证**：启动游戏 → `~` 或 `` ` `` 或 `*` 打开 dev console：
   - `help` 列命令，`help card` 查单条；
   - `card <ClassName>` 直接把牌加到手牌；
   - `showlog`（BaseLib 提供）立刻弹出日志窗口；
   - `open logs` 打开日志目录。
4. **提交**：`git add -A && git commit`（模板会提示写"验证/日志"两节）。

## 3. 发布到 mods 目录

`publish.ps1` 把产物（`SlardarMod.json` + `SlardarMod.dll` + `SlardarMod.pck`）复制到
`D:\Steam\steamapps\common\Slay the Spire 2\mods\SlardarMod\`。

游戏内：`Settings → Mod Settings` 里应能看到 `SlardarMod` 且**未标红**。
联机/调试启动参数（需要先在游戏目录放 `steam_appid.txt`，内容 `2868840`）：

```
SlayTheSpire2.exe -fastmp host_standard      # 主机
SlayTheSpire2.exe -fastmp join               # 客户端
```

## 4. 日志

| 项 | 位置 |
|---|---|
| 最新日志 | `%APPDATA%\SlayTheSpire2\logs\godot.log` |
| 历史 | 同目录 `godot<时间戳>.log` |

`verify.ps1` 会自动抓 `godot.log` 末尾并搜索 `ERROR` / `Exception`。

### 失败签名速查

| 现象 | 原因 | 处理 |
|---|---|---|
| 主菜单右下 mod 名标红 | 初始化抛异常 / 清单不合法 | 看日志 `ModManager` 相关行 |
| 打出的牌卡在屏幕中央 | `OnPlay` 抛异常（最常见：Target 为 null） | 单目标牌首行加 `ArgumentNullException.ThrowIfNull(cardPlay.Target)` |
| 图鉴里全部牌堆在左上角 | 本地化缺失或升级逻辑崩 | 检查 `localization/<lang>/cards.json` 键名 |
| 改了文本但游戏里没变 | 只 build 没 publish | 跑 `publish.ps1` |
| 启动即 `Godot.NET.Sdk/4.5.1` 找不到 | NuGet 源缺失 | 见 §5 |
| `SEC_E_NO_CREDENTIALS` | 沙箱 Schannel 不可用 | 用 Node 下载（`scripts/node.ps1`），别用 IWR/curl |

## 5. 离线 NuGet（当 `dotnet restore` 因 TLS 失败时）

`dotnet restore` 走 Schannel，沙箱内可能失败。两条路：

**A. 一次性授权**（推荐，最简单）：对 restore 命令申请 `danger-full-access`，包进入全局缓存
`%USERPROFILE%\.nuget\packages` 后，后续构建不再需要网络。

**B. 完全离线**：用 Node 把 nupkg 抓到本地目录，再从目录还原。

```powershell
# 需要的源（按优先级）
#   1) https://megadot.megacrit.com/nuget/index.json   ← Godot.NET.Sdk（MegaDot 定制版）
#   2) https://api.nuget.org/v3/index.json             ← Krafs.Publicizer 等
. .\scripts\node.ps1
# 例：抓 Godot.NET.Sdk 4.5.1
Get-Url https://megadot.megacrit.com/nuget/v3-flatcontainer/godot.net.sdk/4.5.1/godot.net.sdk.4.5.1.nupkg `
        .tools\nuget-offline\godot.net.sdk.4.5.1.nupkg
# 之后
& .\.tools\dotnet\dotnet.exe restore --source .\.tools\nuget-offline
```

## 6. BaseLib

**首选**：从构建时已还原的 NuGet 包安装（离线、版本随 csproj 锁定）：

```powershell
.\scripts\install-baselib.ps1          # 从 .tools\nuget-packages 复制到 mods\BaseLib
.\scripts\install-baselib.ps1 -Check   # 只看状态
```

**备选**：`-FromGitHub` 从 release 下载（当前网络不可用，见 00-facts §8.1）。

> ⚠ **已知阻塞**：BaseLib 3.4.9 的 DLL 还依赖同 release 里的 `BaseLibCompatibilityHelper`
> 程序集，NuGet 包不含它。缺它时 BaseLib 加载会抛 `ReflectionTypeLoadException`。
> 最快解法是在 Steam Workshop 订阅 BaseLib（会连带 helper 一起装好），见 `docs/00-facts.md` §8.2。

当前已验证可用的 BaseLib 版本：**3.4.9**。升级后必须重跑 `verify.ps1`（EA 期它随游戏更新而变）。

## 6.5 游戏内 UI 自动化（重要：注入方式有讲究）

本机实测结论（2026-12-12）：

| 方式 | 结果 |
|---|---|
| `SendInput` 绝对坐标点击（`scripts\click.ps1`） | ❌ 游戏完全收不到 |
| `SendInput` 键盘（`scripts\keys.ps1`，含 `~` 开控制台） | ❌ 同样无效 |
| **`PostMessage` 直发窗口消息（`scripts\click-post.ps1`）** | ✅ **可用**，已用它走完 选人 → 开始 → 进战斗 |
| `scripts\screenshot.ps1` | ✅ 可用（会自动还原最小化窗口） |

所以 UI 验收一律用这条链路：

```powershell
.\scripts\screenshot.ps1 -OutFile .tools\shots\a.png     # 先截图定位
.\scripts\click-post.ps1 -FractionX 0.478 -FractionY 0.681   # 按比例点击（与截图同一坐标系）
.\scripts\screenshot.ps1 -OutFile .tools\shots\b.png     # 再看结果
```

注意：窗口必须**未最小化**——两个脚本都会自动 `ShowWindow(SW_RESTORE)`；
若返回 `160x28` 或 `-32000` 坐标，说明还原失败，先手动把窗口调出来。

## 7. 调试器（可选）

1. 游戏目录放 `steam_appid.txt`（内容 `2868840`），可脱离 Steam 启动；
2. 把 `SlardarMod.pdb` 复制到 `mods\SlardarMod\`（在 csproj 的 copy target 里加一行）；
3. Rider：`Run → Edit Configurations → .NET Executable`，Executable 指向 `SlayTheSpire2.exe`，
   Working directory 指向游戏目录；
4. Rider 设置里打开 `Enable external source debug` 可步进 `sts2.dll`（配合反编译源码）。
