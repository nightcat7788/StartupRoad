# 音频场景归属与接入规格 · V1.0

> 范围：150 BPM 经营 BGM 的场景归属、接入路径与响度对齐。
> 代码依据：`godot_v2/core/audio_synth.gd`、`godot_v2/core/game_feel_config.gd`、
> `godot_v2/scenes/main.gd`、`godot_v2/scenes/intro_scroll_overlay.gd`、`godot_v2/tests/audio_suite.gd`。
> 生成物：`audio_out/biz-daily-150/`（主推）、`audio_out/biz-daily-150-chip/`（备选）。
> 状态：**素材已生成并体检通过，未接入游戏，未改动任何项目代码。**（审查更正：此状态已过期——提交 `68f5cb5`（2026-12-09 01:28）已把本曲接入为 **1990s** BGM 覆写：新增 `godot_v2/assets/audio/bgm_1990s.wav` + `.import`，`_load_bgm_override()` 增加同名 `.wav` 回退，`audio_suite.gd` 增加覆写轨断言，`.gitignore` 增加 `audio_out/`；运行期按 `state.year` 自动切歌，1990–1999 年份（含开场长卷 1994 章节）播本曲，其余三年代仍为合成 BGM。另外，工作区另有未提交的 wav→ogg 转换（非本文档作者所为，未提交）。）
> **审查更正（2026-12-09，基线 `9463fd6`）**：① 状态行已过期：`68f5cb5` 已接入 1990s BGM 覆写，工作区另有未提交的 wav→ogg 转换；② §一 循环接缝依据 `audio_synth.gd:813-815` 更正为 `:821`；③ §二/§三 `main.gd:2690` 更正为 `:2755`、`main.gd:795` 更正为 `:806`；④ §二 覆写口补注 `.wav` 支持；⑤ §五/§六 过期条目逐条补注落地现状（`assets/audio/` 目录已存在、`audio_out/` 已被 `.gitignore` 忽略、`_load_bgm_override()` 已支持 WAV）。**方案与数值均未改。**

---

## 一、先更正上一轮的两处错误

| 项 | 上一轮说法 | 实测结论 | 依据 |
|---|---|---|---|
| 现有四时代 BGM 折算 BPM | 「约 94 / 111 / 120 / 103 BPM」 | **该读法不成立。** `step_dur` 是"每 step 秒数"，而每 step 是 16 分音符还是 8 分音符，代码里**没有声明** | `audio_synth.gd` 只有 `step_dur` 与 16 步/段，无拍号与 BPM 常量 |
| 循环接缝 | 未提 | 现有四时代 BGM **不写 `smpl` 块**（`analyze_audio.py` 读数为「循环点：无」），但运行时由 `AudioStreamWAV.loop_mode = LOOP_FORWARD` 保证整段循环 | `analyze_audio.py` 实测 + `audio_synth.gd:821`（审查更正：原记 813-815，基线 `9463fd6` 上该行为 `wav.loop_mode = AudioStreamWAV.LOOP_FORWARD`，位于 `:821`） |

两种读法下 1980s 分别是 93.75 BPM（8 分读法）与 46.88 BPM（16 分读法），**结论相差一倍**。
本文档不再引用未声明的 BPM，只用可核实的量：`step_dur`、总帧数、时长。

---

## 二、游戏里的 BGM 到底按什么切（这是场景归属的前提）

**结论：这个游戏的 BGM 不按"场景"切，按"年代"切。** 全局只有一条 BGM 轨道。

