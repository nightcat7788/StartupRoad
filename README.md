# 《创业之路》Godot 4.3 原生商业模拟经营游戏（v2.9.0）

基于 **Godot 4.3（OpenGL 3.3 `gl_compatibility`）+ GDScript** 打造的 1984—2026 四十三年中关村科技商业模拟经营游戏：悬浮微缩 3D 中关村科技城沙盘（实时昼夜与系统时间天光、中关村广场「生命」双螺旋雕塑与科创穹顶、玻璃桁架天桥与地铁枢纽、织网双子金塔、蓝玻科研塔、中央镜面运河、户外品牌广告位与飞艇）与全幅 2.5D 现代科技公司总部双主视图，完整涵盖宏观经济周期与 1984—2026 科技物价校准、代理货架与区域独家代理、三维权重自研工坊/竞争力指数/下游分销代理网络与专利版税授权、政府/企业招标竞标冲标、自有生产工厂与 OEM 代工、中关村地产与储备空地自建、传奇人才招募与一对一互动、39 只行业联动科创股市与敲钟 IPO、商战法务与 48 家活跃友商掌门博弈，以及原子防崩写与滚动双备份自动存盘。

## 快速启动

双击运行 [godot_v2/launch_zgc_v2.bat](godot_v2/launch_zgc_v2.bat)，或在命令行执行：

```powershell
.\.tools\godot\Godot_v4.3-stable_win64.exe --path godot_v2
```

## 目录结构

- `godot_v2/`：游戏主工程（`project.godot`、`DESIGN.md` 视觉设计规范、`export_presets.cfg`、`build_release.ps1`、`core/` 模拟引擎、`scenes/` 3D 城市沙盘与总部舞台、`ui/` 商业界面组件、`data/` 静态配置、`assets/` 美术/着色器与品牌图标、`tests/` 自动化测试）
- `tools/`：静态数据与商标合规校验、UI 规范、继承链及源码清单校验脚本（`validate_data.py`、`check_ui_tokens.py`、`check_inheritance_inversion.py`、`update_source_manifest.py`）
- `.tools/`：本地便携版 Godot 4.3 运行时、4.3.stable Windows/Android 导出模板、`rcedit` 及便携 JDK 17 + Android `build-tools`（不进 Git）

## 一键打包 Windows、macOS 与 Android 发行包

内置打包前静态数据校验（`tools/validate_data.py`）、全部 8 套自动化测试、Godot 4.3 Release 导出、Windows `.ico`/PE 元数据压印与可选代码签名（`-SignCertThumbprint`）、macOS Universal（Apple Silicon + Intel）内置 ad-hoc 签名导出、Android `zipalign` + `apksigner` v1/v2/v3 签名校验、`SHA256SUMS.txt` 清单生成及 zip/apk 产物输出（位于 `godot_v2/builds/`，已配置 `.gitignore`）：

```powershell
# 仅构建 Windows 独立发行包
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 -Configuration Release -Platform Windows -CreateZip

# 仅构建 macOS 通用版（Apple Silicon + Intel，内置 ad-hoc 签名）
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 -Configuration Release -Platform macOS

# 仅构建 Android 手机 APK（arm64-v8a + armeabi-v7a，自动对齐并签名）
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 -Configuration Release -Platform Android

# 一次构建 Windows + macOS + Android 三平台最新发行版
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 -Configuration Release -Platform All -CreateZip
```

## 静态数据校验与自动化测试

静态 JSON 配置完整性与商标合规校验（零外部依赖，Python 3.10+）：

```powershell
python tools/validate_data.py
```

一键运行全部 9 套自动化测试（自动探测 Godot 4.3，内置挂钟超时防挂死、完成哨兵 `[SUITE_COMPLETE]`、全量 `ERROR:`/`SHADER ERROR`/脚本报错、ObjectDB 泄漏与 `perf-baseline.json` 断言基线强校验，7 套计数测试共 2,226 项断言，满足 `perf-baseline.json` 自动化断言基线，另有 UI 冒烟与着色器编译（2 份 `.gdshader` + 7 段内联 3D 着色器）2 套独立检查，不计入断言数）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\run_all_tests.ps1
```

单独运行单项套件：

```powershell
# 1. 单元测试、统一月账、投资账桶、旧存档迁移、存读档确定性与 43 年多路线平衡（254 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/run_tests.gd

# 2. 深度对抗、边界、原子自动存档与 5 主角蒙特卡洛（714 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/deep_qa_suite.gd

# 3. UI 生命周期冒烟测试
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/ui_smoke_test.gd

# 4. 深度 GUI 端到端交互与弹窗溢出守卫测试（415 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/deep_ui_e2e.gd

# 5. 四时代程序化音频与交叉淡入测试（161 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/audio_suite.gd

# 6. 动画、昼夜静态层不变式、16 套立绘、飞艇 36/36 全轨与跨局档案测试（106 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/stage2_anim_test.gd

# 7. 商业模拟深化、自研竞争力、双向代理商、外部代工与招标竞标回归测试（526 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/stage3_sim_test.gd

# 8. P1 缺陷专项回归套件（50 项，已接入 run_all_tests.ps1 与 CI；隔离 APPDATA 运行）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/p1_regression.gd

