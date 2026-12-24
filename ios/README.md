# 집 도우미 — 아이폰 앱

안드로이드 앱의 화면(`app/src/main/assets/index.html`)을 그대로 쓰고, 핸드폰 기능만 아이폰용(Swift)으로 새로 만들었습니다.
화면을 고치면 두 앱에 같이 반영됩니다. (`Tools/prepare.py`가 아이폰에 맞는 문구로 바꿔 줍니다.)

- 말 듣기 `Voice.swift` · 매일 알림 `Notifier.swift` · 알람음 `Tones.swift`
- 영수증 QR `QRScanner.swift`, `Nfce.swift` · 시리 `Shortcuts.swift` · 화면 연결 `MainViewController.swift`

## 안드로이드와 다른 점
- 알림은 앱을 연 날부터 30일 치를 미리 예약합니다. 30일 넘게 앱을 안 열면 알림이 멈춥니다.
- 집중 모드(방해 금지)를 무시하고 울릴 수 없습니다.
- 홈 화면 아이콘 만들기 대신 시리와 단축어를 씁니다.

## 만들기
- `아이폰 앱 만들어 보기`: 가상 아이폰에서 켜 보고 화면을 `iphone-shots` 브랜치에 남깁니다.
- `아이폰 앱을 TestFlight로 보내기`: 애플 개발자 등록과 비밀값 4개가 필요합니다. (파일 안에 설명)
