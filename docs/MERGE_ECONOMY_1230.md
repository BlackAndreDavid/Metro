# 合并操作说明

> 2026-12-30 更新　内容分支 `dbf76f3` 已整合到 `codex/merge-check-1220`。以下补丁与逐笔移植步骤只适用于合并前的旧版本。后续并入主线请使用完整整合版本，避免重复应用。另查七号电池直装后保留拾取来源、医院两条路线和新档不送扳手。详见[交接](../HANDOFF.md#2026-12-30-手电与内容分支整合)。

先将内容分支的变更合入主线，再从更新后的主线创建整合分支。只对下表列出的行为优先保留 `codex/merge-check-1220` 的版本。不要用整文件覆盖、全局偏向某一方的合并参数或强制推送。

| 范围 | 合并后检查 |
| --- | --- |
| 新档 | 账户 20 度，车电 100 度。保留手电，不送扳手。保留旧档工具、物品迁移和原有交易价格。 |
| 欠费 | 从首次欠费过夜起计数。连续三天结算时仍欠费才结束本轮，结算时已还清则归零。保留 `cabin_state.gd` 的三天判定、读档范围和结束提示，核对规则页与两种休息界面。 |
| 同济大学 | 汽修三级分别收费 20、60、180 度。每天收 4 个螺丝、2 个轮胎。其余站点、其他物品的额度与单价沿用原值。 |
| 四平路场景 | 商铺增加必出灯泡 `siping_shop_bulbs`，住宅增加 30% 概率的旧毛毯 `siping_house_blanket`。 |
| 同济大学场景 | 商铺增加必出螺丝 `tongji_shop_bolts`。原教学楼点 `object_9007e2e38842` 按铜线 70%、维修工具 20%、通信电路板 10% 刷新。保留原节点名称及编号。 |
| 三项修复 | 探索 Esc 暂停与恢复、整备和撤离按钮延后切页、首次导入后加载原字体。保留按钮原显示条件和原界面布局。 |

保留内容分支的新增站点、同济地库备用电芯 `suit_cell_tongji`、电芯交易和储物柜滚动等独立改动。对照 `cabin_markets.gd` 的同济收购表和 `street_tongji_university.tscn` 的节点及末尾可编辑路径，逐处合并。沿用原剧情、超时丢包及押金规则。

## 本地尚未提交时

先在来源工作树根目录查看差异。以下 PowerShell 命令只导出本轮涉及的游戏和测试文件。如果文件内后来还有其他改动，先核对差异再决定导出范围。说明文档单独合并。

```powershell
git status --short --branch
git diff --check
$patch = Join-Path $env:TEMP "metro-1220-$([guid]::NewGuid()).patch"
$files = @(
    "Game/assets/ui/metro_theme.tres",
    "Game/scenes/exploration/authored/street_siping_road.tscn",
    "Game/scenes/exploration/authored/street_tongji_university.tscn",
    "Game/scripts/auto_repair.gd", "Game/scripts/cabin_markets.gd", "Game/scripts/cabin_state.gd",
    "Game/scripts/exploration.gd", "Game/scripts/home.gd",
    "Game/scripts/ui/prepare_page.gd", "Game/scripts/ui/rest_overlay.gd",
    "Game/scripts/ui/settings_panel.gd", "Game/scripts/ui/ui_asset_cache.gd",
    "test/cases/test_authored_streets.gd", "test/cases/test_cabin_transfer.gd", "test/cases/test_exploration_hud.gd",
    "test/cases/test_carriage_ui.gd",
    "test/cases/test_preparation.gd", "test/cases/test_settings_input.gd", "test/cases/test_skills_page.gd",
    "test/cases/test_street_content.gd", "test/tools/check_tester.py"
)
git diff --stat HEAD -- $files
git diff --binary --full-index --output="$patch" HEAD -- $files
Write-Output $patch
```

在同一个 PowerShell 窗口切到已更新且干净的主线工作树。确认主线已经包含内容分支，且还没有引入本次修改。下面的命令创建独立整合分支，预检通过才应用补丁。三方应用会暂存结果。

```powershell
git status --short --branch
if ((git branch --show-current) -ne "main" -or (git status --porcelain)) { throw "需要干净的 main 工作树" }
git switch -c integrate/metro-1220
if ($LASTEXITCODE -ne 0) { throw "未创建整合分支" }
git apply --3way --check "$patch"
if ($LASTEXITCODE -ne 0) { throw "先检查冲突文件，按上表逐段合并" }
git apply --3way "$patch"
git status --short
git diff --cached --check
git diff --cached
```

## 来源变更已提交时

在从最新主线创建的整合分支执行 `git log --oneline main..codex/merge-check-1220`。确认所需提交后，按先后顺序执行 `git cherry-pick --no-commit <提交号>`。此方式和补丁方式二选一。发生冲突时按上表合并对应代码段，同时保留双方的测试和交接记录。

## 验收

1. 对照上表检查暂存差异，执行 `git diff --cached --check`。将对应说明同步至主线的 Game/README.md、test/README.md 和 HANDOFF.md。
2. 在隔离副本运行 `python test/tools/run_tests.py --godot <Godot可执行文件>`。另核对技能学费、旧档扳手、两站物资与限额，用内容分支的用例检查新华医院和电芯。
3. 单独运行 `test/cases/test_carriage_ui.gd`。从新档走完带教，第一、二晚欠费应显示 1/3、2/3。第三天可正常读档并继续。用同一存档分别验证第三晚未还清会结束、结清后天数归零。发现其他节奏问题先反馈。

上述步骤不包含提交、推送或合并回主线。工作树中未提交的差异不会随分支名自动传递。
