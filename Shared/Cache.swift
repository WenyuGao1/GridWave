import LocalAuthentication
import Foundation
import Darwin
import Security

enum GridError: Error {
    case empty, invalid, storage, keyRequired, http(Int), saturated, offline
    var message: String {
        switch self {
        case .empty: return "No observations"
        case .storage: return "Cache unavailable"
        case .invalid: return "Unexpected response"
        case .keyRequired: return "API key required"
        case .http(let status): return "HTTP \(status)"
        case .saturated: return "Rate limit"
        case .offline: return "Connection failed"
        }
    }
}
enum Vault {
    #if GRIDWAVE_PREVIEW
    static let keychainService = "com.wenyugao.GridWave"
    #else
    static let keychainService = "com.wenyugao.GridPulse"
    #endif
    static func query(_ service: String) -> [String:Any] {
        [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:keychainService,kSecAttrAccount as String:service]
    }
    static func read(_ service: String) -> String? {
        var search = query(service)
        search[kSecReturnData as String] = true
        let context = LAContext(); context.interactionNotAllowed = true; search[kSecUseAuthenticationContext as String] = context
        var result: CFTypeRef?
        guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data:data, encoding:.utf8)
    }
    static func save(_ value: String,_ service: String) -> Bool {
        var q = query(service)
        if value.isEmpty {
            let status = SecItemDelete(q as CFDictionary)
            return status == errSecSuccess || status == errSecItemNotFound
        }
        let attrs = [kSecValueData as String:Data(value.utf8)]
        let status = SecItemUpdate(q as CFDictionary,attrs as CFDictionary)
        if status != errSecItemNotFound { return status == errSecSuccess }
        q.merge(attrs) { $1 }
        return SecItemAdd(q as CFDictionary,nil) == errSecSuccess
    }
}

final class FileLease {
    let fd: Int32
    init?(_ path: URL) {
        let d = open(path.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
        guard d >= 0 else { return nil }
        guard flock(d,LOCK_EX | LOCK_NB) == 0 else { close(d); return nil }
        fd = d
    }
    deinit { flock(fd,LOCK_UN); close(fd) }
}
struct DiskStore {
    let root: URL
    #if PROBE
    static let shared = DiskStore(root:URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent(".build/probe-cache"))
    #elseif GRIDWAVE_PREVIEW
    static let shared = DiskStore(root: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("GridWave-v1"))
    #else
    static let shared = DiskStore(root:(FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:groupID) ?? FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0]).appendingPathComponent("GridPulse-v1",isDirectory:true))
    #endif
    init(root:URL) {
        self.root = root
        try? FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
    }
    func read(_ key:String) -> Report? {
        guard let data = try? Data(contentsOf:root.appendingPathComponent(key+".plist")) else { return nil }
        return try? PropertyListDecoder().decode(Report.self,from:data)
    }
    func write(_ report: Report, _ key:String) throws {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let data = try encoder.encode(report)
        try data.write(to:root.appendingPathComponent(key+".plist"),options:.atomic)
        trim(maxBytes:48 * 1024 * 1024)
    }
    var files: [URL] {
        ((try? FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:[.fileSizeKey,.contentModificationDateKey])) ?? []).filter { $0.pathExtension == "plist" }
    }
    func trim(maxBytes:Int) {
        let stats = files.compactMap { url -> (URL,Date,Int)? in
            guard let r = try? url.resourceValues(forKeys:[.contentModificationDateKey,.fileSizeKey]) else { return nil }
            return (url,r.contentModificationDate ?? .distantPast,r.fileSize ?? 0)
        }
        var used = 0
        for (url,_,size) in stats.sorted(by:{$0.1 > $1.1}) {
            used += size
            if used > maxBytes { try? FileManager.default.removeItem(at:url) }
        }
    }
    func lease(_ key:String) async throws -> FileLease {
        for _ in 0..<140 {
            try Task.checkCancellation()
            if let lock = FileLease(root.appendingPathComponent(key+".lock")) { return lock }
            if errno != EWOULDBLOCK { throw GridError.storage }
            try await Task.sleep(nanoseconds:150_000_000)
        }
        throw GridError.saturated
    }
    // One token per 30 s, burst constrained by the individual Energy-Charts endpoint.
    func permit(_ route:String, blockUntil:Double? = nil) async throws {
        let lock = try await lease("throttle")
        defer { withExtendedLifetime(lock) {} }
        let url = root.appendingPathComponent(route+".limit")
        let last = (try? JSONDecoder().decode([Double].self,from:Data(contentsOf:url))) ?? []
        let t = Date().timeIntervalSince1970
        let burst:Double = route == "price" ? 2 : 4
        var tokens = min(burst,(last.first ?? burst) + max(0,t-(last.last ?? t))/31)
        if blockUntil != nil { tokens = 0 }
        else if tokens < 1 || (last.last ?? 0) > t { throw GridError.saturated }
        else { tokens -= 1 }
        try JSONEncoder().encode([tokens,blockUntil ?? t]).write(to:url,options:.atomic)
    }
}
enum HTTP {
    static let session:URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 12
        c.timeoutIntervalForResource = 20
        c.httpMaximumConnectionsPerHost = 3
        c.httpShouldSetCookies = false
        c.urlCache = nil
        return URLSession(configuration:c)
    }()
    static func get(_ path:String, _ params:[String:String] = [:]) async throws -> Data {
        guard var c = URLComponents(string:path),c.scheme == "https" else { throw GridError.invalid }
        if !params.isEmpty { c.queryItems = params.sorted(by:{$0.key < $1.key}).map { URLQueryItem(name:$0.key,value:$0.value) } }
        guard let url = c.url else { throw GridError.invalid }
        let route = c.host == "api.energy-charts.info" ? url.lastPathComponent : nil
        for i in 0...2 {
            try Task.checkCancellation()
            if let route { try await DiskStore.shared.permit(route) }
            do {
                let (data,response) = try await session.data(from:url)
                guard let r = response as? HTTPURLResponse else { throw GridError.invalid }
                if r.statusCode == 429 {
                    if let route {
                        let wait = Double(r.value(forHTTPHeaderField:"Retry-After") ?? "") ?? 60
                        try? await DiskStore.shared.permit(route,blockUntil:Date().timeIntervalSince1970+wait)
                    }
                    throw GridError.saturated
                }
                guard r.statusCode == 200 else { throw GridError.http(r.statusCode) }
                guard !data.isEmpty && data.count <= 24_000_000 else { throw GridError.empty }
                return data
            } catch let e as GridError {
                guard case .http(let status) = e, status >= 500, i < 2 else { throw e }
            } catch {
                if i == 2 || (error as? URLError)?.code == .notConnectedToInternet { throw GridError.offline }
            }
            try await Task.sleep(nanoseconds: UInt64(500_000_000 << i))
        }
        throw GridError.offline
    }
}

