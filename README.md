# PowerSankey Widgets

**原作 [PowerSankey](https://github.com/luyexuan0319/PowerSankey) · 原作者 [@luyexuan0319](https://github.com/luyexuan0319)**

一款非官方的 macOS 桌面小组件。把电池与电源画成树枝的起点，沿着主干就能看清芯片、屏幕和其他部件分别用了多少瓦。右键编辑小组件，可切换到功率条，直接比较各项用电。

An independent WidgetKit companion for [PowerSankey by @luyexuan0319](https://github.com/luyexuan0319/PowerSankey). See [English setup](#english-setup) below.

![联合供电示例。电源 15 W 与电池 6.5 W 汇成 21.5 W，分别用树枝和功率条显示](docs/styles.png)

## v1.1.0 · 两秒更新与登录自启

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

## 本机使用

需要 Apple 芯片 Mac、macOS 15 或更新版本、Swift 6、macOS 15 或更新的 SDK 和 Python 3。可使用 Xcode 命令行工具。当前界面使用简体中文。

```sh
git clone https://github.com/Rhodri-Miao/PowerSankey-Widgets.git
cd PowerSankey-Widgets
```

### 安装或升级联动版

```sh
./build.sh --fetch
./install.sh
```

`--fetch` 会从[原作者 @luyexuan0319 的 v1.0.1 发布页](https://github.com/luyexuan0319/PowerSankey/releases/tag/v1.0.1)下载源码附件，核对 SHA-256，将采样依赖提取到 `build/vendor/`。若已手动下载，可用 `./build.sh "$HOME/Downloads/PowerSankey-1.0.1-Source.zip"` 构建。请选择作者上传的附件，GitHub 自动生成的上游 Source code 快照不含采样源码。

安装脚本将本地签名的配套应用放到 `/Applications/PowerSankey Widgets.app`，在后台启动并注册扩展。需要对该目录有写权限。应用未经 Apple 公证。原版 PowerSankey 菜单栏程序可继续独立运行。

1. 在桌面右键选择「编辑小组件」，搜索 **PowerSankey Live**，添加一个「实时功率流」。从 v1.0.0 升级时沿用原组件标识，桌面已有「功率流」可先保留一个，等待系统更新。
2. 若尚未显示图表，点按组件一次完成连接。右键选择「编辑小组件」可修改样式。
3. 连接后点按图表，在详情里开启 **「登录时启动」**。首次安装默认关闭。若 macOS 提示需要批准，请在「系统设置 → 通用 → 登录项与扩展」中允许。关闭详情窗口后，桌面图表继续运行。
4. 再次登录时，程序会尝试找回上一次连接的组件。显示器布局改变或系统无法确认位置时，请点按组件重新连接。
5. 如需卸载，在详情里关闭自启并退出应用，移除桌面小组件，再把配套应用移到废纸篓。

### 其他用法

- **传统 WidgetKit 模式**　若希望使用多个功率组件，可运行 `./build.sh --fetch --classic`，然后运行 `./install.sh`。桌面按系统时间线更新，点按时间可请求刷新，详情页每 2 秒采样。两种模式共用同一安装位置，切换模式会替换当前版本。升级时，安装脚本将匹配的旧应用备份到 `build/archive.*/previous.bundlebackup`。
- **离线预览和测试**　运行 `./preview.sh` 生成示例图，运行 `./test.sh` 检查布局、配置与自动重连逻辑。构建后可另外运行 `./test-live.sh`，使用真实传感器检查采样、暂停及恢复。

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

On an Apple silicon Mac with macOS 15+, Swift 6, the macOS 15+ SDK and Python 3, clone this repository and run `./preview.sh` or `./test.sh` for offline previews and tests. The UI is in Simplified Chinese.

Run `./build.sh --fetch` to download and verify the [original author’s source archive](https://github.com/luyexuan0319/PowerSankey/releases/tag/v1.0.1), then `./install.sh` to install the locally signed, unnotarized companion in `/Applications`. Add **one** PowerSankey Live desktop widget. Click to pair if needed. Click the connected chart to enable **登录时启动** (Launch at Login). The companion tries to reconnect when the desktop is ready.

The companion draws a transparent, click-through chart on the native tile at a target sampling interval of two seconds. WidgetKit still controls the background, editing and timeline. Heavy load can delay updates. For multiple widgets with system-scheduled updates, build with `./build.sh --fetch --classic` and run the same installer.

## 致谢与许可

原程序和采样方案来自 [@luyexuan0319 的 PowerSankey](https://github.com/luyexuan0319/PowerSankey)。感谢 [@vladkens 的 macmon](https://github.com/vladkens/macmon) 提供原版使用的通道资料。

小组件由 [@Rhodri-Miao](https://github.com/Rhodri-Miao) 独立维护。本仓库的原创代码采用 [MIT](LICENSE) 许可。上游源码、图标及含上游代码的本机构建产物不在此授权范围内。详见 [来源与致谢](CREDITS.md)。
