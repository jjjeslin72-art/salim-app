#!/bin/bash
# 가상 아이폰에 설치해서 화면을 찍고 자동 점검 결과를 모은다
set -e
cd "$(dirname "$0")/.."
mkdir -p shots
ID=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices']
c=[(k,x) for k,v in d.items() if 'iOS' in k for x in v if x['name'].startswith('iPhone 1')]
c.sort(key=lambda t:[int(n) for n in t[0].split('iOS-')[1].split('-')])
print(c[-1][1]['udid'])")
xcrun simctl boot "$ID" || true
xcrun simctl bootstatus "$ID" -b
APP=$(find build/Build/Products -name Salim.app -maxdepth 3 | head -1)
xcrun simctl install "$ID" "$APP"
xcrun simctl launch "$ID" com.juya.salim; sleep 12
xcrun simctl io "$ID" screenshot shots/0-first.png
run(){ # 이름 탭 언어 js
  xcrun simctl terminate "$ID" com.juya.salim || true
  SIMCTL_CHILD_SALIM_TEST="$1" SIMCTL_CHILD_SALIM_TAB="$2" SIMCTL_CHILD_SALIM_LANG="$3" SIMCTL_CHILD_SALIM_JS="$4" xcrun simctl launch "$ID" com.juya.salim
  sleep "${5:-15}"
  xcrun simctl io "$ID" screenshot "shots/$1.png"
}
run 1-home v-home ko ""
run 2-food v-food ko ""
run 3-shop v-shop ko ""
run 4-settings v-set ko "window.scrollTo(0,1150)"
run 5-siri v-set ko "howToCall()"
run 6-privacy v-set ko "showDoc('privacy.html','개인정보처리방침')"
run 7-pt v-home pt ""
D=$(xcrun simctl get_app_container "$ID" com.juya.salim data)
cat "$D"/Documents/test-*.txt | tee shots/result.txt
grep -Eq "pending=[1-9]" shots/result.txt
for i in shots/*.png; do sips -Z 1100 "$i" >/dev/null; done
