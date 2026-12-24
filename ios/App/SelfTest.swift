#if DEBUG
import UserNotifications
import WebKit

/// 만들 때만 쓰는 자동 점검 (앱스토어용에는 안 들어감). SALIM_TEST 환경 변수가 있을 때만 움직임
enum SelfTest {
    static var ran = false
    static func run(_ web: WKWebView) {
        guard let step = ProcessInfo.processInfo.environment["SALIM_TEST"], !ran else { return }
        ran = true
        let setup = """
        local.welcomed=true; local.aiConsent=false; local.voiceOnOpen=false; local.lang=lang; saveLocal(); applyLang(); closeModal();
        if(!state.items.length){ $("say").value="오이 5개 양파 7개 두부 2개 화장지 12개 샀어"; onSmart(); await new Promise(r=>setTimeout(r,1500));
          const ok=[...document.querySelectorAll("#modal button")].find(b=>b.classList.contains("btn-green")); if(ok) ok.click(); await new Promise(r=>setTimeout(r,800)); closeModal(); }
        render(); showTab(tab); if(js) eval(js);
        await new Promise(r=>setTimeout(r,6000));
        return JSON.stringify({app:APP,items:state.items.map(i=>i.name+":"+i.qty),fbAI:typeof window.FB_AI,fbFam:typeof window.FB_FAM,docs:Object.keys(window.__DOCS).map(k=>window.__DOCS[k].length),origin:location.origin});
        """
        let env = ProcessInfo.processInfo.environment
        web.callAsyncJavaScript(setup, arguments: ["lang": env["SALIM_LANG"] ?? "ko", "tab": env["SALIM_TAB"] ?? "v-home", "js": env["SALIM_JS"] ?? ""], in: nil, in: .page) { r in
            var out = "\(step) \(r)\n"
            // 가상 아이폰에서는 허용 버튼을 누를 사람이 없어서 '조용한 알림' 허용으로 점검
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .provisional]) { ok, _ in DispatchQueue.main.async { out += "auth=\(ok)\n"
            Notifier.schedule {
                UNUserNotificationCenter.current().getPendingNotificationRequests { q in
                    let daily = q.filter { $0.identifier.hasPrefix("day-") }
                    out += "saved=\(Store.state.count) sched=\(Notifier.items().count) pending=\(daily.count)\n"
                    if let f = daily.min(by: { Int($0.identifier.dropFirst(4))! < Int($1.identifier.dropFirst(4))! }) { out += "first=\(f.content.title) | \(f.content.body) | sound=\(String(describing: f.content.sound))\n" }
                    out += "tone=\(Tones.file("bell", volume: 80) ?? "nil") nfce=\(Nfce.url("https://www.nfce.fazenda.sp.gov.br/qrcode?p=351|2|1|1|AB") != nil) bad=\(Nfce.url("https://evil.com/?x=.gov.br") == nil)\n"
                    let u = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("test-\(step).txt")
                    try? out.write(to: u, atomically: true, encoding: .utf8)
                }
            }
            } }
        }
    }
}
#endif
