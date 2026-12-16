# GridWave · Global Electricity Monitor

The world's electricity, on your desktop.

原生 macOS 14+ 电网监测工具。采用 Swift、SwiftUI、WidgetKit、App Intents、AppKit、Swift Charts 和 MapKit。无需解释器、第三方服务端或付费账户。正式运行不会读取 Tests 下的数据。

> 本文主要记录开发签名版。公开预览版请先看[安装说明](README.zh-CN.md)，无需运行本地开发脚本。

## 使用

1. 从 ~/Applications/GridWave.app 或桌面同名 Finder 替身启动。首次默认 Great Britain，另收藏 Germany 和 France。点击侧边栏或右上方区域选择器切换。英国 GB 指大不列颠。FR 为公共电网，FR-RTE 为法国本土较高时效的独立快报。
2. 右键桌面空白处，选「编辑小组件」，搜索 GridWave，拖入中号组件三次。右键每个组件，选「编辑 GridWave」，把 Grid region 分别设成 GB、DE、FR，Widget type 保持 Energy Mix。原生配置按实例保存。[Apple 桌面小组件说明](https://support.apple.com/en-gb/guide/mac-help/mchl52be5da5/mac)
3. 同一个可配置组件还提供 Grid Demand、Renewable Energy、Low Carbon Energy、Carbon Intensity、Electricity Price、Grid Comparison 和 Grid Overview。小、中、大、特大各有布局。多区域对比使用 Compare with，最多六区，小号和中号只显示前三、四项。部分指标依赖所在地区。图表和统计小项会随尺寸隐藏。
4. 点击顶部菜单栏读数或在应用前台按 ⇧⌘M。可点击收藏代码快速切换监测区域，或在区域选择器输入完整代码或唯一匹配的名称并按回车。⌘W 关窗口，⌘Q 退出，⌘R 刷新，⌘F 搜索，⌘, 设置。登录启动默认关闭。
5. 点击指标切换趋势，选择 By fuel 查看堆叠图，点击图例隐藏分类，鼠标悬停查看时间和数值。地图的 Grids、Monthly、Annual 分层独立。价格为批发价。对比不会在不同币种、统计期及口径之间统一排名。
6. 地区选择器可用中文、英文和代码搜索。在线数据、区域预测、月度与年度归档分开。以中国为例，CN-M 与 CN-Y 使用电量单位。地图未选区域不会触发整批联网。
7. 在「设置 → 小组件」点「检查小组件」，即可读取 WidgetKit 返回的实例总数、尺寸及可用的区域、类型和主题。包含通知中心的实例。数量为 0 表示系统尚未报告已配置的 GridWave 小组件。可查看中号布局的测试渲染图 [GB](Verification/medium-GB.png)、[DE](Verification/medium-DE.png)、[FR](Verification/medium-FR.png)。

### 在小组件里刷新

点击[小组件右上角的 ↻](Verification/refresh-GB.png)，即可在后台刷新这个组件的数据，无需打开主应用。点击标题或下方数据区域仍会打开对应电网。单区域组件使用已选时间范围，对比组件按原有的 24 小时范围刷新各个已选区域。网络不可用时保留已有数据及其原始时间。数据源尚未发布新一期时，刷新后读数和时间可能不变。历史归档只重新读取本地数据。

刷新动作完成后，[WidgetKit 会重新加载小组件时间线](https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities)。自动刷新计划保持不变。

### 单独调整小组件主题

右键点要更改的组件，选择「编辑 GridWave → 主题」（Edit GridWave → Theme），选择跟随系统（Follow System）、浅色（Light）、深色（Dark）或深海蓝（Deep Ocean Blue），点「完成」。每个实例独立保存，即使两个组件监测同一个电网也可以采用不同主题。默认跟随系统。主窗口和菜单栏仍使用应用的外观设置。

完整配色适用于显示背景的全彩模式。如果 macOS 强制单色、着色或移除背景，小组件会暂时使用系统配色。恢复全彩后继续使用已选主题。参见 [Apple 的小组件外观说明](https://developer.apple.com/documentation/widgetkit/preparing-widgets-for-additional-contexts-and-appearances)。

以下是同一组法国发电数据的中号组件测试预览，分别为[跟随系统（系统为浅色）](Verification/Themes/mix-system-304x134.png)、[浅色](Verification/Themes/mix-light-304x134.png)、[深色](Verification/Themes/mix-dark-304x134.png)和[深海蓝](Verification/Themes/mix-deepOcean-304x134.png)。

## 数据与隐私

- [区域及各样本时间](REGIONS.md) · [来源、许可及署名](DATA_SOURCES.md) · [计算方法和对照](METHODOLOGY.md) · [构建与测试](BUILD.md)
- 主程序默认每 5 分钟检查过期情况。普通欧洲缓存 15 分钟，GB 半小时数据缓存 20 分钟，EIA 45 分钟，ONS 12 小时。菜单栏选 GB 频率时单独检查。组件请求更新间隔一般为 20 分钟，系统实际调度可能更晚。旧数据会保留原时间。
- 无广告、遥测、用户账户或自建代理。在线请求直达数据提供方。地图使用 Apple 服务。个人密钥使用 Keychain。仅 EIA 在线条目需要个人密钥，ENTSO-E 目前只验证连接。不要在 Git、参数或日志中保存私人凭据。
- Contains BMRS data © Elexon Limited copyright and database right 2026. Supported by National Energy SO Open Data. Energy-Charts.info, Bundesnetzagentur / SMARD.de, NESO Carbon Intensity, Ember, RTE, ONS Brasil and U.S. EIA are credited in the app and accompanying data notes.

## 本地开发

从 1.0.0 (9) 起，GridPulse 更名为 GridWave。安装脚本会识别旧版并备份应用和桌面替身。为兼容原有偏好、钥匙串、缓存及已放置的小组件，应用与扩展保留原 Bundle ID、App Group、Swift 模块名和 WidgetKit 类型标识。旧版 gridpulse:// 链接继续有效。

直接打开 GridWave.xcodeproj，选择 GridWave scheme 和 My Mac。当前工程使用已有 Apple Development 签名，团队 MFT37D6L3R。App Group 采用 macOS 团队前缀规则。更换团队时需要同步修改工程、共享容器标识及安装校验。[Apple App Groups](https://developer.apple.com/documentation/xcode/accessing-app-group-containers)

```sh
Scripts/build.sh Debug
Scripts/build.sh Debug test
Scripts/build.sh Release
Scripts/install.sh --built
```

重新安装前先退出 GridWave。省略 --built 可自动构建 Release。安装脚本校验包标识、扩展、签名和团队。已有安装版移入 .build/Backup-时间，偏好与数据容器保留。不会覆盖无关桌面文件。已提交工程和归档无需运行 Python 脚本。Scripts/project.py 仅供维护者增删文件时重建工程。

用 Icon Composer 打开 [AppIcon.icon](Resources/AppIcon.icon) 编辑分层图标。Xcode 构建时将它编译为应用图标资源。运行 Scripts/icon.sh 可在 .build/IconStudy/composer 导出六种外观预览。详见[图标设计与本机对照](Design/Icon-v2/README.md)。

## 代码结构

- Shared 负责区域、数据口径、适配器、凭据、原子缓存、限流和共用图形。
- App 负责窗口、地图、设置与独立 NSStatusItem。
- Widget 负责独立配置、Timeline、缓存和四种尺寸。URL 格式为 gridwave://grid/DE。
- Tests 使用经筛选的真实样本，加上零值、缺失、负价等边界测试。单元测试无网络依赖。图形回归测试会在 .build 输出四种尺寸及英、德、法三个中号实例的 PNG。
- 维护者可以编译 Scripts/Probe.swift 和 Shared 下的 Model、Cache、Europe、Sources，传入 -DPROBE，并把 Resources/Catalog.json 复制到可执行文件旁进行联网验证。运行时依次传入 GB DE FR 等代码。探针使用项目内独立缓存。
