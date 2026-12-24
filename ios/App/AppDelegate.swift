import UIKit
import UserNotifications

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }
    // 앱을 보고 있을 때도 알림을 보여 줌
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification,
                                withCompletionHandler h: @escaping (UNNotificationPresentationOptions) -> Void) { h([.banner, .list, .sound]) }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var leftAt: Date?
    private var handled = false

    func scene(_ scene: UIScene, willConnectTo s: UISceneSession, options o: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        if let q = o.shortcutItem { Router.launch = q.type }
        let w = UIWindow(windowScene: ws)
        w.rootViewController = MainViewController()
        w.makeKeyAndVisible()
        window = w
    }
    func windowScene(_ ws: UIWindowScene, performActionFor i: UIApplicationShortcutItem, completionHandler h: @escaping (Bool) -> Void) {
        handled = true
        Router.open(i.type); h(true)
    }
    func sceneDidEnterBackground(_ s: UIScene) {
        leftAt = Date()
        (window?.rootViewController as? MainViewController)?.wentAway()
        Notifier.schedule()
    }
    func sceneDidBecomeActive(_ s: UIScene) {
        guard let left = leftAt else { return }   // 처음 켤 때는 화면이 스스로 처리
        leftAt = nil
        let m = window?.rootViewController as? MainViewController
        m?.cameBack()
        // 시리로 다시 연 경우: 설정의 '앱을 열면 바로 듣기'대로. 잠깐 다녀온 것(30초 안)은 제외
        let away = Date().timeIntervalSince(left)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if !self.handled && away > 30 { m?.appOpened("") }
            self.handled = false
        }
    }
}
