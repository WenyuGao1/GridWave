# 数据来源与署名

2026-12-15 在本机检查公开文档并直接请求服务。下表中的时间是采样观察，不保证可用性。所有开放数据均由 GridWave 转换单位、筛选时间或合并分类。上游保留各自权利。CC BY 4.0 允许带署名的商业再利用，须注明修改并保留许可证链接。没有给开放数据施加额外许可条件。[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

## 已接入

| 服务及文档 | 地址、指标、范围与样本时效 | 授权、署名及请求约束 |
|---|---|---|
| [Fraunhofer ISE Energy-Charts](https://api.energy-charts.info/) | [OpenAPI](https://api.energy-charts.info/openapi.json) 的 /public_power 返回公共电网净发电、负荷与储能，/cbpf 为跨区物理流量，/public_power_forecast 为 DE、FR 日前负荷。34 个国家级序列，15、30 或 60 分钟。采样中延迟约 1.5 小时到 1 天，详见 [分区表](REGIONS.md)。 | Energy-Charts.info，CC BY 4.0。每个 IP 每端点默认 2 次/分钟，突发 4 次，实际可能更低，429 遵守 Retry-After。高频商业访问需另洽。|
| [Bundesnetzagentur · SMARD.de](https://www.smard.de/) | [日前价格](https://api.energy-charts.info/price?bzn=DE-LU) EUR/MWh，样本 15 分钟，按已公布的交割期选取。AT、BE、CH、CZ、DE-LU、DK1、DK2、FR、HU、IT-North、NL、NO2、PL、SE4、SI。 | Bundesnetzagentur / SMARD.de via Energy-Charts.info，CC BY 4.0。逐次核验 license_info。每分钟 2 次，突发 2 次。不使用其他受限制分区。 |
| [Elexon Insights](https://bmrs.elexon.co.uk/api-documentation) | [API](https://developer.data.elexon.co.uk/) 基址 https://data.elexon.co.uk/bmrs/api/v1/ 。datasets/INDO、datasets/FUELHH/stream、datasets/MID、system/frequency。GB 负荷、分类发电、联络线、APXMIDP 市场价格和频率。半小时出力在时段结束后发布，样本距起点约 36–56 分钟。频率约 15 秒间隔，样本落后数分钟。 | Contains BMRS data © Elexon Limited copyright and database right 2026. [BMRS licence](https://www.elexon.co.uk/bsc/data/balancing-mechanism-reporting-agent/copyright-licence-bmrs-data/) 允许商业使用，第三方保留权利除外。INDO 单次最多 28 天。未确认固定配额，按端点合并请求。|
| [Carbon Intensity API](https://carbonintensity.org.uk/) | [接口说明](https://carbon-intensity.github.io/api-definitions/) https://api.carbonintensity.org.uk/intensity/{from}/{to} 及 /regional/intensity/{from}/{to}/regionid/{id}。GB 用电侧 gCO₂/kWh、半小时事后估算与预测。17 个区域仅预测。实测已有事后值的时段约滞后 1 小时。 | NESO Carbon Intensity API，CC BY 4.0。单次最多 31 天，本应用最长请求 30 天。未确认固定请求配额。 |
| [NESO Data Portal](https://www.neso.energy/data-portal/daily-demand-update/demand_data_update) | [CKAN](https://api.neso.energy/api/3/action/datastore_search?resource_id=177f6fa4-ae49-4182-81ea-0c6b35f26ca6&limit=1) 的实际时段 A 类记录，半小时分布式风电与光伏估算。样本约滞后 14 小时。 | Supported by National Energy SO Open Data. [NESO Open Licence](https://www.neso.energy/data-portal/neso-open-licence) 允许商业再利用。读取最近 100 条实际记录，未确认固定配额。 |
| [RTE / ODRÉ](https://odre.opendatasoft.com/explore/dataset/eco2mix-national-tr/) | [éCO₂mix](https://odre.opendatasoft.com/api/explore/v2.1/catalog/datasets/eco2mix-national-tr/records) 法国本土 15 分钟发电、负荷、交换、储能、碳强度。实测落后约 27 分钟。 | RTE éCO₂mix · [Etalab Licence Ouverte 2.0](https://www.etalab.gouv.fr/licence-ouverte-open-licence/)，注明来源与更新日可商用。每次最多读 100 条，不假定无限配额。 |
| [Ember Data](https://ember-energy.org/data/electricity-data-explorer/) | [年度](https://files.ember-energy.org/public-downloads/generation/outputs/release_generation_yearly_global.csv) 209 个经济体、[月度](https://files.ember-energy.org/public-downloads/generation/outputs/release_generation_monthly_global.csv) 88 个。电量、份额、强度、净进口与部分装机。保留最近 10 个年值或 12 个月值，最近年份或月份因地而异。 | Monthly and yearly electricity data, Ember. 2026-12-15 下载。CC BY 4.0，允许商用。开放 CSV 随包分区保存，无运行时请求。[可选 API](https://api.ember-energy.org/v1/docs) 需密钥，未使用。 |
| [ONS Brasil](https://dados.ons.org.br/dataset/balanco-energia-subsistema) | [年度 CSV](https://ons-aws-prod-opendata.s3.amazonaws.com/dataset/balanco_energia_subsistema_ho/BALANCO_ENERGIA_SUBSISTEMA_2026.csv)，SIN 及 4 个子系统小时负荷和水、风、光、热出力。12 月 15 日末条为当地 12 月 13 日 23 时。 | ONS · CC BY，注明筛选和重分类。未确认限额。每区 12 小时缓存。跨年周可能缺少上年尾段。 |
| [U.S. EIA-930](https://www.eia.gov/electricity/930-content/about.html) | [API v2](https://api.eia.gov/v2/electricity/rto/region-data/) 11 个平衡区和本土 48 州汇总，小时负荷。PJM 采样约滞后 1 小时。只在输入个人密钥后使用。[申请入口](https://www.eia.gov/opendata/) | U.S. Energy Information Administration。联邦公开数据，注明来源并保留第三方例外。[配额说明](https://www.eia.gov/opendata/faqs.php) 建议低于 5 次/秒、约 9000 次/小时，具体动态调整。公开演示请求与脱敏返回用于测试，应用不内置密钥。 |

[国家代码](https://github.com/datasets/country-codes)与[Google DSPL 国家参考坐标](https://github.com/google/dspl/blob/master/samples/google/canonical/countries.csv)仅做区域索引及参考点。跨区和分区标记使用近似中心点。MapKit 提供底图。发电结构和需求均不通过地图服务计算。

## 已调查但未用于生产读数

| 服务 | 实际核验与暂缓原因 |
|---|---|
| [Energy-Charts 其他接口](https://api.energy-charts.info/) | total_power 包含德国工业自供，installed_power 为期末 GW 或特定容量 GWh，cbet 表示商业交易，ren_share_daily_avg 为日值。已请求，避免与公共净发电和物理流混算。DK、UA 全国公共发电查无内容，UK 仅返回部分燃料，EU/all 尾段不完整。 |
| [ENTSO-E Transparency](https://transparency.entsoe.eu/) | https://web-api.tp.entsoe.eu/api 的德国负荷 A65 请求返回 401 Authentication failed。仅支持钥匙串及连接测试。接入前需个人 Token、复核分项再发布条款和配额。 |
| [Electricity Maps](https://help.electricitymaps.com/en/articles/11750446-terms-of-service) | 商业与第三方再分发受合同约束，未启用或申请账户。 |
| [AEMO](https://www.aemo.com.au/energy-systems/electricity/national-electricity-market-nem/data-nem/data-dashboard-nem) | [NEMWeb](https://www.nemweb.com.au/Reports/Current/DispatchIS_Reports/) 的 NEM 五分钟调度 ZIP 目录可访问。尚未完成许可核对、分区解析和验证，澳大利亚仅展示 Ember。 |
| [Ontario IESO](https://www.ieso.ca/terms-of-use) | [五分钟 XML](https://reports-public.ieso.ca/public/RealtimeTotals/PUB_RealtimeTotals.xml) 可读，复用授权有限，未作为可再发布数据使用。 |
| [新西兰 EMI](https://www.emi.ea.govt.nz/Wholesale/Datasets/DispatchAndPricing/DispatchEnergyPrices/)、[日本 TEPCO](https://www.tepco.co.jp/forecast/)、[韩国 KPX](https://www.data.go.kr/data/15099819/fileData.do)、[印度 GRID-INDIA](https://grid-india.in/)、[南非 Eskom](https://www.eskom.co.za/dataportal/demand-side/system-hourly-actual-and-forecasted-demand/) | 调研涉及调度电价、区域负荷或下载报表。未完成稳定接口、授权、配额和发布时间验证。以上国家仅提供可用的 Ember 历史资料。 |

## 复现

2026-12-16 补充核验了 [DE-LU 历史日前价格](https://api.energy-charts.info/price?bzn=DE-LU&start=2025-05-01&end=2025-05-04)。Tests/Fixtures/negative-price.json 取其中连续三个小时的值 0、−3、−40.1 EUR/MWh。来源为 Bundesnetzagentur / SMARD.de 经 Energy-Charts.info 提供，CC BY 4.0。

Xcode 直接使用已编译的 JSON 和测试样本。维护者可使用 Python 标准库离线运行 Scripts/catalog.py、Scripts/coverage.py、Scripts/samples.py，均接受上游资料目录参数。分别将上表 Ember 年、月 CSV 命名为 ember.csv、month.csv，国家代码和参考坐标命名为 country、loc，区域列表和 EIA 样本为 gbreg、us。Energy-Charts 按国家小写代码保存为 .json，价格文件为 price- 加竞价区代码。样本脚本给出其他原始文件名。重取时须遵守配额、更新统计期及断言。请勿把含密钥的请求记录写入仓库。
