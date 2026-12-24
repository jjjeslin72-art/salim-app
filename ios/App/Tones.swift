import Foundation

/// 알람음. 소리 파일을 앱이 직접 만들어서 볼륨 설정까지 반영한다
/// (아이폰은 알림 소리의 볼륨을 앱이 바로 정할 수 없어서, 볼륨이 들어간 파일을 만든다).
enum Tones {
    struct Tone { let id: String; let ko: String; let pt: String; let notes: [(f: Double, at: Double, len: Double)] }
    static let defaultID = "bell"
    static let all: [Tone] = [
        Tone(id: "bell", ko: "맑은 종", pt: "Sino", notes: [(1046.5, 0, 1.2), (1318.5, 0.18, 1.2), (1568, 0.36, 1.4)]),
        Tone(id: "ding", ko: "딩동", pt: "Campainha", notes: [(988, 0, 0.9), (784, 0.45, 1.3)]),
        Tone(id: "marimba", ko: "실로폰", pt: "Xilofone", notes: [(784, 0, 0.35), (988, 0.15, 0.35), (1175, 0.3, 0.35), (1568, 0.45, 0.6)]),
        Tone(id: "soft", ko: "부드러운 소리", pt: "Suave", notes: [(523.3, 0, 1.6), (659.3, 0.3, 1.6)]),
        Tone(id: "rooster", ko: "또렷한 알람", pt: "Alarme", notes: [(1400, 0, 0.12), (1400, 0.2, 0.12), (1400, 0.4, 0.12), (1400, 0.9, 0.12), (1400, 1.1, 0.12), (1400, 1.3, 0.12)]),
    ]
    static func find(_ id: String) -> Tone { all.first { $0.id == id } ?? all[0] }
    static func title(_ id: String) -> String { let t = find(id); return Store.L(t.ko, t.pt) }

    /// 알림에 쓸 소리 파일 이름 (Library/Sounds 안). volume 0 이면 소리 없는 파일 = 진동만
    static func file(_ id: String, volume: Int) -> String? {
        let v = min(100, max(0, volume))
        let name = v == 0 ? "silent.wav" : "\(find(id).id)-\(v).wav"
        let dir = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Sounds")
        let url = dir.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: url.path) { return name }
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try wav(find(id), gain: Double(v) / 100).write(to: url, options: .atomic)
            return name
        } catch { return nil }
    }
    static func url(_ name: String) -> URL {
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Sounds/\(name)")
    }

    private static func wav(_ t: Tone, gain: Double) -> Data {
        let sr = 44100.0
        let total = (t.notes.map { $0.at + $0.len }.max() ?? 1) + 0.05
        var buf = [Double](repeating: 0, count: Int(total * sr))
        for n in t.notes {
            let start = Int(n.at * sr), count = Int(n.len * sr)
            for i in 0..<count where start + i < buf.count {
                let x = Double(i) / sr
                let env = min(1, x / 0.005) * exp(-4.5 * x / n.len) * min(1, (n.len - x) / 0.02)
                buf[start + i] += env * (sin(2 * .pi * n.f * x) + 0.3 * sin(4 * .pi * n.f * x))
            }
        }
        let peak = max(0.001, buf.map { abs($0) }.max() ?? 1)
        var pcm = Data(capacity: buf.count * 2)
        for s in buf { var v = Int16(s / peak * 30000 * gain).littleEndian; withUnsafeBytes(of: &v) { pcm.append(contentsOf: $0) } }
        var out = Data()
        func u32(_ v: UInt32) { var x = v.littleEndian; withUnsafeBytes(of: &x) { out.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { var x = v.littleEndian; withUnsafeBytes(of: &x) { out.append(contentsOf: $0) } }
        out.append(contentsOf: Array("RIFF".utf8)); u32(UInt32(36 + pcm.count)); out.append(contentsOf: Array("WAVEfmt ".utf8))
        u32(16); u16(1); u16(1); u32(44100); u32(88200); u16(2); u16(16)
        out.append(contentsOf: Array("data".utf8)); u32(UInt32(pcm.count)); out.append(pcm)
        return out
    }
}
