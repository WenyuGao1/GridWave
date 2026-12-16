import SwiftUI

struct DashboardMixRow: View {
    let point: Sample
    let zone: Zone
    let generation: String
    let detail: Bool

    var body: some View {
        if detail {
            chartAndLegend
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 32) { chartAndLegend; indicators }
                VStack(alignment: .leading, spacing: 14) { chartAndLegend; indicators }
            }
        }
    }

    private var chartAndLegend: some View {
        HStack(spacing: 32) {
            Ring(point: point, detail: detail).frame(width: 165, height: 165).overlay {
                VStack(spacing: 3) {
                    Text(generation).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.6)
                    Text(L("Generation")).font(.caption).foregroundStyle(.secondary)
                }.frame(width: 108)
            }
            FuelRows(point: point, zone: zone, placement: .dashboard,
                     limit: detail ? 30 : 7, both: true, detail: detail)
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    private var indicators: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach([Metric.renewables, .clean, .fossil]) { m in
                if let v = point.value(m) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L(m.id))
                            Spacer()
                            Text(m.format(v, zone)).bold()
                        }.font(.caption)
                        ProgressView(value: min(100, max(0, v)), total: 100)
                            .tint(m == .fossil ? .gray : m.color)
                    }
                }
            }
        }.frame(minWidth: 128, maxWidth: 480)
    }
}
