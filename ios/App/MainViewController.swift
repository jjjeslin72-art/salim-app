import AudioToolbox
import AVFoundation
import PhotosUI
import UIKit
import WebKit

final class MainViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate,
    UIImagePickerControllerDelegate, UINavigationControllerDelegate, PHPickerViewControllerDelegate {

    // 안드로이드 앱과 같은 화면 주소. 실제로 접속하지는 않고, 저장소와 서버 연결의 기준 주소로만 씀
    private let base = URL(string: "https://appassets.androidplatform.net/assets/index.html")!
    private var web: WKWebView!
    private let voice = Voice()
    private let tts = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private(set) var ready = false
    private let cream = UIColor(red: 0xFB/255, green: 0xF6/255, blue: 0xEE/255, alpha: 1)

    override func viewDidLoad() {
        super.viewDidLoad()
        Router.main = self
        view.backgroundColor = cream
        let cfg = WKWebViewConfiguration()
        cfg.userContentController.add(Weak(self), name: "salim")
        web = WKWebView(frame: .zero, configuration: cfg)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.isOpaque = false
        web.backgroundColor = cream
        web.scrollView.backgroundColor = cream
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([web.topAnchor.constraint(equalTo: g.topAnchor), web.bottomAnchor.constraint(equalTo: g.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor), web.trailingAnchor.constraint(equalTo: view.trailingAnchor)])
        #if DEBUG
        if #available(iOS 16.4, *) { web.isInspectable = true }
        #endif

        voice.onState = { [weak self] in self?.call("onVoiceState", $0) }
        voice.onPartial = { [weak self] in self?.call("onVoicePartial", $0) }
        voice.onFinal = { [weak self] in self?.call("onVoiceFinal", $0) }
        voice.onProblem = { [weak self] in self?.toast($0) }
        load()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .darkContent }

    // MARK: 화면 열기
    private func read(_ name: String) -> String {
        Bundle.main.url(forResource: name, withExtension: "html", subdirectory: "Web").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }

    private func load() {
        ready = false
        let init0: [String: Any] = ["state": Store.state, "launch": Router.launch, "title": Tones.title(Store.tone)]
        let docs = ["privacy.html": read("privacy"), "licenses.html": read("licenses")]
        Router.launch = ""
        let shim = """
        (()=>{const I=\(json(init0));window.__DOCS=\(json(docs));
        const p=(f,...a)=>window.webkit.messageHandlers.salim.postMessage({f,a});
        window.Android={isApp:()=>true,loadState:()=>I.state,soundTitle:()=>I.title,
          launchMode:()=>{const m=I.launch;I.launch="none";return m;}};
        for(const f of ["saveState","startVoice","startListen","startListenMode","stopListen","scanQr","pickReceipt","share","testNotify","askNotify","setAlarmPrefs","pickSound","previewSound","speak","openUrl","pinShortcut","renameShortcut","openApp"]) window.Android[f]=(...a)=>p(f,...a);
        })();
        """
        let uc = web.configuration.userContentController
        uc.removeAllUserScripts()
        uc.addUserScript(WKUserScript(source: shim, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        web.loadHTMLString(read("index"), baseURL: base)
    }

    /// 자바스크립트 안에 안전하게 넣을 수 있는 JSON
    private func json(_ v: Any) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: v), let s = String(data: d, encoding: .utf8) else { return "{}" }
        return s.replacingOccurrences(of: "\u{2028}", with: "\\u2028").replacingOccurrences(of: "\u{2029}", with: "\\u2029")
    }

    private func call(_ fn: String, _ arg: Any? = nil) {
        web.callAsyncJavaScript("const g=window[f]; if(g) { if(has) g(v); else g(); }",
                                arguments: ["f": fn, "has": arg != nil, "v": arg ?? NSNull()], in: nil, in: .page, completionHandler: nil)
    }

    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        ready = true
        if !Router.launch.isEmpty { let m = Router.launch; Router.launch = ""; appOpened(m) }
        if Store.d.bool(forKey: "welcomed") { Notifier.ask { _ in Notifier.schedule() } }
        #if DEBUG
        SelfTest.run(web)
        #endif
    }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { load() }

    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler h: @escaping (WKNavigationActionPolicy) -> Void) {
        // 앱 화면 밖으로 나가는 링크는 사파리로
        if a.navigationType == .linkActivated, let u = a.request.url, u.scheme == "https", u.host != base.host {
            UIApplication.shared.open(u); h(.cancel); return
        }
        h(.allow)
    }
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let u = a.request.url, u.scheme == "https" { UIApplication.shared.open(u) }
        return nil
    }

    // MARK: 앱 상태
    func appOpened(_ mode: String) { call("onAppOpen", mode) }
    func cameBack() { call("onResumeApp"); Notifier.scheduleSoon() }
    func wentAway() { if voice.listening { voice.stop() } }

    // MARK: 화면이 부르는 기능
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        guard m.frameInfo.isMainFrame, let b = m.body as? [String: Any], let f = b["f"] as? String else { return }
        let a = b["a"] as? [Any] ?? []
        let s = a.first as? String ?? ""
        switch f {
        case "saveState":
            guard a.count >= 4, let state = a[0] as? String, let sched = a[1] as? String else { return }
            Store.state = state; Store.sched = sched
            Store.hour = (a[2] as? NSNumber)?.intValue ?? 9
            Store.lang = a[3] as? String ?? "ko"
            Notifier.scheduleSoon()
        case "startVoice", "startListen": tts.stopSpeaking(at: .immediate); voice.start(auto: false)
        case "startListenMode": tts.stopSpeaking(at: .immediate); voice.start(auto: s == "auto")
        case "stopListen": voice.stop()
        case "speak": speak(s)
        case "scanQr": scanQr()
        case "pickReceipt": pickReceipt(s)
        case "share": share(s)
        case "testNotify": testNotify()
        case "askNotify": Store.d.set(true, forKey: "welcomed"); Notifier.ask { _ in Notifier.schedule() }
        case "setAlarmPrefs": Store.alarm = s; Notifier.scheduleSoon()
        case "pickSound": pickSound()
        case "previewSound": preview()
        case "openUrl": if s.hasPrefix("https://"), let u = URL(string: s) { UIApplication.shared.open(u) }
        default: break
        }
    }

    private func speak(_ t: String) {
        if voice.listening { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        tts.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: t)
        u.voice = AVSpeechSynthesisVoice(language: Store.pt ? "pt-BR" : "ko-KR")
        tts.speak(u)
    }

    private func camera(_ go: @escaping () -> Void) {
        AVCaptureDevice.requestAccess(for: .video) { ok in
            DispatchQueue.main.async {
                if ok { go() } else { self.toast(Store.L("설정 → 집 도우미에서 카메라를 허용해 주세요", "Em Ajustes → Ajudante da Casa, permita a câmera")) }
            }
        }
    }

    private func scanQr() {
        camera {
            let q = QRScanner()
            q.modalPresentationStyle = .fullScreen
            q.onCode = { [weak self] raw in
                guard let self else { return }
                guard let u = Nfce.url(raw) else { self.call("onNfceError", "notnfce"); return }
                self.call("onNfceLoading")
                Nfce.fetch(u) { html in
                    if let html { self.call("onNfceHtml", html) } else { self.call("onNfceError", "net") }
                }
            }
            self.present(q, animated: true)
        }
    }

    // MARK: 영수증 사진
    private func pickReceipt(_ mode: String) {
        if mode == "camera" {
            guard UIImagePickerController.isSourceTypeAvailable(.camera) else { toast(Store.L("카메라를 열 수 없어요", "Não abriu a câmera")); return }
            camera {
                let p = UIImagePickerController()
                p.sourceType = .camera
                p.delegate = self
                self.present(p, animated: true)
            }
        } else {
            var c = PHPickerConfiguration()
            c.filter = .images; c.selectionLimit = 1
            let p = PHPickerViewController(configuration: c)
            p.delegate = self
            present(p, animated: true)
        }
    }
    func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo i: [UIImagePickerController.InfoKey: Any]) {
        let img = i[.originalImage] as? UIImage
        p.dismiss(animated: true) { self.send(img) }
    }
    func imagePickerControllerDidCancel(_ p: UIImagePickerController) { p.dismiss(animated: true) }
    func picker(_ p: PHPickerViewController, didFinishPicking r: [PHPickerResult]) {
        p.dismiss(animated: true)
        guard let ip = r.first?.itemProvider else { return }
        guard ip.canLoadObject(ofClass: UIImage.self) else { send(nil); return }
        ip.loadObject(ofClass: UIImage.self) { o, _ in DispatchQueue.main.async { self.send(o as? UIImage) } }
    }
    /// 1600px 이하 JPEG 로 줄여서 화면에 넘김 (사진은 어디에도 저장하지 않음)
    private func send(_ img: UIImage?) {
        guard let img else { toast(Store.L("사진을 열 수 없어요", "Não abriu a foto")); return }
        DispatchQueue.global(qos: .userInitiated).async {
            let k = min(1, 1600 / max(img.size.width * img.scale, img.size.height * img.scale))
            let size = CGSize(width: img.size.width * img.scale * k, height: img.size.height * img.scale * k)
            let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
            let d = UIGraphicsImageRenderer(size: size, format: f).jpegData(withCompressionQuality: 0.82) { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
            let b64 = d.base64EncodedString()
            DispatchQueue.main.async { self.call("onReceiptImage", b64) }
        }
    }

    // MARK: 공유·알림·소리
    private func share(_ t: String) {
        let v = UIActivityViewController(activityItems: [t], applicationActivities: nil)
        v.popoverPresentationController?.sourceView = view
        v.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 60, width: 1, height: 1)
        present(v, animated: true)
    }

    private func testNotify() {
        Notifier.ask { ok in
            guard ok else { self.toast(Store.L("설정 → 집 도우미 → 알림을 허용해 주세요", "Em Ajustes → Ajudante da Casa, permita notificações")); return }
            Notifier.test { if !$0 { self.toast(Store.L("지금은 알릴 게 없어요 😊", "Nada para avisar agora 😊")) } }
        }
    }

    private func pickSound() {
        let s = UIAlertController(title: Store.L("알람음 고르기", "Som do aviso"), message: nil, preferredStyle: .actionSheet)
        for t in Tones.all {
            s.addAction(UIAlertAction(title: (t.id == Store.tone ? "✓ " : "") + Store.L(t.ko, t.pt), style: .default) { _ in
                Store.tone = t.id
                self.call("onSoundPicked", Tones.title(t.id))
                self.preview()
                Notifier.scheduleSoon()
            })
        }
        s.addAction(UIAlertAction(title: Store.L("닫기", "Fechar"), style: .cancel))
        s.popoverPresentationController?.sourceView = view
        present(s, animated: true)
    }

    private func preview() {
        let a = Notifier.prefs()
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        guard a["sound"] as? String ?? "sound" == "sound", let f = Tones.file(Store.tone, volume: a["volume"] as? Int ?? 80) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.duckOthers])
        player = try? AVAudioPlayer(contentsOf: Tones.url(f))
        player?.play()
    }

    private func toast(_ t: String) { web.callAsyncJavaScript("toast(t,3500)", arguments: ["t": t], in: nil, in: .page, completionHandler: nil) }
}

/// WebView 가 화면을 계속 붙잡지 않게
private final class Weak: NSObject, WKScriptMessageHandler {
    weak var t: WKScriptMessageHandler?
    init(_ t: WKScriptMessageHandler) { self.t = t }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { t?.userContentController(c, didReceive: m) }
}
