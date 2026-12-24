import Foundation
import UserNotifications

/// 매일 정한 시간에 오늘 챙길 것을 알림 1개로 보여준다.
/// 아이폰은 앱이 꺼져 있을 때 스스로 깨어나 계산할 수 없어서, 앞으로 30일 치를 미리 예약해 둔다.
/// 데이터가 바뀌거나 앱을 열 때마다 새로 예약한다.
enum Notifier {
    struct Item { let name: String; let kind: String; let d: String; let on: String }
    private static var pending: DispatchWorkItem?

    static func items() -> [Item] {
        guard let arr = try? JSONSerialization.jsonObject(with: Data(Store.sched.utf8)) as? [[String: Any]] else { return [] }
        return arr.map { Item(name: $0["n"] as? String ?? "", kind: $0["k"] as? String ?? "", d: $0["d"] as? String ?? "", on: $0["on"] as? String ?? "") }
    }

    static var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = .current; return c }
    static func day(_ s: String) -> Date? {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    /// 그날 알릴 문장들 (급한 것 먼저). 안드로이드 앱과 같은 규칙
    static func lines(_ list: [Item], on date: Date, recipe withRecipe: Bool) -> [String] {
        let today = cal.startOfDay(for: date), pt = Store.pt
        var urgent: [String] = [], soon: [String] = [], recipe: String?
        for it in list {
            guard let on = day(it.on), today >= on else { continue }
            let n = it.name
            let left = day(it.d).flatMap { cal.dateComponents([.day], from: today, to: $0).day } ?? 0
            switch it.kind {
            case "buy":
                if left <= 0 { urgent.append(pt ? "🧻 \(n) — compre agora!" : "🧻 \(n) — 지금 사야 해요!") }
                else { soon.append(pt ? "🧻 \(n) — comprar em \(left) dia(s)" : "🧻 \(n) — \(left)일 후 다시 사세요") }
            case "spoil":
                if left < -3 { break }
                else if left < 0 { urgent.append(pt ? "⚠️ \(n) — pode ter estragado, confira" : "⚠️ \(n) — 상했을 수 있어요, 확인하세요") }
                else if left == 0 { urgent.append(pt ? "🥬 \(n) — consuma hoje" : "🥬 \(n) — 오늘까지 드세요") }
                else { soon.append(pt ? "🥬 \(n) — consuma em \(left) dia(s)" : "🥬 \(n) — \(left)일 안에 드세요") }
            case "low": soon.append(pt ? "🛒 \(n) — está acabando" : "🛒 \(n) — 거의 다 먹었어요")
            case "recipe" where withRecipe:
                let use = it.d.isEmpty ? "" : (pt ? " (use \(it.d))" : " (\(it.d) 먼저)")
                recipe = (pt ? "🍳 Receita coreana de hoje: " : "🍳 오늘의 K-레시피: ") + n + use
            default: break
            }
        }
        return urgent + soon + (recipe.map { [$0] } ?? [])
    }

    static func content(_ lines: [String], hour: Int?) -> UNMutableNotificationContent {
        let pt = Store.pt, c = UNMutableNotificationContent()
        let n = lines.filter { !$0.hasPrefix("🍳") }.count
        if hour == nil { c.title = pt ? "Aviso (teste)" : "집 도우미 (시험)" }
        else if n == 0 { c.title = pt ? "🍳 Receita coreana de hoje" : "🍳 오늘의 K-레시피" }
        else { c.title = pt ? "Hoje: \(n) item(ns) para ver" : "오늘 챙길 것 \(n)개" }
        var show = Array(lines.prefix(7))
        if lines.count > 7 { show.append(pt ? "+\(lines.count - 7)" : "외 \(lines.count - 7)개 더") }
        c.body = show.joined(separator: "\n")
        c.sound = sound(hour: hour)
        c.threadIdentifier = "daily"
        return c
    }

    static func prefs() -> [String: Any] { (try? JSONSerialization.jsonObject(with: Data(Store.alarm.utf8)) as? [String: Any]) ?? [:] }

    static func quiet(_ h: Int) -> Bool {
        let a = prefs()
        guard a["quietOn"] as? Bool ?? true else { return false }
        let s = a["quietStart"] as? Int ?? 22, e = a["quietEnd"] as? Int ?? 7
        return s == e ? false : (s < e ? (h >= s && h < e) : (h >= s || h < e))
    }

    static func sound(hour: Int?) -> UNNotificationSound? {
        let a = prefs(), mode = a["sound"] as? String ?? "sound"
        if mode == "silent" { return nil }
        if let h = hour, quiet(h) { return nil }
        let vol = mode == "vibrate" ? 0 : (a["volume"] as? Int ?? 80)
        guard let f = Tones.file(Store.tone, volume: vol) else { return .default }
        return UNNotificationSound(named: UNNotificationSoundName(f))
    }

    /// 저장이 잇달아 일어나도 한 번만 예약하도록 잠깐 모았다가 처리
    static func scheduleSoon() {
        pending?.cancel()
        let w = DispatchWorkItem { schedule() }
        pending = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: w)
    }

    static func schedule(done: (() -> Void)? = nil) {
        let center = UNUserNotificationCenter.current()
        let list = items(), hour = Store.hour, now = Date()
        var reqs: [UNNotificationRequest] = []
        for i in 0..<31 {
            guard let base = cal.date(byAdding: .day, value: i, to: cal.startOfDay(for: now)),
                  let at = cal.date(bySettingHour: hour, minute: 0, second: 0, of: base), at > now else { continue }
            // 오늘의 요리는 지금 재료로 고른 것이라 가까운 3일만
            let ls = lines(list, on: base, recipe: i < 3)
            if ls.isEmpty { continue }
            let dc = cal.dateComponents([.year, .month, .day, .hour, .minute], from: at)
            reqs.append(UNNotificationRequest(identifier: "day-\(i)", content: content(ls, hour: hour),
                                              trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)))
        }
        center.removePendingNotificationRequests(withIdentifiers: (0..<31).map { "day-\($0)" })
        let g = DispatchGroup()
        for r in reqs { g.enter(); center.add(r) { _ in g.leave() } }
        g.notify(queue: .main) { done?() }
    }

    static func ask(_ done: ((Bool) -> Void)? = nil) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            DispatchQueue.main.async { done?(ok) }
        }
    }

    /// 시험: 오늘 알릴 것을 바로 보여줌. 알릴 게 없으면 false
    static func test(_ done: @escaping (Bool) -> Void) {
        let ls = lines(items(), on: Date(), recipe: true)
        guard !ls.isEmpty else { done(false); return }
        let r = UNNotificationRequest(identifier: "test", content: content(ls, hour: nil),
                                      trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false))
        UNUserNotificationCenter.current().add(r) { e in DispatchQueue.main.async { done(e == nil) } }
    }
}
