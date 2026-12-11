# Changelog

本项目遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，
版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## [Unreleased]

### Added
- 角色设计：斯拉达（深渊守卫）三机制（破甲 / 重击 / 疾行）与三流派
- 规格源：`design/cards.csv`（48 张已定义 + 22 张待设计）、`relics.csv`、`potions.csv`、`art-manifest.csv`
- 文档：环境事实基线、Git 工作流、运行手册、兼容性矩阵
- 脚本：Node 下载器（绕开沙箱 Schannel）、工具链安装（.NET SDK 9.0.321 + MegaDot 4.5.1-m.14）
- Git 门禁：`.githooks/pre-commit`（IP 素材隔离 / 构建产物 / 体积 / 规格列数 / 审查红线）

## [0.1.0] - 待定

### Added
- M0：环境链路打通，模板角色在游戏内可发布、可游玩