| 事实 | 代码位置 |
|---|---|
| 只有一条 BGM 轨道（`_bgm_player` + 一个交叉淡入用的 `_bgm_player_next`） | `audio_synth.gd:201-207` |
| 年代由 `state.year` 驱动：`>=2014→2020s`、`>=2000→2000s`、`>=1990→1990s`、否则 `1980s` | `audio_synth.gd:425-435` |
| 年代切换 = 1.2 秒交叉淡入 | `audio_synth.gd:53` `BGM_CROSSFADE_SEC` |
| 每次界面刷新都会同步一次年代 | `main.gd:2755`（审查更正：原记 2690） `_audio.set_era_year(state.year)` |
| 开局强制 1980s | `main.gd:806`（审查更正：原记 795） |
| 开场长卷会随章节临时切年代（1984 / 1994 / 2005 / 2022），播完恢复 | `intro_scroll_overlay.gd:263`、`:299` |

所以「日常经营」在代码里**不是一个独立场景**，它就是**主游戏循环本身**——
玩家在 1984–2026 这 43 年里看着城市地图和总部内景做经营决策，BGM 全程在响。

`AudioSynth` 没有任何"进入某场景播某曲"的入口，唯一的外部覆写口是按年代命名的文件：

```text
res://assets/audio/bgm_<era>.ogg     # era ∈ {1980s, 1990s, 2000s, 2020s}
```

（审查更正：`68f5cb5` 起 `_load_bgm_override()` 同时接受同名 `.wav`——先查 `.ogg` 再查 `.wav`，`.wav` 自动置 `LOOP_FORWARD`；现位于 `audio_synth.gd:579-597`。）

---

## 三、场景归属（按代码实际触发点写）

### 3.1 本曲的归属

| 项 | 结论 |
|---|---|
| 用途 | 主游戏循环的经营底乐（玩家视角下的"日常经营"） |
| 覆盖 | 城市地图、总部内景、各经营面板、月末结算等**所有非事件时刻** |
| 触发点 | `main.gd:2755`（审查更正：原记 2690）每次界面刷新同步年代 → `AudioSynth._sync_bgm_playback()` |
| 不覆盖 | 重大事件（走 SFX + BGM 闪避，见 3.3）；开场长卷（走 `intro_scroll_overlay.gd` 的年代临时切换） |
| 现状 | 走的是 `AudioSynth` 内存合成 BGM；本曲**尚未接入**（审查更正：已过期——`68f5cb5` 已将本曲接入为 **1990s** 覆写轨，游戏内 1990–1999 年份自动播放本曲，其余三年代仍为合成 BGM） |

### 3.2 接入的两种含义，必须分清

| 方案 | 做法 | 效果 | 代价 |
|---|---|---|---|
| **A. 覆写某一年代** | 放 `bgm_<era>.ogg` 进 `godot_v2/assets/audio/` | **只替换那一个年代**的曲子，其余三年代仍是合成 BGM | 150 BPM 与另外三年代的 `step_dur` 节奏不同代，跨年代切换时听感会跳 |
| **B. 全年代统一** | 四首全换成同一套 150 BPM 规格（或四首都生成） | 节奏统一 | 需要 4 首素材 + 转 4 个 OGG |

**当前只有 1 首素材，因此方案 A 是唯一能立刻落地的。** 选哪个年代由你定。（审查更正：方案 A 已按 **1990s** 落地——`68f5cb5`；是否扩展到四首全套仍未决策。）

### 3.3 与 SFX / 闪避的关系（接入后自动生效，无需改代码）

| 事件 | SFX | BGM 行为 |
|---|---|---|
| 重大喜讯 / 解锁 / 警报 | `fanfare` / `unlock` / `alert` | **闪避 -5.5 dB**，保持 0.55 s，再 0.45 s 恢复 |
| 现金入账 | `cash` | 不闪避 |
| 月末推进 | `advance` | 不闪避 |
| 按钮 / 悬停 | `click` / `hover` | 不闪避 |

依据：`audio_synth.gd:473-476`、`game_feel_config.gd:12-14`。
**150 BPM 的曲子在 0.55 s 闪避窗口里只走约 1.4 拍**，闪避足够短，不会打断旋律。

---

## 四、响度对齐（接入前必须处理的一项）

