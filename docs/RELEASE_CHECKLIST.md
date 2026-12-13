# 《创业之路》v2.9.0 商业发行上线清单

本清单列出从当前已验证发行版迈向正式商店发售（Steam / itch.io / 国内渠道）的最终人工步骤与零改代码扩展入口。

## 1. 发行主体与法务信息替换（发版前必做）
- 在 `godot_v2/export_presets.cfg` 与 `godot_v2/build_release.ps1` 中将占位主体 `Startup Road Studio` 替换为你的真实工作室/公司名称与版权声明。
- `THIRD_PARTY_LICENSES.txt` 已自动随 `build_release.ps1` 复制进 `builds/win64/` 与发行 `.zip`，请勿删除。
- 如上架 Steam，请在 Steamworks 后台「内容调查」中按实际情况填写 AI 辅助美术生成披露说明，并确认 `godot_v2/assets/art/` 与 `assets/branding/` 具备商用权属。

## 2. 可选资源即插即用（零代码改动）
- **内嵌免费可商用中文字体（强烈建议）**：
  - 将 SIL OFL 1.1 协议的思源黑体 / Noto Sans SC / 霞鹜文楷放入 `godot_v2/assets/fonts/`，命名为 `cjk_regular.ttf`（或 `.otf`）与 `cjk_bold.ttf`（或 `.otf`）。
  - `ThemeFactory` 启动时会自动优先加载内嵌字体，未放置时无缝回退跨平台系统字体。
- **替换 4 个时代真实编曲 BGM**：
  - 将四首 `.ogg` 或 `.wav` 音轨放入 `godot_v2/assets/audio/`，分别命名为 `bgm_1980s.ogg`、`bgm_1990s.ogg`、`bgm_2000s.ogg`、`bgm_2020s.ogg`。
  - `AudioSynth._load_bgm_override()` 会自动优先播放外部音轨并保留交叉淡入过渡。

## 3. Steamworks / GodotSteam 接入步骤（若上 Steam）
1. 将编译好的 GodotSteam GDExtension 放入 `godot_v2/addons/godotsteam/`（或使用 GodotSteam 导出模板）。
2. 在输出目录旁放置你的 `steam_appid.txt`（上线时由 Steam 客户端自动接管）。
3. `PlatformBridge` 已预置全生命周期钩子（`initialize_platform`、`run_callbacks`、`unlock_achievement`、`sync_all_achievements`、`set_rich_presence`、`is_cloud_enabled`），无需修改业务层代码即可自动启用。
4. 在 Steamworks 后台配置 **Steam Auto-Cloud**，将 Windows 存档路径映射至 `%APPDATA%\Godot\app_userdata\创业之路\*.json`。

## 4. Windows / Android 代码签名与发行包构建
```powershell
# 无证书本地验证构建（Windows + Android 双平台 + 8 套测试 + JSON 校验 + 许可清单 + ZIP/APK + SHA256SUMS）
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 -Configuration Release -Platform All -CreateZip

# 含正式 Windows 代码签名与 Android 上架签名密钥的发行构建
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 -Configuration Release -Platform All -CreateZip -SignCertThumbprint "<你的证书SHA1指纹>" -AndroidKeystorePath "<正式发布keystore路径>"
```

## 5. 发版前门禁补充（v2.9.0 起）
- [x] 2026-12-13 已补跑两道不在 `run_all_tests.ps1` 内的门禁：`run_render_probe.ps1` 真实 OpenGL3 渲染通过（23 张截图、`[PERF_GATE_OK]`、`[LAYOUT_OK]`）；`tests/p1_regression.gd` 通过（48 passed / 0 failed）。
- [ ] 升版后核对 `project.godot` 的 `config/version`、`export_presets.cfg` 的 Windows/Android/macOS 版本字段、`perf-baseline.json` 的 `version` 与 `min_automated_assertions`（取 6 套计数套件的实测总数）、`README.md` 标题与各套件项数、`tools/update_source_manifest.py` 的 `PACKAGE`，最后重新生成 `SOURCE_MANIFEST.json`。
- [ ] 改过任何 `.ps1` 后用 Windows PowerShell 5.1 实跑一遍并确认关键赋值真的执行：它会把无 BOM 的 UTF-8 脚本按 GBK 读，中文注释行末字节错位时会悄悄吃掉下一行代码（语法检查发现不了）。带中文注释的脚本必须保留 UTF-8 BOM（`run_render_probe.ps1` 已带），新增注释建议直接写英文。
- [ ] 构建前确认工程树里没有 `godot_v2/Godot/` 这类目录：Godot 进程在 `APPDATA` 为空时会把 `user://` 写进工程目录，而导出预设的 `include_filter="*.json"` 会把这些存档打进发行包。

## 6. 上线前外部盲测检查项（建议 10–20 名目标玩家）
- [ ] 全新玩家前 15 分钟无外援理解「代理进货 → 招人研发 → 扩建卖场/工厂 → 推进月份」核心循环。
- [ ] 分别在 1080p、2K（缩放 115%）、4K（缩放 130%）及轻薄本核显（3D 画质「流畅」档）下实机运行无卡顿、无排版遮挡。
- [ ] 在 Android 真机（20:9 窄屏与常规屏）验证触控平移/双指缩放、市场 5 标签换行高度、顶部宏观周期徽标宽度与地图广告标语输入时的软键盘遮挡。
- [ ] 验证「每月自动存盘 + 关闭窗口自动存盘 + 滚动双备份回退」在异常断电/强杀场景下无损坏。
- [ ] 校验 NVIDIA / AMD / Intel 核显 OpenGL 3.3 启动与 3D 沙盘渲染无闪烁。