protocol DataProvider {
    func load(_ zone:Zone, days:Int, now:Date) async throws -> Report
}
actor GridService {
    static let shared = GridService()
    let disk:DiskStore
    let provider:DataProvider
    private var tasks:[String:Task<Report,Never>] = [:]
    init(disk:DiskStore = .shared,provider:DataProvider = Sources()) { self.disk = disk;self.provider = provider }
    func load(_ zone:Zone, days:Int = 1, force:Bool = false) async -> Report {
        let span = zone.spans.contains(days) ? days : zone.spans[0]
        let key = "\(zone.id)-\(span)"
        if let task = tasks[key] { return await task.value }
        let started = Date()
        let task = Task.detached(priority:.utility) { [disk,provider] in
            let cached = disk.read(key)
            let ttl = span == 1 ? zone.ttl : max(3600,zone.ttl)
            if let cached, !force && started.timeIntervalSince(cached.fetched) < (cached.issues.isEmpty ? ttl : 300) { return cached }
            do {
                let lock = try await disk.lease(key)
                defer { withExtendedLifetime(lock) {} }
                if let recent = disk.read(key), recent.fetched >= started { return recent }
                var result = try await provider.load(zone,days:span,now:Date())
                guard !result.points.isEmpty else { throw GridError.empty }
                if let cached, !result.issues.isEmpty {
                    // Keep independently timed streams on partial upstream failures.
                    for m in Metric.allCases where result.current(m) == nil {
                        if let p = cached.current(m),let v = p.value(m),!result.points.contains(where:{$0.time == p.time && $0.value(m) != nil}) {
                            if m == .generation && !p.mix.isEmpty { result.points.append(p) }
                            else { result.points.append(Sample(time:p.time,duration:p.duration,nature:p.nature,values:[m:v])) }
                        }
                    }
                }
                result.points.sort { $0.time < $1.time }
                result.fetched = Date()
                do { try disk.write(result,key) } catch { result.issues.append("Cache unavailable") }
                return result
            } catch {
                var fallback = disk.read(key) ?? Report(zoneID:zone.id,points:[],fetched:.distantPast)
                fallback.issues = [(error as? GridError)?.message ?? "Connection failed"]
                return fallback
            }
        }
        tasks[key] = task
        let result = await task.value
        tasks[key] = nil
        return result
    }
    func clear() { disk.trim(maxBytes:0) }
}

