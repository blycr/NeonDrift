# 霓驰 NEON DRIFT（画质与管线预编译优化版源码）

## 原作者与版权声明

- **原作**：《霓驰 NEON DRIFT》（龙骑士大赛 · 第二期参赛作品）
- **原作者**：**[盒子姬](https://space.bilibili.com/6878999)**
- **使用模型与工具**（结合游戏内制作人员名单与 [打开工程.txt](打开工程.txt)）：
  - 制作方式：**豆包**指挥 **GPT 6.3 Astra** 制作（程序 / 音效 / 模型 / 场景美术 · Blender / Godot）
  - 原开发引擎：Godot 4.7.1（本仓库已验证适配 Godot 4.8-stable）
  - 音乐生成：Suno
  - 电台配音：Fish Audio S3-Pro
- **第三方许可与署名**：
  - 音效授权与来源：[许可/音效署名.txt](许可/音效署名.txt)（CC0 / CC-BY 3.0）
  - 引擎许可：[许可/Godot-LICENSE.txt](许可/Godot-LICENSE.txt)
  - 第三方组件声明：[许可/Godot-THIRDPARTY.txt](许可/Godot-THIRDPARTY.txt)

> 本仓库基于原作本地开发源码，仅针对画质清晰度、抗锯齿与着色器/Vulkan 管线预编译进行了调优。原作游戏内容、美术、音频、配音及基础代码的权利均归原作者及对应权利人所有。

---

## 本版优化内容

### 1. 画面清晰度与抗锯齿
- **[NeonDrift/shaders/lens.gdshader](NeonDrift/shaders/lens.gdshader)**：移除常规巡航（420 km/h）下全程常驻的 11 次采样径向模糊与外围 RGB 色散；冲刺外围拖影（`rush`）由 18 次采样 / `92%` 权重减弱为 8 次采样 / `20%` 权重；仅在音爆、弹射、擦碰/命中瞬间保留轻度瞬态径向快门与色散，并保留速度线效果。
- **[NeonDrift/shaders/interface.gdshader](NeonDrift/shaders/interface.gdshader)**：主菜单背景（`pause_mix == 0`）直接输出原始画面，移除 `0.93` 缩放裁剪与 9 点全屏模糊；仅在暂停菜单按 `pause_mix` 混合轻度模糊，保留左侧压暗渐变。
- **[NeonDrift/scripts/lighting.gd](NeonDrift/scripts/lighting.gd)** / **[NeonDrift/scripts/skyline.gd](NeonDrift/scripts/skyline.gd)** / **[NeonDrift/project.godot](NeonDrift/project.godot)**：高画质档升级为 **4× MSAA** 并关闭模糊的 FXAA（中画质档为 2× MSAA），启用去色带（`use_debanding`）与 16× 各向异性过滤，收紧阴影柔化与 7 级 Additive 泛光扩散权重，并保持 `volumetric_fog_temporal_reprojection_enabled = false` 以避免 50 m 原点重置残影。
- 补齐 `NeonDrift/assets/art/holograms.png.import` 与 `NeonDrift/assets/fleet/markings.png.import` 的 Mipmaps（`mipmaps/generate=true`），减少远距离全息招牌与机身贴花的闪烁。

### 2. 卡顿治理与全量着色器预编译
- **[NeonDrift/project.godot](NeonDrift/project.godot)**：垂直同步调整为 Mailbox（`vsync_mode = 3`），消除高刷屏撕裂与 FIFO 阻塞毛刺；平衡 `volumetric_fog`（`96×96×80`）、`ssao/ssil`（`half_size = true`）与 `ssr_max_steps`（`64`）以兼顾画质与稳定 60 FPS。
- **[NeonDrift/scripts/shader_precompile.gd](NeonDrift/scripts/shader_precompile.gd)** / **[NeonDrift/scripts/run.gd](NeonDrift/scripts/run.gd)** / **[NeonDrift/scripts/profile.gd](NeonDrift/scripts/profile.gd)** / **[NeonDrift/scripts/interface.gd](NeonDrift/scripts/interface.gd)**：
  - 新增三阶段分帧全量预编译器，覆盖场景树及懒加载的 3D 材质与真实网格顶点格式、方向光与聚光灯阴影、`OmniLight3D`、半透明变体、`MultiMesh` 实例化及后处理着色器。
  - 缓存签名 `<Godot版本>-q<画质档>-v2` 写入用户存档 `night_profile.json`；签名变更或首次启动时自动执行并显示进度卡片，已缓存时走轻量预热直接进入游戏。
  - 在 **「设置 → 着色器预编译」** 中提供 **`首次`** / **`每次`** / **`立即编译`** 选项及实时 **`已缓存` / `未编译`** 状态显示（暂停菜单内手动重编不会重置对局）。
  - 支持命令行参数 `--force-precompile` 强制触发全量预编译。

---

## 运行与导出

1. 使用 **Godot 4.8-stable**（推荐）或 **Godot 4.7.1** 打开 [NeonDrift/project.godot](NeonDrift/project.godot)。
2. 等待首次资源导入完成后按 `F5` 运行，或在命令行启动：
   ```sh
   godot --path ./NeonDrift
   # 强制重新执行全量着色器/管线预编译：
   godot --path ./NeonDrift --force-precompile
   ```
3. 导出 Windows 独立版本：在 Godot 编辑器中安装对应版本导出模板后，使用 [NeonDrift/export_presets.cfg](NeonDrift/export_presets.cfg) 内置的 `Windows Desktop` 预设导出，或命令行执行：
   ```sh
   godot --headless --path ./NeonDrift --export-release "Windows Desktop" ./Build/Windows/NeonDrift.exe
   ```
   导出后的运行时存档、SPIR-V 着色器缓存与 Vulkan 管线缓存位于系统 Godot 用户数据目录（`user://`）下。
