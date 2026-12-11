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

### Fixed
- Windows PowerShell 5.1 编码坑：所有脚本统一 UTF-8 BOM（`scripts/to-utf8bom.ps1`）
- `dotnet` 的 home/temp/NuGet 路径重定向到仓库内，构建自包含

### Known issues
- **BaseLibCompatibilityHelper 缺失**导致 BaseLib 无法加载（详见 `docs/00-facts.md` §8.2）；
  Steam Workshop 订阅 BaseLib 可一次性解决

## [0.1.0] - 待定

### Added
- M0：工具链、Git 流程、可构建可部署的角色工程骨架
