import AVFoundation
import Speech

/// 말 듣기. 멈춤을 누를 때까지 계속 듣고, 쉬는 곳마다 그 부분을 글자로 넘긴다.
final class Voice {
    var onState: (Bool) -> Void = { _ in }
    var onPartial: (String) -> Void = { _ in }
    var onFinal: (String) -> Void = { _ in }
    var onProblem: (String) -> Void = { _ in }

    private let engine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let lock = NSLock()
    private var gen = 0            // 지난 조각의 늦은 결과를 버리기 위한 번호
    private var text = ""
    private var timer: Timer?
    private var errors = 0
    private var auto = false       // 친구 모드: 말이 끝나면 혼자 멈춤
    private var starting = false
    private(set) var listening = false

    func start(auto: Bool) {
        if listening || starting { stop() }
        starting = true
        SFSpeechRecognizer.requestAuthorization { st in
            DispatchQueue.main.async {
                guard self.starting else { return }
                guard st == .authorized else { self.starting = false; self.deny(); return }
                AVAudioSession.sharedInstance().requestRecordPermission { ok in
                    DispatchQueue.main.async {
                        guard self.starting else { return }
                        self.starting = false
                        if ok { self.begin(auto) } else { self.deny() }
                    }
                }
            }
        }
    }

    private func deny() {
        onProblem(Store.L("설정 → 집 도우미에서 마이크와 음성 인식을 허용해 주세요", "Em Ajustes → Ajudante da Casa, permita microfone e fala"))
        onState(false)
    }

    private func begin(_ auto: Bool) {
        self.auto = auto
        errors = 0
        recognizer = SFSpeechRecognizer(locale: Locale(identifier: Store.pt ? "pt-BR" : "ko-KR"))
        guard let r = recognizer, r.isAvailable else {
            onProblem(Store.L("지금은 음성 인식을 쓸 수 없어요. 인터넷을 확인해 주세요", "Reconhecimento de fala indisponível agora"))
            onState(false); return
        }
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker, .allowBluetooth])
            try s.setActive(true, options: .notifyOthersOnDeactivation)
            let input = engine.inputNode
            let fmt = input.outputFormat(forBus: 0)
            guard fmt.sampleRate > 0, fmt.channelCount > 0 else { throw NSError(domain: "mic", code: 1) }
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: fmt) { [weak self] b, _ in
                guard let self else { return }
                self.lock.lock(); let q = self.request; self.lock.unlock()
                q?.append(b)
            }
            engine.prepare()
            try engine.start()
        } catch {
            engine.inputNode.removeTap(onBus: 0)
            onProblem(Store.L("마이크를 열 수 없어요", "Não abriu o microfone"))
            onState(false); return
        }
        listening = true
        onState(true)
        segment()
        // 혼자 멈추는 모드에서 아무 말이 없으면 8초 뒤 끝
        if auto { arm(8) }
    }

    /// 새 조각 듣기 시작
    private func segment() {
        gen += 1
        let my = gen
        text = ""
        let q = SFSpeechAudioBufferRecognitionRequest()
        q.shouldReportPartialResults = true
        q.taskHint = .dictation
        if recognizer?.supportsOnDeviceRecognition == true { q.requiresOnDeviceRecognition = true }
        lock.lock(); request = q; lock.unlock()
        task = recognizer?.recognitionTask(with: q) { [weak self] res, err in
            DispatchQueue.main.async {
                guard let self, my == self.gen, self.listening else { return }
                if let t = res?.bestTranscription.formattedString, !t.isEmpty, t != self.text {
                    self.errors = 0
                    self.text = t
                    self.onPartial(t)
                    self.arm(self.auto ? 2.0 : 1.5)
                }
                if res?.isFinal == true { self.cut(); return }
                if err != nil {
                    if !self.text.isEmpty { self.cut(); return }
                    if self.auto { self.finish(); return }
                    self.errors += 1
                    if self.errors >= 6 {
                        self.onProblem(Store.L("잘 안 들려요. 인터넷을 확인하고 다시 눌러 주세요", "Não ouvi bem. Tente de novo"))
                        self.finish(); return
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { if self.listening, my == self.gen { self.segment() } }
                }
            }
        }
    }

    private func arm(_ sec: TimeInterval) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: sec, repeats: false) { [weak self] _ in self?.cut() }
    }

    /// 말이 잠깐 끊김 → 여기까지를 확정하고, 계속 듣거나(보통) 끝냄(친구 모드)
    private func cut() {
        guard listening else { return }
        timer?.invalidate()
        flush()
        if auto { finish() } else { segment() }
    }

    private func flush() {
        let t = text
        text = ""
        gen += 1
        lock.lock(); let q = request; request = nil; lock.unlock()
        q?.endAudio()
        task?.cancel(); task = nil
        if !t.isEmpty { onFinal(t) }
    }

    func stop() {
        starting = false
        guard listening else { onState(false); return }
        flush()
        finish()
    }

    private func finish() {
        guard listening else { return }
        listening = false
        timer?.invalidate()
        gen += 1
        lock.lock(); request = nil; lock.unlock()
        task?.cancel(); task = nil
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        onState(false)
    }
}
