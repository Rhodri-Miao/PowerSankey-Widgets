# PowerSankey Widgets

**原作 [PowerSankey](https://github.com/luyexuan0319/PowerSankey) · 原作者 [@luyexuan0319](https://github.com/luyexuan0319)**

一款非官方的 macOS 桌面小组件。把电池与电源画成树枝的起点，沿着主干就能看清芯片、屏幕和其他部件分别用了多少瓦。右键编辑小组件，可切换到功率条，直接比较各项用电。

An independent WidgetKit companion for [PowerSankey by @luyexuan0319](https://github.com/luyexuan0319/PowerSankey). See [English setup](#english-setup) below.

![联合供电示例。电源 15 W 与电池 6.5 W 汇成 21.5 W，分别用树枝和功率条显示](docs/styles.png)

## 它能显示什么

- **无叶树枝**　电池和电源一起供电时，两路汇入主干。充电时，电池转到右侧。支路粗细随功率占比变化，末端收细。只有对齐右侧读数的枝梢表示用电项目。
- **系统外观**　小、中、大三种 WidgetKit 尺寸，使用系统字体和 SF Symbols。玻璃背景由 macOS 根据桌面外观与辅助功能设置渲染。枝条高光为静态效果。
- **独立配置**　右键编辑每个实例，可切换功率条、显示电量、分项读数及采样时间。大号另有芯片分项。
- **查看实时读数**　点按小组件打开详情窗口，每两秒采样一次。桌面约每 15 分钟申请刷新，实际更新时间由系统决定。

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

### 只看样式

以下两条命令只使用仓库中的示例数据，可以离线运行。预览图输出到 `build/`。

```sh
./preview.sh
./test.sh
```

### 获取实时读数

本仓库单独提供美化层和 WidgetKit 配套工程。构建实时读数版时，需要从 [@luyexuan0319 的 v1.0.1 发布页](https://github.com/luyexuan0319/PowerSankey/releases/tag/v1.0.1) 获取采样代码。`--fetch` 会下载该页的源码附件，核对 SHA-256，并在 `build/vendor/` 下提取需要的文件。

```sh
./build.sh --fetch
./install.sh
```

若已手动下载发布页中的 `PowerSankey-1.0.1-Source.zip`，可用 `./build.sh "$HOME/Downloads/PowerSankey-1.0.1-Source.zip"` 代替第一条命令。请选择作者上传的附件，GitHub 自动生成的 Source code 快照不含采样源码。

安装脚本将本机临时签名的 `PowerSankey Widgets.app` 放入 `/Applications` 并在后台打开。需要对该目录有写权限。安装包未经 Apple 公证。原版菜单栏应用可继续独立运行。

1. 在桌面空白处右键选择「编辑小组件」，搜索 **PowerSankey Widgets**。
2. 选择「功率流」和所需尺寸，添加到桌面。右键已添加的小组件即可编辑。
3. 如果只有总功率，点按小组件打开配套应用，选择「更新小组件」。登录启动默认关闭。
4. 如需卸载，先移除桌面小组件。在详情窗口关闭登录启动，退出后将配套应用移到废纸篓。

## 数据说明

读数取决于机型和系统可见的传感器。`≈` 表示推算，`≥` 表示部分测量，`—` 表示暂无数据。「其他」是未单独测量的差额。「其余」是空间不足时合并的项目。整机功率不含给电池充电的功率。各传感器采样时刻可能不同。

应用只读功率数据，不控制充电。配套应用通过本机用户会话内的分布式通知与沙盒小组件交换数值，不上传功率读数。当前会话中的其他进程可能观察或干扰这些通知。构建时使用的上游传感器接口以及本地签名扩展的兼容性可能随系统升级变化。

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

For live readings, `./build.sh --fetch` downloads and verifies the [original author's source archive](https://github.com/luyexuan0319/PowerSankey/releases/tag/v1.0.1) locally. Alternatively pass the path to `PowerSankey-1.0.1-Source.zip` instead of `--fetch`. Run `./install.sh` to install the locally signed, unnotarized companion in `/Applications`. Choose **Edit Widgets** on the desktop and search for **PowerSankey Widgets**. Click the widget for live readings. Desktop refresh is scheduled by macOS.

## 致谢与许可

原程序和采样方案来自 [@luyexuan0319 的 PowerSankey](https://github.com/luyexuan0319/PowerSankey)。感谢 [@vladkens 的 macmon](https://github.com/vladkens/macmon) 提供原版使用的通道资料。

小组件由 [@Rhodri-Miao](https://github.com/Rhodri-Miao) 独立维护。本仓库的原创代码采用 [MIT](LICENSE) 许可。上游源码、图标及含上游代码的本机构建产物不在此授权范围内。详见 [来源与致谢](CREDITS.md)。
