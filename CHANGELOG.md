# Changelog

本项目遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，
版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## [Unreleased]

### Added
- 角色设计：斯拉达（深渊守卫）三机制（破甲 / 重击 / 疾行）与三流派
- 规格源：`design/cards.csv`（48 张已定义 + 22 张待设计）、`relics.csv`、`potions.csv`、`art-manifest.csv`
- 文档：环境事实基线（含网络与阻塞项）、Git 工作流、运行手册、兼容性矩阵
- 脚本：Node 下载器（绕开受限 TLS，含重试与断点续传）、工具链安装、构建/发布/校验、占位图生成、PCK 提取、截图
- Git 门禁：`.githooks/pre-commit`（sh）与 `scripts/precommit-check.ps1`（受限环境等价实现）
- 工程：用官方社区模板生成角色工程，改用 `BSchneppe.StS2.PckPacker` 免 Godot 打包
- 本地化：角色与建筑师的英文条目（含 `shortTitle`）
- 工具链：MegaDot 4.5.1-m.14（`.tools\MegaDot`，sha256 校验）与 GDRE Tools 2.7.4（`.tools\GDRE`）
- 安装脚本：`scripts/setup-gdre.ps1`；`scripts/fetch-chunk.mjs`（Range 分块 + 多连接 + 断点续传）
- 运行包装：`scripts/megadot.ps1`（补 `DOTNET_ROOT`）、`scripts/gdre.ps1`（重定向 `APPDATA`）
- 自检：`scripts/verify-tools.ps1`（`-Full` 时做一次 pck 导出 + GDRE 读回）
- 正式打包链：`publish.ps1` 默认 `dotnet publish` → `GodotPublish` → MegaDot `--export-pack`，
  pck 由与游戏同版本引擎（4.5.1-m.14）导出；`-Quick` 保留 PckPacker 快速链
- 导出包装：`scripts/godot-export.ps1`（设 `DOTNET_ROOT`、按产物判定成败、吞掉编辑器关日志崩溃的退出码）
- pck 内容门禁：`verify.ps1` 用 GDRE 检查 pck 不含 `.cs` 且带本地化
- Godot 元数据入库：`*.import` / `*.cs.uid`

### Fixed
- Windows PowerShell 5.1 编码坑：所有脚本统一 UTF-8 BOM（`scripts/to-utf8bom.ps1`）
- `dotnet` 的 home/temp/NuGet 路径重定向到仓库内，构建自包含
- 下载被 CDN tarpit（整文件 GET 零字节）：改 Range 分块后 551 MB 只需 24 s
- `build.ps1` 单独运行必失败（MSBuild 写不了游戏目录）：复制到 mods 改为 `-p:CopyToMods=true` opt-in，
  裸跑 `dotnet build` / `dotnet publish` 现在都可用
- `megadot.ps1` / `gdre.ps1` 的 `exit` 在被 `&` 调用时会截断管道输出

### Known issues
- **BaseLibCompatibilityHelper 缺失**导致 BaseLib 无法加载（详见 `docs/00-facts.md` §8.2）；
  Steam Workshop 订阅 BaseLib 可一次性解决

## [0.1.0-m0] - 2026-12-12

### Added
- M0 环境链路打通并**实机验收通过**：BaseLibCompatibilityHelper + BaseLib + SlardarMod 三个 mod 全部加载
- 角色 `The Slithereen`（内部 id `SlardarMod`）出现在选人界面，可开始新局并进入战斗
- UI 自动化工具：`scripts/click-post.ps1`（PostMessage 点击，唯一可用的注入方式）、`scripts/keys.ps1`、窗口还原逻辑

### Known issues
- 起始牌组/遗物/血量仍是模板占位（铁甲战士的打击防御、燃烧之血、70 HP），Phase 2 替换为斯拉达的规格（80 HP、三叉戟碎片、守卫疾行/逆流重击）

## [0.1.0] - 待定

### Added
- M0：工具链、Git 流程、可构建可部署的角色工程骨架
