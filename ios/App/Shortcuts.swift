import AppIntents

/// 시리·단축어에서 "말하기", "말로 일기"를 바로 열기
struct TalkIntent: AppIntent {
    static var title: LocalizedStringResource = "말하기"
    static var description = IntentDescription("집 도우미를 열고 바로 들어요")
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { Router.open("talk"); return .result() }
}
struct DiaryIntent: AppIntent {
    static var title: LocalizedStringResource = "말로 일기"
    static var description = IntentDescription("오늘의 일기를 말로 적어요")
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { Router.open("diary"); return .result() }
}
struct SalimShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TalkIntent(), phrases: ["\(.applicationName) 말하기", "\(.applicationName) 불러 줘"], shortTitle: "말하기", systemImageName: "mic.fill")
        AppShortcut(intent: DiaryIntent(), phrases: ["\(.applicationName) 일기", "\(.applicationName) 일기 써 줘"], shortTitle: "말로 일기", systemImageName: "book.fill")
    }
}

/// 바로가기로 열린 방식(talk / diary)을 화면에 전달. 화면이 아직 준비 전이면 기억해 둠
@MainActor enum Router {
    static weak var main: MainViewController?
    static var launch = ""
    static func open(_ mode: String) {
        if let m = main, m.ready { m.appOpened(mode) } else { launch = mode }
    }
}
