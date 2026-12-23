# PowerSankey Widgets

**原作 [PowerSankey](https://github.com/luyexuan0319/PowerSankey) · 原作者 [@luyexuan0319](https://github.com/luyexuan0319)**

一款非官方的 macOS 桌面小组件。把电池与电源画成树枝的起点，沿着主干就能看清芯片、屏幕和其他部件分别用了多少瓦。右键编辑小组件，可切换到功率条，直接比较各项用电。

An independent WidgetKit companion for [PowerSankey by @luyexuan0319](https://github.com/luyexuan0319/PowerSankey). See [English setup](#english-setup) below.

**[下载 v1.1.1 安装包（DMG）](https://github.com/Rhodri-Miao/PowerSankey-Widgets/releases/download/v1.1.1/PowerSankey-Widgets-1.1.1-arm64.dmg)** · Apple 芯片 Mac · macOS 15 或更新版本 · 无需编译

1. 打开 DMG，将左侧的 **PowerSankey Widgets.app** 拖到右侧的「应用程序」。升级前请先退出旧版配套应用。
2. 推出磁盘映像，在「应用程序」里打开刚复制的应用。首次手动启动会显示功率详情。
3. 在桌面右键选「编辑小组件」，搜索 **PowerSankey Live**，只添加一个「实时功率流」。点按可以连接，右键可以编辑。
4. 想在重启后自动恢复，勾选详情页的 **「登录时启动」**。若系统要求批准，请在「系统设置 → 通用 → 登录项与扩展」中确认。

此版本使用本地临时签名，未使用 Developer ID，未经过 Apple 公证。macOS 可能阻止首次启动。请先核对[发布页](https://github.com/Rhodri-Miao/PowerSankey-Widgets/releases/tag/v1.1.1)上的 SHA-256，仅在信任来源时参照 [Apple 的说明](https://support.apple.com/zh-cn/102445)处理。无需更改全局安全设置。

![联合供电示例。电源 15 W 与电池 6.5 W 汇成 21.5 W，分别用树枝和功率条显示](docs/styles.png)

## 两秒更新与登录自启

**桌面只放一个「实时功率流」。** macOS 管理玻璃背景、位置、尺寸和右键编辑。PowerSankey Live 在后台运行时，默认每 2 秒采样，在这个格位上绘制透明图表。打开「登录时启动」后，下次登录会等待桌面就绪，自动尝试恢复连接。

图表由配套应用绘制，WidgetKit 仍按系统预算刷新。高负载或节电状态可能延长采样间隔。详见[联动原理与使用限制](docs/linked.md)。

## 它能显示什么

- **无叶树枝**　电池和电源一起供电时，两路汇入主干。充电时，电池转到右侧。支路粗细随功率占比变化，末端收细。只有对齐右侧读数的枝梢表示用电项目。
- **系统外观**　小、中、大三种 WidgetKit 尺寸，使用系统字体和 SF Symbols。玻璃背景由 macOS 根据桌面外观与辅助功能设置渲染。枝条高光为静态效果。
- **右键编辑**　可切换功率条、显示电量、分项读数及采样时间。大号另有芯片分项。
- **查看详情**　连接后点按图表可打开详情。时钟警示表示读数已旧，隐藏时间后，警示会出现在瓦数旁。

<details>
<summary>查看三种尺寸与浅色外观</summary>

![小、中、大三种尺寸的浅色示例](docs/sizes.png)

上图使用固定示例数据。实际透明度会随桌面环境变化。

</details>

## 安装版与源码版

DMG 包含已编译的应用和 WidgetKit 扩展，不需要 Xcode、Python、菜单栏原程序或任何编译步骤。使用本项目的[独立采样实现](Telemetry/Local.m)，通过 IOKit、SMC 和 IOReport 读取当前机型可用的传感器。AppleCLPC 通道数据来自 [macmon](https://github.com/vladkens/macmon)，许可和署名见[第三方声明](THIRD-PARTY-NOTICES.txt)。安装版没有打包上游 PowerSankey 的任何代码、二进制或图标。

读数可随硬件、采样窗口和系统版本变化。安装版目前不单列 USB 和无线功耗，未能独立测量的消耗计入「其他」。各分项之和临时超过整机功率时会略去差额。联动版依赖系统提供的窗口信息，布局变化后可能需要点按重连。

卸载时在详情里关闭登录自启并退出应用，移除小组件，再将配套应用移到废纸篓。

### 供开发者使用

自行构建需要 Apple 芯片 Mac、macOS 15 或更新版本、Swift 6、macOS 15 或更新的 SDK 和 Python 3。可使用 Xcode 命令行工具。当前界面使用简体中文。

```sh
git clone https://github.com/Rhodri-Miao/PowerSankey-Widgets.git
cd PowerSankey-Widgets
./build.sh
./install.sh
```

- `./build.sh` 使用与 DMG 相同的独立采样实现，可离线构建。`./package.sh` 会重新构建该版本，并在隔离的 Python 环境中安装制作 Finder 布局所需的 `ds-store` 和 `mac-alias`，最后在 `dist/` 生成 DMG。
- `./test.sh` 离线检查外观、供电计算、配置和重连逻辑。构建后运行 `./test-live.sh` 可检查真实采样、暂停和恢复。`./preview.sh` 生成示例图。
- 可选的 `./build.sh --fetch` 保留 v1.1.0 的上游采样路径。构建脚本从[原作者 @luyexuan0319 的 v1.0.1 发布页](https://github.com/luyexuan0319/PowerSankey/releases/tag/v1.0.1)下载并校验源码附件。也可用本地 `PowerSankey-1.0.1-Source.zip` 的路径代替 `--fetch`。此选项仅供自行构建。
- 需要多个组件时，运行 `./build.sh --fetch --classic` 构建传统 WidgetKit 模式。桌面刷新按系统时间线调度。各模式共用一个公开应用标识和安装位置，执行 `./install.sh` 会备份并替换匹配的旧应用。

## 数据说明

读数取决于机型和系统可见的传感器。`≈` 表示推算，`≥` 表示部分测量，`—` 表示暂无数据。「其他」是未单独测量的差额。「其余」是空间不足时合并的项目。整机功率不含给电池充电的功率。各传感器采样时刻可能不同。

应用只读功率数据，不控制充电，不上传读数。联动版在本机保存显示设置和组件位置，使用系统窗口信息定位，不采集屏幕像素。联动通知只含尺寸和显示选项。传统模式通过本地分布式通知在应用和扩展间传递读数。同一用户会话内的其他进程可能观察或干扰这些通知。传感器、窗口定位和本地签名扩展的兼容性可能随系统升级变化。

## 修改外观

| 文件 | 用途 |
| --- | --- |
| [BranchTree.swift](Source/BranchTree.swift) | 主干、枝梢、分叉位置和各路功率的线宽 |
| [BranchInk.swift](Source/BranchInk.swift) | 圆滑接合、抗锯齿及单色高光 |
| [Diagram.swift](Source/Diagram.swift) | 供电来源、分项对齐和功率条 |
| [Face.swift](Source/Face.swift) | 三种尺寸的排版和系统字体 |
| [Configuration.swift](Source/Configuration.swift) | 编辑选项。变更时同步 [metadata.py](scripts/metadata.py) |

## English setup

[Download the Apple silicon DMG](https://github.com/Rhodri-Miao/PowerSankey-Widgets/releases/download/v1.1.1/PowerSankey-Widgets-1.1.1-arm64.dmg) for macOS 15 or later. Drag the app to Applications, eject the disk image and open the installed app. No build tools are required. This ad hoc signed build has no Developer ID or Apple notarization. Check the release digest and review [Apple’s guidance](https://support.apple.com/102445) if macOS blocks the initial launch.

Add **one** PowerSankey Live widget and click to connect. Enable **登录时启动** (Launch at Login) in the details window to reconnect automatically. The companion draws a transparent chart over the editable native tile. It targets a two-second interval, which can vary with system load.

The DMG uses the independent sampler in `Telemetry/` with MIT-licensed macmon channel data. It does not include PowerSankey code. USB and wireless are not listed separately. Developers can run `./build.sh` for the same backend or `./build.sh --fetch` to build locally with the [original author's source archive](https://github.com/luyexuan0319/PowerSankey/releases/tag/v1.0.1).

## 致谢与许可

原程序和可选的上游采样方案来自 [@luyexuan0319 的 PowerSankey](https://github.com/luyexuan0319/PowerSankey)。感谢 [@vladkens 的 macmon](https://github.com/vladkens/macmon) 提供原版使用的通道资料。

小组件由 [@Rhodri-Miao](https://github.com/Rhodri-Miao) 独立维护。本仓库的原创代码采用 [MIT](LICENSE) 许可。上游源码、图标及含上游代码的本机构建产物不在此授权范围内。详见 [来源与致谢](CREDITS.md)。
