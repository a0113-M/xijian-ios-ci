import Foundation

/// 运行环境开关：
/// - isDemo：CI 截图 / 演示用，传入启动参数 `-demo chatlist` / `-demo chat` 时启用，数据只存在内存里，不落盘。
enum AppEnvironment {
    static var isDemo: Bool = false
    static var demoMode: String = ""
}

/// 本地 JSON 文件存储，对应 Android 版的 SharedPreferences / filesDir：
/// 文件保存在 Application Support/xijian/<name>.json。
enum LocalJSON {
    static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("xijian", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func load<T: Decodable>(_ name: String, as type: T.Type) -> T? {
        let url = directory.appendingPathComponent(name)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    static func save<T: Encodable>(_ value: T, to name: String) {
        guard !AppEnvironment.isDemo else { return }
        let url = directory.appendingPathComponent(name)
        if let data = try? JSONEncoder().encode(value) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
