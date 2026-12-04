# 《中关村启示录》Godot 4.3 原生商业重制版

基于 **Godot 4.3 + GDScript** 打造的 1984—2026 四十三年中关村科技商业模拟经营游戏：36×36 时代演进中关村实景沙盘与全幅 2.5D 现代科技公司总部双主视图，完整涵盖代理货架、三维权重自研工坊、自有生产工厂与 OEM 代工、中关村地产与储备空地自建、传奇人才招募与一对一互动、20 只行业联动科创股市与敲钟 IPO、商战法务与 30 家活跃友商掌门博弈。

## 快速启动

双击运行 [godot_v2/launch_zgc_v2.bat](godot_v2/launch_zgc_v2.bat)，或在命令行执行：

```powershell
.\.tools\godot\Godot_v4.3-stable_win64.exe --path godot_v2
```

## 目录结构

- `godot_v2/`：游戏主工程（`project.godot`、`core/` 模拟引擎、`scenes/` 城市与总部舞台、`ui/` 商业界面组件、`data/` 静态配置、`assets/` 美术与图标、`tests/` 自动化测试）
- `tools/`：静态数据与图集生成脚本（`build-godot-v2-data.py`、`slice-godot-v2-art.ps1`）
- `.tools/`：本地便携版 Godot 4.3 运行时（不进 Git）

## 自动化测试

一键运行全部 4 套测试（内置超时防挂死、完成哨兵 `[SUITE_COMPLETE]` 与脚本报错强校验）：

```powershell
.\godot_v2\run_all_tests.ps1
```

单独运行单项套件：

```powershell
# 单元测试与 43 年多路线平衡（56 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/run_tests.gd

# 深度对抗、边界、存档与 5 主角蒙特卡洛（328 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/deep_qa_suite.gd

# UI 生命周期冒烟测试
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/ui_smoke_test.gd

# 深度 GUI 端到端交互测试（62 项）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --headless --path godot_v2 -s res://tests/deep_ui_e2e.gd

# OpenGL 3.3 全 23 场景实机截屏采集（可通过环境变量 ZGC_SHOT_DIR 指定输出目录）
.\.tools\godot\Godot_v4.3-stable_win64_console.exe --rendering-driver opengl3 --resolution 1366x768 --path godot_v2 -s res://tests/render_probe.gd
```
