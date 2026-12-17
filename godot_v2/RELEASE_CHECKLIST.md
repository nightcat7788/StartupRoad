# 《创业之路》v3.3.0 三端正式上架签发手册

本手册覆盖 **Windows（Steam / 独立包）**、**Android（Google Play AAB / 本地 APK）** 与 **macOS（Developer ID 公证 / 便携签名）** 的正式发布命令与上线前门禁清单。

---

## 一、发布前自动门禁（必跑全绿）

```powershell
# 1. UI Token、字号底线与模块行数预算检查
python tools/check_ui_tokens.py

# 2. 三端导出预设版本一致性 + Android SDK/AAB + 构建脚本合规检查
python tools/validate_release_presets.py

# 3. 数据校验 + 全量自动化测试（Windows PowerShell 5.1）
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\run_all_tests.ps1

# 4. 真实 OpenGL3 渲染探测与布局零违规检查
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\run_render_probe.ps1
```

---

## 二、Windows（Steam / SmartScreen Authenticode 签发）

> 前置：安装 Windows SDK（含 `signtool.exe`）并导入 EV / OV 代码签名证书至当前用户证书库。

```powershell
# 独立发行版 + Authenticode SHA256 签名 + ZIP + SHA256SUMS.txt
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 `
  -Configuration Release -Platform Windows -Target Standalone -CreateZip `
  -SignCertThumbprint "<证书SHA1指纹>"

# Steam 分发轨（输出至 godot_v2\builds\win64_steam\ 并自动写入 steam_appid.txt）
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 `
  -Configuration Release -Platform Windows -Target Steam -SteamAppId <AppID> `
  -SignCertThumbprint "<证书SHA1指纹>"
```

- 校验签名：`signtool verify /pa /v .\godot_v2\builds\win64\StartupRoad.exe`
- Steamworks 后台：配置 **Steam Auto-Cloud** 映射 `%APPDATA%\Godot\app_userdata\创业之路\*.json`。

---

## 三、Android（Google Play AAB 导出与签名）

> 前置：
> 1. 在 Godot 4.3 编辑器执行 **Project -> Install Android Build Template**（或将官方 `android_source.zip` 解压至 `godot_v2\android\build\`，确保存在 `godot_v2\android\build\build.gradle`）。
> 2. 准备正式 Play App Signing 上传密钥（`.keystore`）与 JDK 17（`keytool` / `jarsigner`）及 Android SDK build-tools。
> 3. 预设 `[preset.4]`（`Android (Google Play AAB)`）已强制配置 `minSdk=24`、`targetSdk=34`、`arm64-v8a` 与 `export_format=1`。

```powershell
# 1. Google Play 正式上架 AAB 导出 + jarsigner SHA256withRSA 签名 + SHA256SUMS.txt
$env:ZGC_ANDROID_KEY_PASS = "<正式Keystore密码>"
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 `
  -Configuration Release -Platform Android -AndroidFormat Aab `
  -AndroidKeystorePath "<正式upload.keystore路径>" -AndroidKeyAlias "<Alias>"

# 2. 本地直装调试/分发 APK（保持离线零 Gradle 兼容，走 apksigner v1+v2+v3）
powershell -NoProfile -ExecutionPolicy Bypass -File .\godot_v2\build_release.ps1 `
  -Configuration Release -Platform Android -AndroidFormat Apk `
  -AndroidKeystorePath "<正式keystore路径>" -AndroidKeyAlias "<Alias>"
```

- 校验 AAB 签名：`jarsigner -verify -verbose -certs .\godot_v2\builds\android\StartupRoad_v3.3.0_android.aab`

---

## 四、macOS（Universal 导出、Developer ID 签名与 Apple 公证）

> 前置：Windows 下使用 `build_release.ps1 -Platform macOS` 通过 `rcodesign` 执行便携 Ad-hoc 签名；正式 Mac App Store / Gatekeeper 分发需在 macOS 上使用 **Developer ID Application** 证书与 `notarytool` 公证。

```bash
# 在 macOS 上对导出的 Universal .app 执行 Developer ID 签名与 Apple 公证
codesign --deep --force --options runtime --timestamp \
  --sign "Developer ID Application: <Team Name> (<TEAM_ID>)" \
  "StartupRoad.app"

ditto -c -k --keepParent "StartupRoad.app" "StartupRoad_v3.3.0_macos.zip"

xcrun notarytool submit "StartupRoad_v3.3.0_macos.zip" \
  --apple-id "<AppleID>" --team-id "<TEAM_ID>" --password "<App专用密码>" --wait

xcrun stapler staple "StartupRoad.app"
spctl --assess --type exec --verbose=4 "StartupRoad.app"
```

---

## 五、上架前人工终检清单

- [ ] `export_presets.cfg` 与 `build_release.ps1` 中的发行主体信息、包名（`com.startuproad.zgc`）及版本（`3.3.0` / `30300`）已确认。
- [ ] `godot_v2/` 下无残留 `Godot/` 临时用户目录，避免被 `data/*.json` 过滤器误打入包体。
- [ ] 随包许可文件 `THIRD_PARTY_LICENSES.txt` 与 `LICENSE-OFL-1.1.txt` 已自动复制进产物目录并纳入 `SHA256SUMS.txt`。
- [ ] 在 Windows（1080p / 1.35× DPI）、Android（20:9 窄屏触控）与 macOS（Retina）完成首屏与存档/读档实机抽检。
