# Git 工作流（本项目强制规范）

> 目标：让 **AI 写代码 + 人做决策** 的过程可审计、可回滚、可复现。
> 历史本身就是验收记录——每个提交都要能回答"改了什么、怎么验证的、对玩家有什么影响"。

## 1. 仓库与初始化

```powershell
cd C:\Workspace\SlsMod
git init -b main
git config user.name  "<你的名字>"
git config user.email "<你的邮箱>"
git config core.hooksPath .githooks      # 启用提交前门禁
git config commit.template .gitmessage   # 启用证据式提交模板
git config core.autocrlf false           # 换行交给 .gitattributes
git config core.longpaths true           # Windows 路径上限
```

### 1.1 本仓库已配置的身份与凭据

| 项 | 值 |
|---|---|
| `user.name` / `user.email` | 已配置（全局 + 本仓库各一份，仓库自包含） |
| 提交编码 | `i18n.commitEncoding=UTF-8` / `i18n.logOutputEncoding=UTF-8`（中文提交信息不乱码） |
| 文件名编码 | `core.quotePath=false`（中文路径正常显示） |
| 凭据助手 | `credential.helper=manager`（Git Credential Manager） |
| 远端 | `origin` → `https://github.com/Daerwen-ZL/SlsDota.git`（HTTPS，已在用） |

**密码/令牌怎么存**：不落盘到任何仓库文件或 `.gitconfig`。首次 `git push` 时 GCM 会弹窗，
选「用浏览器登录」走 GitHub OAuth，凭据由 Windows 凭据管理器**加密**保存。相关命令：

```powershell
# 查看是否已存（名字形如 git:https://github.com）
cmdkey /list | Select-String github
# 删除已保存的 GitHub 凭据（换账号或令牌失效时）
cmdkey /delete:git:https://github.com
```

> 若提交要归属到 GitHub 账号，`user.email` 必须是该账号已验证的邮箱，或使用
> `<id>+<username>@users.noreply.github.com` 形式；否则 commit 会显示为「未关联用户」。

**远端还需要一次手动动作**：先在 GitHub 上创建一个空仓库（不要勾选初始化 README），
然后 `git push -u origin main`。若仓库名不是 `SlsMod`，改：

```powershell
git remote set-url origin https://github.com/<你的用户名>/<仓库名>.git
```

**网络受限时的保底**：本机到 GitHub/Gitee/GitLab 曾长时间不通，此时可离线快照：

```powershell
git bundle create C:\Workspace\_backup\SlsMod-<日期>.bundle --all
# 恢复：git clone <bundle 路径> <目标目录>
```


## 2. 版权隔离（最重要的一条）

Dota 2 / Valve 的官方素材、以及 AI 生成草稿，**只能放在 `assets_local/`**，该目录被 `.gitignore` 排除，
`pre-commit` 会直接拒绝任何 `assets_local/` 下的暂存文件。

原因：一旦进入 Git 历史，清理需要 `git filter-repo` 重写整库；而 Workshop 审核与公开分发都要求素材无 IP 争议。
开发期想"看得像"，用 `assets_local/` 做覆盖，正文与发布物只保留 `design/art-manifest.csv` 记录的占位图。

## 3. 分支模型（单人 + AI 的轻量主干制）

| 分支 | 用途 | 生命周期 |
|---|---|---|
| `main` | 永远可构建、可游玩；只接已验证的改动 | 常驻 |
| `feat/<单元>` | 一个可交付单元：`feat/mech-armorbreak`、`feat/cards-common`、`feat/relics` | 天级 |
| `spike/<问题>` | 技术验证（K1/K2/K3），允许脏提交 | 结论进 `docs/` 后删除 |
| `compat/<游戏版本>` | EA 更新后的适配隔离 | 按版本 |

- 合并到 `main` 用 `git merge --squash`，让历史按"交付单元"聚合。
- 不做 PR 流程（单人），但**每个里程碑**要人工 `git diff <上个tag>..HEAD --stat` 复核。
- 禁止：`push --force` 到已发布分支、改写已打标签的历史、把 DLL/PCK 提交进去。

## 4. 提交粒度

| 改动 | 粒度 |
|---|---|
| 一张牌 | **一个提交** |
| 一个机制 | 一个提交 |
| 一次数值调整 | 一个提交（附调整理由） |
| 一次 API 调研 | 一个 `docs(api)` 提交 |

Conventional Commits：`feat|fix|docs|refactor|test|chore|balance(scope): 一句话`
scope：`cards|mech|relics|potions|loc|hud|build|docs|api`

**证据式提交体**（模板已配好，缺"验证/日志"的提交不允许进 `main`）：

```
feat(cards): TridentThrust 三叉戟突刺

规格: design/cards.csv#TRIDENT_THRUST
验证: console `card TridentThrust` → 7 伤害 + 1 破甲；升级后 10
日志: godot.log 无 ERROR
影响: 仅普通牌池
```

## 5. 标签与发布

- **附注标签**（`git tag -a`），消息里写清适配的三个版本：游戏 / MegaDot / BaseLib。
- 计划标签：`v0.1.0-m0`（环境）、`v0.1.0-m1`（机制）、`v0.2.0-m2`（30 张牌）、`v0.5.0-m3`（全牌池）、
  `v0.9.0-m4`（外围内容）、`v0.9.0-m5`（平衡）、`v1.0.0`（发布）；另有 `game-0.115.0` 标记游戏基线。
- `CHANGELOG.md` 按 Keep a Changelog 维护；发布包由 `scripts/package.ps1` 生成到 `dist/`（不入库）。

## 6. 提交前门禁（`.githooks/pre-commit`）

1. 拒绝 `assets_local/`；
2. 拒绝 `*.dll|*.pck|*.exe|*.so|*.dylib|*.pdb|*.ctex`；
3. 拒绝单文件 > 20 MB；
4. 校验 `design/*.csv` 列数与表头一致（字段内用中文分号，别用英文逗号）；
5. 源码中出现 `Assembly.LoadFrom` / `LoadResourcePack` / `DynamicMethod` / `DllImport` / `Process.Start` 直接拒绝。

## 7. 推送与备份

- 日常推送：`.\scripts\push.ps1`（失败自动退避重试，默认最多 12 次；`-DryRun` 预演，`-NoTags` 不推标签，退出码 0=成功/1=耗尽/2=参数或环境错误）。
- M1 完成后加私有远端：`git remote add origin <url>` + `git push --all --tags`。
- 每里程碑另做离线快照：`git bundle create dist/slardar-<tag>.bundle --all`。

## 8. 游戏更新后的动作（EA 高频）

1. `git tag -a game-<新版本> -m "适配前基线"`；
2. `git switch -c compat/<新版本>`；
3. 跑 `scripts/verify.ps1` + 一次 smoke run；
4. 修复后更新 `docs/00-facts.md`、`SlardarMod.json` 的 `min_game_version`、`docs/compat-matrix.md`；
5. squash 合并回 `main`，打新标签。
