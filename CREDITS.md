# 项目来源与致谢

## PowerSankey

[**@luyexuan0319**](https://github.com/luyexuan0319) 是 [PowerSankey](https://github.com/luyexuan0319/PowerSankey) 的原作者。原版菜单栏应用的功率流向设计及其功率采样与计算是本项目的基础。感谢作者公开源代码包，方便学习和本地构建。

- [官方发布页 · v1.0.1](https://github.com/luyexuan0319/PowerSankey/releases/tag/v1.0.1)
- 源码附件为 `PowerSankey-1.0.1-Source.zip`。构建脚本按发布页上的 SHA-256 校验文件。
- 仅在开发者选择 `./build.sh --fetch` 时，构建脚本才会读取原版的 Sampler、PowerFlow、TelemetryMath 和 Localization 源文件。它们只保存在本机构建目录，仓库未收录这些文件、原版图标或编译后的应用。

公开 DMG 和默认的 `./build.sh` 使用独立实现的采样模块，不含上述源码、原版应用、图标或从上游代码编译出的目标文件。本项目由第三方独立维护。

## macmon

安装版的 AppleCLPC 通道数据、IOReport 通道结构和 SMC 数据结构参考 [@vladkens 的 macmon](https://github.com/vladkens/macmon/tree/ee660bb486d97f2b7a7a304a827223ebbc4a0227)。应用及其扩展均包含 [macmon 的 MIT 版权与许可声明](THIRD-PARTY-NOTICES.txt)。使用 `--fetch` 的可选构建保留 PowerSankey 附带的第三方声明。

## PowerSankey Widgets

[**@Rhodri-Miao**](https://github.com/Rhodri-Miao) 维护这款非官方 macOS 小组件。无叶树枝、单色高光、功率条、原生小组件布局、编辑选项、两秒采样调度、透明图表联动、登录重连和构建工具由本项目提供。

[MIT 许可证](LICENSE) 适用于本仓库的原创代码。PowerSankey 的名称、图标、原程序和外部源码包的权利归各自权利人所有。本仓库不为上游文件或包含上游代码的本地构建产物授予额外的再分发许可。

---

Original PowerSankey author — [@luyexuan0319](https://github.com/luyexuan0319). The DMG uses an independent sampler and MIT-licensed macmon data. Only the optional `--fetch` build obtains sensor and power calculation sources from the [upstream release](https://github.com/luyexuan0319/PowerSankey/releases/tag/v1.0.1). This independent WidgetKit project distributes its own code under MIT. Upstream materials retain their respective terms.
