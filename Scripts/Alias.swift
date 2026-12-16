import Foundation

let files = FileManager.default
let legacy = CommandLine.arguments.contains("--verify-legacy")
let name = legacy ? "GridPulse" : "GridWave"
let app = files.homeDirectoryForCurrentUser.appendingPathComponent("Applications/\(name).app")
let alias = files.urls(for:.desktopDirectory,in:.userDomainMask)[0].appendingPathComponent(name)
guard Bundle(url:app)?.bundleIdentifier == "com.wenyugao.GridPulse" else { fatalError("\(name) is not installed") }
if !legacy && !files.fileExists(atPath:alias.path) {
    let data = try app.bookmarkData(options:.suitableForBookmarkFile,includingResourceValuesForKeys:nil,relativeTo:nil)
    try URL.writeBookmarkData(data,to:alias)
}
let target = try URL(resolvingAliasFileAt:alias,options:[.withoutUI,.withoutMounting])
guard target.standardizedFileURL.path == app.standardizedFileURL.path else {
    print("Existing Desktop item kept. It does not point to the installation.")
    exit(1)
}
print("Finder alias verified",alias.path,"→",target.path)
