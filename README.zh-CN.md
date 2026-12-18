<p align="center"><a href="README.md">English</a> · <a href="#下载安装">下载安装</a> · <a href="REGIONS.md">查看覆盖地区</a> · <a href="GUIDE.zh-CN.md">详细使用指南</a></p>

![GridWave 全球电力监测，法国发电结构、大不列颠碳强度与法国用电负荷小组件](Docs/GridWave.png)

<p align="center"><strong>家里的电从哪儿来？今天风电多吗？什么时候用电的碳排放更低？</strong><br>
GridWave 把电网公开数据放在 Mac 桌面和菜单栏，点开就能看到各类电源的占比和一天中的变化。</p>

<p align="center">
  <a href="https://github.com/WenyuGao1/GridWave/releases/download/v1.0.0-preview.1/GridWave-1.0.0-macOS-universal.dmg"><img src="Docs/download.svg" width="286" alt="下载 Mac 安装包"></a><br>
  <strong>1.0.0 公开预览版</strong> · macOS 14 及以上 · Apple 芯片与 Intel 通用 · 约 5 MB<br>
  简体中文和英文 · 无需注册 GridWave 账号 · 无订阅<br>
  <a href="#下载安装">首次打开与安全提示</a> · <a href="https://github.com/WenyuGao1/GridWave/releases/download/v1.0.0-preview.1/SHA256SUMS.txt">文件校验值</a>
</p>

## 把多个地区的电网放在桌面上

每个小组件都能单独选择地区、指标和主题。你可以同时看法国的发电结构、德国的用电负荷和巴西的可再生能源占比。看一眼组件下方的时间或年份，就知道数据对应哪个时段。

<p align="center">
  <a href="Docs/desktop-widgets.png"><img src="Docs/desktop-widgets.png" width="860" alt="六个 GridWave 桌面小组件，分别展示大不列颠、德国、法国、中国大陆、美国和巴西的电力数据"></a>
</p>

右键点击桌面，选择「编辑小组件」，搜索 GridWave。添加后，右键点击小组件，选择「编辑 GridWave」即可设置。点击 **↻** 在后台刷新，点击图表打开对应电网。

## 主窗口和菜单栏

**在主窗口里**，点「用电负荷」找到一天中的用电高峰，再按能源类型查看当时有哪些电源在供电。[查看中文版界面](Docs/overview-zh.png)

**在菜单栏里**，把最关心的读数放在时钟旁。点开就能查看趋势和发电结构，也可以切换收藏的地区。

<p align="center">
  <a href="Docs/main-window.png"><img src="Docs/main-window.png" width="58%" alt="GridWave 主窗口，展示大不列颠的发电结构、碳强度和 24 小时用电负荷曲线"></a>
  <a href="Docs/menu-bar.png"><img src="Docs/menu-bar.png" width="40.5%" alt="Mac 菜单栏显示大不列颠用电负荷为 29.9 GW，展开后可查看趋势和切换地区"></a>
</p>

**什么时候充电的碳排放更低？** 看碳强度。这个指标表示每使用一度电对应多少克二氧化碳。在大不列颠，可以参考分时预测安排电动车充电。实际电费还要看自己的电价套餐。

## 为什么有的地区低碳电力占比高，可再生能源占比却低？

核电也计入低碳电力。打开「对比」，最多可以同时选择六个地区，分别观察可再生能源和低碳电力占比。统计口径不同的数据会分组显示。比较之前，先看各行的时间。

![德国、法国和大不列颠的可再生能源占比对比](Docs/compare.png)

## 能看到哪些地区？

| 地区 | 适合查看的内容 |
|---|---|
| 大不列颠 GB | 负荷、发电结构、电网频率、跨境输电、批发电价、碳强度和预测。范围不含北爱尔兰。 |
| 德国 DE、法国 FR 和 FR-RTE | 公共电网发电结构、负荷与部分市场价格。FR-RTE 单独提供法国本土快报。 |
| 巴西和美国 | 巴西互联电网的延迟小时数据。美国用电负荷需要个人 EIA 密钥。 |
| 中国及全球历史数据 | 搜索 CN-M 看中国大陆月度统计，CN-Y 看年度变化。可离线查看 88 个经济体的月度记录和 209 个经济体的年度记录，含历史经济体。 |

**209 是年度归档的覆盖数。** 在线监测只覆盖部分地区，各电网更新节奏不同。地图把在线电网、月度和年度统计分层显示。数据源尚未发布下一期时，手动刷新后数值也可能不变。断网时会保留旧数据及原始时间。

[全部 372 个条目](REGIONS.md) · [数据来源与授权](DATA_SOURCES.md) · [指标计算方法](METHODOLOGY.md)

## 下载安装

1. [点击下载 Mac 安装包](https://github.com/WenyuGao1/GridWave/releases/download/v1.0.0-preview.1/GridWave-1.0.0-macOS-universal.dmg)，无需安装 Xcode 或 Python。
2. 双击打开 DMG，把左侧的 **GridWave** 拖到右侧的 **Applications（应用程序）** 文件夹，然后推出磁盘映像。
3. 从「应用程序」打开 GridWave，在「国家与地区」搜索电网，点击星标收藏。

> [!IMPORTANT]
> 公开预览版使用临时签名，**尚无 Apple Developer ID 分发签名，也未通过 Apple 公证**。首次打开可能被 macOS 拦截。请先阅读 [Apple 官方说明](https://support.apple.com/zh-cn/102445)。仅在确认下载可信时，才在「系统设置 → 隐私与安全性」中为 GridWave 选择「仍要打开」。如果提示存在恶意软件或文件已损坏，请停止安装。受管理的 Mac 可能限制安装。

公开版主应用与小组件各自保存缓存和偏好，因此更新时间可能不同，小组件语言可能跟随系统。小组件是否可用取决于 macOS。本版已在一台 Apple 芯片 Mac 上启动并联网验证，尚未在 Intel 或第二台 Mac 上实测。

## 隐私与反馈

无广告和使用追踪。应用直接连接数据提供方，地图使用 Apple MapKit，可选密钥保存在 macOS 钥匙串。请勿在反馈中附上密钥。

[使用指南](GUIDE.zh-CN.md) · [从源码构建](BUILD.md) · [反馈问题](https://github.com/WenyuGao1/GridWave/issues/new)

图中为应用及小组件的历史示例。Contains BMRS data © Elexon Limited copyright and database right 2026. Supported by National Energy SO Open Data. 其他数据来自 Energy-Charts.info、Bundesnetzagentur / SMARD.de、NESO Carbon Intensity 等。[完整署名](DATA_SOURCES.md)