# 9. 全量 .gdshader 与内联 3D 着色器编译检查
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/compile_shaders.gd

# OpenGL 3.3 全场景实机截屏与布局越界探针（基准分辨率 1366×820，可通过环境变量 ZGC_SHOT_DIR 指定输出目录）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --rendering-driver opengl3 --resolution 1366x820 --path godot_v2 -s res://tests/render_probe.gd
```

渲染探针需要真实 OpenGL3 上下文（headless 无渲染目标，截图全黑），所以单独一条命令并自动校验
`perf-baseline.json` 的三项预算（标签绘制数 / 总部静态层重绘请求 / 布局越界）与 `[PASS]`、`[PERF_GATE_OK]`、
`[LAYOUT_OK]` 三个哨兵；`-ShotDir` 可指定截图输出目录。**真实渲染下自动存盘不会被 headless 分支拦下**，
所以脚本会给探针进程单独指一个空的 `APPDATA`（跑完即清理），不会覆写本机的滚动自动存档；
手工直接运行上面那条 `render_probe.gd` 命令时请自行把 `APPDATA` 指到空目录：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\run_render_probe.ps1
```

P1 回归套件已接入 `run_all_tests.ps1` 与 CI（通过隔离 `APPDATA` 保护真实存档）；手工单独运行时若槽位 3 已有存档仍会主动退出（退出码 2），不会覆盖玩家进度：

```powershell
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/p1_regression.gd
```

友商抢楼的 43 年 long-run 平衡探针（3 条路线 × 516 月，验证「始终为玩家保留至少 3 座可租写字楼」
契约；属设计验证工具，不计入 CI 断言基线）：

```powershell
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/rival_site_balance_probe.gd
```

终局评级分布探针（三档 bot × 43 年：basic 只做主业 / partial 加升设施 / full 再加并购，
输出总分、6 个分项与评级分布；**改 `ProgressionSim.GRADE_*` 阈值前必须先跑这个重取分布**）：

```powershell
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/grade_distribution_probe.gd
```

## V2.9.0 版本核心更新摘要
本版是一次全项目深度审查后的修正版：没有新增玩法，只修坐实的缺陷，并让界面上的数字与模拟层结算同源。
- **模拟层修正**：买断友商单品得来的产品不再被当作「迭代前代」继承起步进度、换机潮与品质保底，也不再写入品类传承；追加攻坚经费不再倒扣进度；持有自家公司股票不再在 12 月给自己发一笔「被动分红」；已停产或技术老化的产品不再被扣广宣费。
- **存档与流程**：读不出来的存档（版本不兼容或损坏）不再被当成空槽位一键覆盖，改为琥珀色「无法读取的存档」卡片并要求二次确认；月报开着时推进下一月不再叠「结算完成」提示条；开局向导第 2 步点「?」看完时代画卷后回到原步骤（之前会退回主菜单）。
- **界面数字与结算同源**：工厂产能改用工厂自己的扩产曲线（2026 年与旧口径差 3.4 倍）；订单、招标冲标与迟交事件显示扣渠道让利后的净回款；已入驻据点显示合同月租；商报「创刊于」固定为公司成立年；月报与金融页的成本口径文案对正月结字段；新项目工期预估把立项后的并行分摊算进去；维护补丁、加薪、飞艇广宣的悬浮提示与实际数值一致；负数金额不再出现双负号。
- **必然失败的按钮直接置灰并写明原因**：没有研发工程师时的「一键排满高利 OEM」、友商会谈的 2 个月冷却期与关系门槛、挖角攻心的声望门槛、已退市赛道的「迭代」。
- **工具链**：渲染探针进程隔离 `APPDATA`，不再覆写本机自动存档；P1 回归套件在存档槽 3 有存档时拒绝运行；自动化断言基线更新为 2,175 项。

## V2.8.0 版本核心更新摘要
- **真 3D 云海多岛跨桥扩区（48 街区 / 36 地标 / 16 处可拍购空地）**：完整保留中关村核心浮空岛 + 运河瀑布 + PBR 钴蓝/古铜/赭石建筑美术质感，新增【五道口科研副岛】【上地信息产业副岛】【永丰智造新城副岛】与 4 座金色抛物线跨云大桥及跨岛车流。
- **两步向导式开局（图1 → 图2）与多剧本重玩**：第 1 步支持 5 位主角身世 + `1984 / 2000 / 2010` 三大年代剧本 + 硬核/无尽开关；第 2 步以 4 张 `512×512` 彩绘建筑舞台卡展示起步办公楼、三联指标槽与资金跑道安全条。
- **Design System V2.8 与代理选品/在售货架重构**：全项目 UI 面板实现零裸 `#HEX` 硬编码与 `>=12px` 字号保底；货架拆分精简双排控制台、需关注筛选项、批量续约/停产清仓与在期代理两步防误触退租；选品大厅引入单台毛利/预估月利/预计回本三联指标与多维筛选排序。
- **四时代双路径目标链、上市后资本运作与多平台商业化**：新增 `era_quests.json` + `QuestSim` 双路径阶段目标链、IPO 后股份回购与年度分红、`2027+` 无尽长青模式、`PlatformBridge` 16 项 Steam 成就/Rich Presence/云存档桥接、触屏大按钮模式与 4 时代双声道无缝循环 OGG BGM。

