import Foundation

@main struct Probe {
    static func main() async {
        print(DiskStore.shared.root,Date().isoMinute)
        for id in CommandLine.arguments.dropFirst() {
            guard let z = Catalog.index[id] else { print("Unknown",id);continue }
            do {
                let report = try await Sources().load(z,days:1,now:Date())
                print(id,report.points.count,report.issues)
                for m in Metric.allCases {
                    if let p = report.current(m),let v = p.value(m) { print(m.id,p.time,v) }
                }
                print("Forecast",report.points.filter{$0.nature == .forecast}.count)
            } catch { print(id,error) }
        }
    }
}
