# 《创业之路》Godot 4.3 原生商业模拟经营游戏

基于 **Godot 4.3 + GDScript** 打造的 1984—2026 四十三年中关村科技商业模拟经营游戏：36×36 时代演进中关村实景沙盘与全幅 2.5D 现代科技公司总部双主视图，完整涵盖代理货架、三维权重自研工坊、自有生产工厂与 OEM 代工、中关村地产与储备空地自建、传奇人才招募与一对一互动、20 只行业联动科创股市与敲钟 IPO、商战法务与 30 家活跃友商掌门博弈。

## 快速启动

双击运行 [godot_v2/launch_zgc_v2.bat](godot_v2/launch_zgc_v2.bat)，或在命令行执行：

```powershell
.\.tools\godot\Godot_v4.3-stable_win64.exe --path godot_v2
```

## 目录结构

- `godot_v2/`：游戏主工程（`project.godot`、`export_presets.cfg`、`build_release.ps1`、`core/` 模拟引擎、`scenes/` 城市与总部舞台、`ui/` 商业界面组件、`data/` 静态配置、`assets/` 美术与品牌图标、`tests/` 自动化测试）
- `tools/`：静态数据与图集脚本（`validate_data.py`、`build-godot-v2-data.py`、`slice-godot-v2-art.ps1`）
- `.tools/`：本地便携版 Godot 4.3 运行时、4.3.stable Windows 导出模板与 `rcedit`（不进 Git）

## 一键打包 Windows 独立发行包（v2.4.0）

内置打包前静态数据校验（`tools/validate_data.py`）、全部 7 套自动化测试、Godot 4.3 Release 导出、自定义 `.ico` 与 PE 版本信息压印、可选代码签名（`-SignCertThumbprint`）、`SHA256SUMS.txt` 清单生成及 `StartupRoad_v2.4.0_win64.zip` 归档（输出位于 `godot_v2/builds/`，已配置 `.gitignore`）：

```powershell
.\godot_v2\build_release.ps1 -Configuration Release -CreateZip
```

## 静态数据校验与自动化测试

静态 JSON 配置完整性与商标合规校验（零外部依赖，Python 3.10+）：

```powershell
python tools/validate_data.py
```

一键运行全部 7 套测试（自动探测 Godot 4.3，内置超时防挂死、完成哨兵 `[SUITE_COMPLETE]`、脚本报错与 ObjectDB 泄漏强校验）：

```powershell
.\godot_v2\run_all_tests.ps1
```

单独运行单项套件：

```powershell
# 1. 单元测试与 43 年多路线平衡（64 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/run_tests.gd

# 2. 深度对抗、边界、存档与 5 主角蒙特卡洛（374 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/deep_qa_suite.gd

# 3. UI 生命周期冒烟测试
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/ui_smoke_test.gd

# 4. 深度 GUI 端到端交互测试（21 步全闭环）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/deep_ui_e2e.gd

# 5. 四时代程序化音频与交叉淡入测试（149 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/audio_suite.gd

# 6. 批次 3 动画、昼夜静态层不变式、开场画卷与跨局档案/成就测试（42 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/stage2_anim_test.gd

# 7. Stage 3 商业模拟深化（四大功能区、设施、主程/店长、V2 换机潮、战略并购与 3.8 平衡，187 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/stage3_sim_test.gd

# OpenGL 3.3 全场景实机截屏与 5 分辨率布局越界探针（可通过环境变量 ZGC_SHOT_DIR 指定输出目录）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --rendering-driver opengl3 --resolution 1366x768 --path godot_v2 -s res://tests/render_probe.gd
```
