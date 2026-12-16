<p align="center">
  <a href="README.zh-CN.md">简体中文</a> · <a href="#installation">Installation</a> · <a href="REGIONS.md">Find your grid</a> · <a href="https://github.com/WenyuGao1/GridWave/releases/tag/v1.0.0-preview.1">Release notes</a>
</p>

![GridWave · Global Electricity Monitor for macOS. Desktop widgets for the French generation mix, British carbon intensity and French demand.](Docs/GridWave.png)

<p align="center"><strong>Where does your electricity come from?</strong><br>
Follow the mix of wind, solar, gas and other sources on your Mac.<br>
Check demand, carbon intensity and wholesale prices as the day unfolds.</p>

<p align="center">
  <a href="https://github.com/WenyuGao1/GridWave/releases/download/v1.0.0-preview.1/GridWave-1.0.0-macOS-universal.dmg"><img src="Docs/download.svg" width="286" alt="Download GridWave for Mac (.dmg)"></a><br>
  <strong>1.0.0 public preview</strong> · macOS 14+ · Apple silicon and Intel · About 5 MB<br>
  English and 简体中文 · No GridWave account · No subscription<br>
  <a href="#installation">First launch and Apple security checks</a> · <a href="https://github.com/WenyuGao1/GridWave/releases/download/v1.0.0-preview.1/SHA256SUMS.txt">SHA-256</a>
</p>

## Read the grid in a minute

**What changed since breakfast?** Select a region, then click **Demand** to see when electricity use peaked. Switch to **By fuel** to see which sources supplied power through the day. The time next to each reading tells you how recent it is.

**When is electricity cleaner?** Look at carbon intensity, measured in grams of CO₂ per kilowatt-hour. In Great Britain, the forecast can help you choose a lower-carbon time for a flexible task such as charging a car. Your own electricity tariff determines what you pay.

<p align="center"><a href="Docs/overview.png"><img src="Docs/overview.png" width="830" alt="Great Britain dashboard with demand, generation by fuel, carbon intensity, net imports and a 24-hour demand curve"></a></p>

## On your desktop and in the menu bar

<table>
<tr>
<td width="55%" valign="top">

### Desktop widgets

Right-click the desktop, choose **Edit Widgets**, then search for **GridWave**. Right-click a widget and choose **Edit GridWave** to select its region, metric and theme.

Set up a row of grids or watch several metrics for one region. Each widget has its own theme and refresh button. Click **↻** to refresh in the background or click the chart to open the grid.

<img src="Verification/medium-DE.png" width="100%" alt="Germany generation by fuel, light theme">
<img src="Verification/Themes/mix-deepOcean-304x134.png" width="100%" alt="France generation by fuel, deep ocean blue theme">

</td>
<td width="45%" valign="top">

### Menu bar

Keep one reading beside your clock. Click it to see the trend and switch between pinned grids.

<img src="Docs/menu.png" width="100%" alt="GridWave menu with quick switches for Britain, Germany and France">

</td>
</tr>
</table>

## Compare places without losing context

Why can two countries have similar low-carbon shares but very different renewable shares? Nuclear generation counts towards one of those figures. Use **Compare** to explore up to six regions. GridWave separates incompatible measures and shows the time for each reading.

![Comparison of renewable shares, grouping Germany and France separately from the British transmission grid](Docs/compare.png)

## Which regions can I follow?

| Try this | What you can explore |
|---|---|
| **Great Britain** · GB | Demand, generation, frequency, imports, wholesale prices and carbon intensity. The GB grid excludes Northern Ireland. |
| **Germany and France** · DE, FR, FR-RTE | Public generation, load and selected market prices. FR-RTE offers a separate view of mainland France. |
| **Brazil and the US** | Delayed hourly data from Brazil’s interconnected grid. US demand requires a personal EIA API key. |
| **China and the world** · CN-M, CN-Y | Offline monthly records for **88** economies and annual records for **209**, including historical economies. |

The map has separate grid, monthly and annual layers. **209 is the size of the annual archive.** Online coverage is narrower. Updates depend on the operator and the metric. Forecasts and delayed readings are labelled. Market prices describe wholesale trading. Household tariffs can differ.

[Browse all 372 entries](REGIONS.md) · [Data providers and licences](DATA_SOURCES.md) · [How the numbers are calculated](METHODOLOGY.md)

## Installation

1. [Download the Mac disk image](https://github.com/WenyuGao1/GridWave/releases/download/v1.0.0-preview.1/GridWave-1.0.0-macOS-universal.dmg). The same file works on Apple silicon and Intel.
2. Open the DMG and drag **GridWave** onto **Applications**. Eject the disk image.
3. Open **GridWave** from Applications. Choose **Countries & Regions** to find your grid, then click the star to pin it.

> [!IMPORTANT]
> This preview is ad-hoc signed and has **no Apple Developer ID signature or notarization**. macOS may block it on first launch. Review [Apple’s guidance](https://support.apple.com/en-us/102445). Only if you trust this download, use **System Settings → Privacy & Security → Open Anyway** for GridWave if offered. Stop if macOS reports malware or a damaged app. Managed Macs may restrict installation.

The preview keeps app and widget caches and preferences separate. A widget may use your Mac’s language and refresh at a different time. Widget availability depends on macOS. The public build was launched on an Apple silicon Mac. Intel and a second Mac have not been tested.

<details>
<summary>Why did the number stay the same after a refresh?</summary>

A refresh requests available data. A provider may still be reporting the same interval. If a connection fails, the previous reading keeps its timestamp. macOS schedules automatic widget updates. The offline archive changes with the bundled data.

</details>

<details>
<summary>Privacy, sources and building from source</summary>

GridWave has no analytics or advertising. Requests go directly to data providers. Maps use Apple MapKit. Optional API keys are stored in macOS Keychain.

[Build the preview](BUILD.md) · [Report a problem](https://github.com/WenyuGao1/GridWave/issues/new) · [Detailed guide in Chinese](GUIDE.zh-CN.md)

</details>

The illustrations use dated data from the app and its widget previews. Contains BMRS data © Elexon Limited copyright and database right 2026. Supported by National Energy SO Open Data. Other data include Energy-Charts.info, Bundesnetzagentur / SMARD.de and NESO Carbon Intensity. [Full credits](DATA_SOURCES.md)