`BGM_BASE_DB = -20.0`（`game_feel_config.gd:11`）是按**合成 BGM 的电平**标定的。
本曲峰值已归一化到 -1 dBFS，而现有合成 BGM 的峰值只有 -2.6 ~ -3.0 dBFS，
且本曲波峰因数更高（平均能量更低）。**直接丢进去会偏轻。**

实测对照：

| 素材 | 采样率 | 声道 | 时长 | 峰值 dBFS | RMS dBFS | 波峰因数 dB | 频谱重心 Hz |
|---|---|---|---|---|---|---|---|
| **biz-daily-150**（主推） | 44100 | 2 | 32.000 s | **-1.00** | **-17.57** | 16.57 | 3084 |
| biz-daily-150-chip（备选） | 44100 | 2 | 32.000 s | -1.00 | -15.62 | — | — |
| 现有 1980s | 22050 | 1 | 20.480 s | -2.86 | -15.52 | 12.66 | 304 |
| 现有 1990s | 22050 | 1 | 17.282 s | -3.02 | -15.65 | 12.63 | 413 |
| 现有 2000s | 22050 | 1 | 16.002 s | -2.63 | -15.10 | 12.47 | 955 |
| 现有 2020s | 22050 | 1 | 18.561 s | -2.64 | -15.74 | 13.10 | 326 |

两个可核实的差距：

1. **RMS 差 1.9 ~ 2.5 dB**：本曲 -17.57，合成 BGM 在 -15.10 ~ -15.74。
   接入后本曲会比合成 BGM 轻约 2 dB，**需要把 `BGM_BASE_DB` 调高约 +2 dB，或在转换时做增益**。
2. **频谱重心差 3 ~ 10 倍**：本曲 3084 Hz，合成 BGM 304 ~ 955 Hz。
   本曲能量集中在中高频，低频偏薄——**手机外放上会显得更轻、偏亮**，耳机上才完整。
   这是 `marimba_fm` + `harp_pluck` 编制的固有特征，不是错误。

> 现有四时代 BGM 的 RMS 基线另有断言保护：`audio_suite.gd:7`
> `LEGACY_BGM_RMS_DB = {1980s: -14.0, 1990s: -14.3, 2000s: -13.8, 2020s: -14.0}`，
> 合成 BGM 必须在 ±2 dB 内。**该断言只管合成路径，不受外部覆写影响**，所以覆写不会让套件变红。

---

## 五、接入步骤（需要你先定年代）

（审查更正：年代已定并落地——`68f5cb5`（2026-12-09 01:28）已按 **1990s** 完成本节步骤 1–3；步骤 4 提交说明自称已做响度匹配（loudness-matched）且 `BGM_BASE_DB` 仍为 `-20.0`；步骤 5 是否已做无法核实。）

1. 建目录 `godot_v2/assets/audio/`（当前不存在，`ls godot_v2/assets` 只有 art / branding / shaders / ui）。（审查更正：目录现已存在，基线 `9463fd6` 上 `ls godot_v2/assets` 为 art / audio / branding / fonts / shaders / ui。）
2. 选年代，把素材命名为 `bgm_<era>.ogg`。（审查更正：已按 1990s 落地——`68f5cb5` 先以 `bgm_1990s.wav` 入库，工作区另有未提交的 `bgm_1990s.ogg` + `.import`。）
3. 转 OGG（本机无 ffmpeg / oggenc / sox，需先装）：
   ```bash
   ffmpeg -i biz-daily-150.wav -c:a libvorbis -q:a 5 bgm_1990s.ogg
   ```
   备用路径：直接把 WAV 放进 `res://audio/`，在 Godot 导入面板设
   Loop Mode = Forward、Loop Begin = 0、Loop End = 1411200、Compress = Vorbis。
   **注意**：`_load_bgm_override()`（`audio_synth.gd:579-589`）只处理
   `AudioStreamOggVorbis` 并置 `loop = true`；放 WAV 需要改这 6 行。
   （审查更正：已过期——`68f5cb5` 已让该函数支持同名 `.wav`（现 `audio_synth.gd:579-597`，先查 `.ogg` 再查 `.wav`，`.wav` 自动置 `LOOP_FORWARD`），放 WAV 不再需要改代码。）
