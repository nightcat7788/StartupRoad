# 《创业之路》v4.0.0 三端商业发行与签发手册

本手册为全仓唯一权威发售清单，覆盖 **Steam / Windows、Google Play (Android AAB API 36)、macOS Universal** 的正式签名、公证、门禁与合规检查。

---

## 1. 发行主体与法务信息
- 正式发售前确认 `godot_v2/export_presets.cfg` 与 `godot_v2/build_release.ps1` 中的公司名、包名（`com.startuproad.zgc`）、版本号（`4.0.0` / PE `4.0.0.0` / Android `40000`）。
- `THIRD_PARTY_LICENSES.txt` 与 `godot_v2/assets/fonts/LICENSE-OFL-1.1.txt` 由 `build_release.ps1` 自动随三端产包附带，请勿删改。
- 如上架 Steam，请在 Steamworks「内容调查」如实披露 AI 辅助生成的美术资源并确保商用权属。

---

## 2. 发版前强制自动化门禁与 Git Hook
1. 启用本地预提交守卫（防止 `SOURCE_MANIFEST.json` 漏记新增文件或预设漂移）：
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\install_git_hooks.ps1
   ```
2. 发版前全量核验（必须全部 0 失败）：
   ```powershell
   python tools/validate_release_presets.py
   python tools/check_ui_tokens.py
   python tools/validate_data.py
   python tools/check_inheritance_inversion.py godot_v2
   python tools/update_source_manifest.py --check
   ```
   > 新增或删除文件时，务必先 `git add` 新增文件，再运行 `python tools/update_source_manifest.py` 并 `git add SOURCE_MANIFEST.json`。
3. 跑通全部 Godot 自动化套测（`compile_shaders`、`audio_suite`、`stage2_anim_test`、`run_tests`、`stage3_sim_test`、`deep_qa_suite`、`p1_regression`、`deep_ui_e2e`、`render_probe` 与 4 支平衡探针）。
4. 确认工程目录下无 `godot_v2/Godot/` 临时目录，避免将本地测试存档打入发行包。

---

## 3. Windows / Steam 正式签发（Authenticode 防 SmartScreen）
- **Steam 构建**（无需强制本地 EV 签名，可按需启用 Steamworks）：
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 -Configuration Release -Platform Windows -Target Steam -SteamAppId <APP_ID> -CreateZip
  ```
- **独立安装包 / 正式 Authenticode 签名**（支持环境变量自动注入或参数传入，CI 加 `-RequireStoreSigning` 强校验）：
  ```powershell
  $env:ZGC_WIN_SIGN_THUMBPRINT = "<证书SHA1指纹>"   # 或 $env:ZGC_WIN_SIGN_PFX + $env:ZGC_WIN_SIGN_PASS
  powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 -Configuration Release -Platform Windows -CreateZip -RequireStoreSigning
  ```
- Steam Auto-Cloud 存档路径映射：`%APPDATA%\Godot\app_userdata\创业之路\*.json`（单局存档）与 `%APPDATA%\Godot\app_userdata\创业之路\*.cfg`（含 `zgc_v2_profile.cfg` 跨局成就与名人堂档案，务必同时勾选）。
- 商业发行前建议按需评估 `encrypt_pck`（须使用自定义编译模板密钥）与 Linux / Steam Deck（1280×800）导出预设，当前全部界面字号已守住 `>= 12px` 底线。

---

## 4. Android / Google Play 正式签发（API 36 · Signed AAB）
- **本地侧载测试（非 Gradle APK，`preset.2`）**：
  - Godot 4.3 要求非 Gradle 预设 `min_sdk=""` / `target_sdk=""`（沿用模板内置 SDK）。
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\build_android_local.ps1
  ```
- **Google Play 正式上架（Gradle AAB，`preset.4`，`min_sdk="24"` / `target_sdk="36"`）**：
  1. 在 Godot 编辑器执行 `Project -> Install Android Build Template...` 安装 `godot_v2/android/build`；
  2. 在 `godot_v2/android/build/config.gradle` 将 `compileSdk` 与 `targetSdk` 确认为 `36`（满足 2026-08-31 起 Google Play 强制 API 36 要求），并确保 Android SDK 已安装 `platforms;android-36` 与对应 `build-tools`；
  3. 导出并签名 AAB：
     ```powershell
     $env:ZGC_ANDROID_KEY_PASS = "<正式上传密钥密码>"
     powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 -Configuration Release -Platform Android -AndroidFormat Aab -AndroidKeystorePath "<正式发布keystore路径>" -AndroidKeyAlias "<alias>"
     ```
  4. 校验 AAB 签名与包结构：
     ```powershell
     jarsigner -verify -verbose -certs .\godot_v2\builds\StartupRoad_v4.0.0_android.aab
     java -jar bundletool.jar validate --bundle=.\godot_v2\builds\StartupRoad_v4.0.0_android.aab
     ```

---

## 5. macOS Universal 正式签名与 Apple 公证（Notarization）
- 因 Godot 4.3 在 Windows 宿主下内置 lipo/签名存在空二进制缺陷，预设 `codesign=0 / notarization=0`，统一由 `tools/sign_macos_release.py` 调用 `rcodesign` 执行后置签名与公证：
  - **本地开发构建（Ad-hoc 签名）**：
    ```powershell
    powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 -Configuration Release -Platform macOS -CreateZip
    ```
  - **正式发售构建（Developer ID + Apple 公证装订）**：
    ```powershell
    $env:ZGC_MAC_SIGN_P12 = "<Developer_ID_Application.p12>"
    $env:ZGC_MAC_SIGN_PASS = "<P12密码>"
    $env:ZGC_MAC_NOTARY_API_KEY = "<AppStoreConnect_API_Key.json>"
    powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 -Configuration Release -Platform macOS -CreateZip -RequireStoreSigning
    ```

---

## 6. 上线前真机实测核对
- [ ] Windows 1080p / 2K (125%) / 4K (135%) 与核显流畅档下 3D 沙盘、年代过场与 5 时代 44.1kHz 立体声 BGM 切换流畅。
- [ ] Android 真机（20:9 窄屏与常规屏）验证 44dp 触控热区、双指缩放、金额按钮完整直显与软键盘遮挡。
- [ ] 核验自动存档 + 滚动双备份在强杀恢复场景下零损坏，且 `godot_v2/builds/SHA256SUMS.txt` 与最终产包一致。
