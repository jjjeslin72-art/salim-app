# 출시용 서명 (업로드 키)

- `juya-upload.jks` — Google Play 업로드 키 (별칭 `upload`). 노래방 K(karaoke-mic)와 **같은 업로드 키**를 씀
  (같은 개발자 계정 Kyoung Hwan Kim). 비밀번호는 저장소에 없음 — 주야님이 따로 보관.
- GitHub Actions는 비밀값 `UPLOAD_PASSWORD`(노래방 K와 같은 비밀번호)로 스토어용 .aab에 자동 서명한다.
- 스토어용 파일은 직접 실행(workflow_dispatch)했을 때만 만들어지고, Releases의 `STORE-ONLY-SalimAlimi-번호.aab`로 올라간다.
- Play 앱 서명(구글이 진짜 앱 서명 키 보관)을 켜 두면, 이 키를 잃어버려도 Play Console에서 업로드 키 재설정을 할 수 있다.

SHA-256 지문: 06:09:76:18:44:7B:54:3D:66:5E:C8:84:B3:70:22:96:4E:8B:AE:14:2F:46:E7:1E:AC:67:5F:DD:25:BC:D9:66