4. 调响度（见第四节第 1 点）。
5. 实机试听：手机外放一次、耳机一次。

---

## 六、待确认

| 事项 | 影响 | 提供方 | 闭合方式 | 不闭合后果 | 状态 |
|---|---|---|---|---|---|
| 覆写哪个年代 | 决定本曲在 43 年里哪一段响起 | 用户 | 指定 1980s / 1990s / 2000s / 2020s 之一 | 无法落地接入 | **待确认**（审查更正：已落地——`68f5cb5` 选定 **1990s** 接入） |
| 是否要四首全套 | 决定节奏是否跨年代统一 | 用户 | 说明只换一首还是四首全换 | 跨年代切换时听感跳变 | 待确认（审查更正：截至 `9463fd6` 仍未决策，HEAD 仅 1990s 一首覆写，其余三年代仍为合成 BGM） |
| WAV→OGG 转换 | 覆写插槽只读 OGG | 用户 | 装 ffmpeg，或改 `_load_bgm_override` 支持 WAV | 无法用覆写插槽接入 | 未做（审查更正：已过期——`68f5cb5` 已改 `_load_bgm_override` 支持 WAV 并以 `bgm_1990s.wav` 入库接入；工作区另有未提交的 wav→ogg 转换产物 `bgm_1990s.ogg`，本机 PATH 上仍无 ffmpeg / oggenc / sox，转换方式不明） |
| 音色实际听感 | 合成音色骨架，非录音成品 | 用户试听 | 播放 WAV 后给判断 | 音色偏电子，但结构/循环/时值正确 | 待核验 |
| `BGM_BASE_DB` 是否调高 | 本曲比合成 BGM 轻约 2 dB | 用户 | 接入后试听决定 | 背景乐偏弱 | 待决策（审查更正：截至 `9463fd6` 仍为 `-20.0` 未调；`68f5cb5` 提交说明自称已做响度匹配 loudness-matched） |
| `audio_out/` 是否入库 | 11 MB WAV 未被 .gitignore 忽略 | 用户 | 加忽略条目或确认入库 | 仓库体积膨胀 | 待决策（审查更正：`68f5cb5` 已把 `audio_out/` 加入 `.gitignore`，「未被忽略」的前提已不再成立） |
| 现有 BGM 的真实 BPM | 需代码补充拍号声明才能确定 | 开发 | 在 `ERA_THEMES` 加显式拍号/BPM 字段 | 只能按 `step_dur` 与时长讨论，无法做节奏对齐 | **待核验** |

---

## 七、复现

```bash
# 主推版
python scripts/musicgen.py --style menu --mood happy --tempo 150 --bars 20 \
    --key A --name biz-daily-150 --engines godot --out ./audio_out/biz-daily-150

# 用 spec 逐字节复现（已实跑比对 sha256 一致）
python scripts/musicgen.py --spec audio_out/biz-daily-150/biz-daily-150.spec.json --out ./audio_out/rerun
```

默认 seed 固定为 `20260927`，同参数同规格逐字节可复现。

（审查更正：`scripts/musicgen.py` 与 §一 提到的 `analyze_audio.py` 均不在本仓库（`git ls-files` 查无，全盘 find 未见），系仓库外工具；`audio_out/biz-daily-150/`、`audio_out/biz-daily-150-chip/` 及 `biz-daily-150.spec.json` 在磁盘上仍在（该目录自 `68f5cb5` 起已被 `.gitignore` 忽略，仅存在于本地工作区）。seed 与逐字节复现结论未复跑，维持原文。）
