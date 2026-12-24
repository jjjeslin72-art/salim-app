import Foundation

/// 데이터 저장. 화면(JS)이 넘겨준 전체 데이터는 파일로, 작은 설정은 UserDefaults 로.
enum Store {
    static let d = UserDefaults.standard
    private static let queue = DispatchQueue(label: "salim.store")
    private static var stateURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("state.json")
    }
    private static var cached: String?

    static var state: String {
        get {
            if let c = cached { return c }
            let s = (try? String(contentsOf: stateURL, encoding: .utf8)) ?? ""
            cached = s
            return s
        }
        set {
            cached = newValue
            let url = stateURL
            queue.async { try? Data(newValue.utf8).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
        }
    }
    static var sched: String { get { d.string(forKey: "sched") ?? "" } set { d.set(newValue, forKey: "sched") } }
    static var hour: Int { get { d.object(forKey: "hour") as? Int ?? 9 } set { d.set(min(23, max(0, newValue)), forKey: "hour") } }
    static var lang: String { get { d.string(forKey: "lang") ?? "ko" } set { d.set(newValue, forKey: "lang") } }
    static var alarm: String { get { d.string(forKey: "alarm") ?? "{}" } set { d.set(newValue, forKey: "alarm") } }
    static var tone: String { get { d.string(forKey: "tone") ?? Tones.defaultID } set { d.set(newValue, forKey: "tone") } }
    static var pt: Bool { lang == "pt" }
    static func L(_ ko: String, _ p: String) -> String { pt ? p : ko }
}
