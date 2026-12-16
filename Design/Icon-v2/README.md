# GridPulse 图标设计稿 · 2026-12-16

Build 5 已采用此设计。[Icon Composer 源文件](../../Resources/AppIcon.icon) 由深蓝渐变底、顶部柔光、三段矢量色环和白色脉冲组成。Xcode 根据 AppIcon.icon 编译主应用图标。原始设计 PNG 和下方预览仅供参考。

![Build 5 安装后的系统图标](Installed-256.png)

## 本机对照

| 尺寸 | Build 4 | 设计稿 | Build 5 安装版 |
|---|---|---|---|
| 256 px | ![旧图标](Current-256.png) | ![设计稿](Proposed-256.png) | ![安装版](Installed-256.png) |
| 64 px | ![旧图标](Current-64.png) | ![设计稿](Proposed-64.png) | ![安装版](Installed-64.png) |
| 32 px | ![旧图标](Current-32.png) | ![设计稿](Proposed-32.png) | ![安装版](Installed-32.png) |
| 16 px | ![旧图标](Current-16.png) | ![设计稿](Proposed-16.png) | ![安装版](Installed-16.png) |

[旧稿](../Icon-v1/Icon.png) 宽 1254 像素，水平中线上的不透明区宽约 1018 像素。旧图标自带圆角、透明留白和高光。macOS 27.2.1 在大尺寸下将其缩入浅灰底板。小尺寸系统预览的外观会有所不同。

新稿 [GridPulse-full-bleed.png](GridPulse-full-bleed.png) 将深蓝底延伸到四角，取消外部透明区。保留三段发电结构环和白色电力脉冲，减弱反光，保持脉冲线和环之间的间隙。参考 [Apple App Icons](https://developer.apple.com/design/human-interface-guidelines/app-icons/)。

对照图来自 NSWorkspace.icon(forFile:)。设计稿用旧版打包脚本在隔离目录测试。Build 5 的对照图取自本机安装版。通过 Icon Composer 的 ictool 另外检查了默认、深色、浅色着色、深色着色、浅色透明和深色透明六种外观，未逐一切换系统设置。参见 [Apple Icon Composer](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer)。

## 生成记录

初稿使用内置 image_gen，输入参考图为 [Icon.png](../Icon-v1/Icon.png)。关闭透明背景。正式分层版按选定稿的轮廓重绘为 SVG。完整提示词如下。

> Use case: logo-brand. Input image 1 is a reference for the GridPulse electricity monitor mark. Redesign the mark for a higher-end new version as a square, full-bleed source artwork. A single centered, perfect power mix ring made of exactly three precise arcs of equal thickness separated by three small but deliberate dark radial cuts: upper mint-green arc, lower-left cyan-teal arc, lower-right luminous ocean-blue arc. A crisp single bold white energy pulse runs horizontally across the inner circle, its center shaped like a sharp slanted lightning zig-zag with one tall positive peak and one deep negative peak, optically balanced and readable at very small sizes. Short horizontal terminals ending inside the ring. Geometric, confident, sophisticated. The ring outer diameter should be about 76% of the square. Give each arc an elegant smooth, very subtle tonal transition. The background is uninterrupted rich deep midnight navy blue, a subtle atmospheric petrol-blue light towards the top center, extending FULL BLEED to all four EDGES and all four CORNERS of the whole image. The frame itself is the flat source artwork, no rounded tile, no pictured app button, no holes in the background, no border, no rim, no inset panel, no outer margins, no grey or white surround, no shadows, no excessive glow, no bevels. No perspective. No labels or typography. Flat polished 2D vector aesthetic for a professional power grid analytics tool. Square 1:1.
