# Slardar — 深渊守卫 · 杀戮尖塔 2 Mod

把 Dota 2 斯拉达的「削甲碾压」搬进杀戮尖塔 2：一个以**破甲**为核心、以**疾行**做风险收益、以**重击**做处决的原创角色。

> 状态：**M0 环境搭建中**（工具链、Git 流程、规格源就绪；模板工程待生成）

## 这是什么

| 项 | 内容 |
|---|---|
| 类型 | StS2 角色 Mod（C# + BaseLib） |
| 目标版本 | 游戏 `v0.115.0` · MegaDot `4.5.1-m.14` · BaseLib `3.4.9` |
| 规模 | 60 张牌池 + 10 张起始牌 + 2 张古代牌 + 9 遗物 + 3 药水 + 中英双语 |
| 三流派 | A 碎甲碾压 · B 疾行爆发 · C 深海坚守 |

## 快速开始

```powershell
# 1) 工具链（.NET SDK 9.0.321 + MegaDot 4.5.1-m.14 + GDRE 2.7.4 → .tools\）
.\scripts\setup-toolchain.ps1
.\scripts\setup-gdre.ps1

# 2) BaseLib（放进游戏的 mods 目录）
.\scripts\install-baselib.ps1

# 3) 构建 / 发布 / 校验
.\scripts\build.ps1      # 只编译 C#
.\scripts\publish.ps1    # 正式链：dotnet publish + MegaDot 导出 pck + 复制到 mods 目录
.\scripts\publish.ps1 -Quick  # 快速链：PckPacker 拼 pck（秒级，开发迭代用）
.\scripts\verify.ps1     # publish + pck 内容门禁 + 扫日志
.\scripts\verify-tools.ps1   # 工具链自检（-Full 会做一次 pck 导出 + GDRE 读回）
```

游戏内 `Settings → Mod Settings` 应看到 `SlardarMod` 且未标红；按 `~` 打开 dev console。

## 目录

```
SlardarMod/     模板工程（源码 / 本地化 / 图片）
design/         规格源：cards.csv / relics.csv / potions.csv / art-manifest.csv
docs/           事实基线、Git 规范、运行手册、兼容性矩阵
scripts/        工具链、下载器、构建发布、占位图生成
.tools/         ★ 本地工具链（SDK / MegaDot / GDRE），gitignore
assets_local/   ★ Dota2/AI 素材放这里，永不入库
```

## 必读文档

- [docs/plan/devPlan.md](docs/plan/devPlan.md) — **总体开发计划**（进度、任务、阻塞、验收；各 Milestone 计划见其索引）
- [docs/design/README.md](docs/design/README.md) — **内容设计总览与索引**（机制/文本等独立文档见其索引）
- [kb/README.md](kb/README.md) — **知识库**（已验证并经确认的技术结论）
- [docs/00-facts.md](docs/00-facts.md) — 环境与版本事实（改版本先看这里）
- [docs/git-workflow.md](docs/git-workflow.md) — 提交/分支/标签规范与版权隔离
- [docs/runbook.md](docs/runbook.md) — 日常循环、失败签名速查、离线 NuGet
- [docs/compat-matrix.md](docs/compat-matrix.md) — 版本兼容登记
- [design/cards.csv](design/cards.csv) — 全牌池规格（唯一设计源）

## 版权说明

本项目是**非商业同人作品**。开发期可能临时使用 Dota 2 素材做占位，但那些文件只存在于
`assets_local/`（已 gitignore），**不会进入仓库或发布包**。发布前所有美术替换为原创/AI 素材，
并以 `design/art-manifest.csv` 全 `final` 作为自查凭据。Dota 2 及相关名称归 Valve 所有；
Slay the Spire 2 归 Mega Crit 所有，本项目与两者均无隶属关系。

## 参考

- [StS2 Mod 模板与指南](https://github.com/Alchyr/ModTemplate-StS2/wiki)
- [BaseLib Wiki](https://alchyr.github.io/BaseLib-Wiki/)
- [Workshop Mod 规则](https://megacrit.com/sts2-mod-rules/)
- [官方上传器](https://github.com/megacrit/sts2-mod-uploader)
- [MegaDot 下载](https://megadot.megacrit.com/)
