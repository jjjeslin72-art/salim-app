#!/usr/bin/env python3
"""안드로이드 앱의 화면(index.html)을 그대로 가져와 아이폰에 맞게 몇 군데만 바꿔 ios/Web 에 만든다.
바꿀 곳을 못 찾으면 멈춘다 (화면이 바뀌었는데 모르고 넘어가지 않게)."""
import pathlib, re, sys
ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC, OUT = ROOT/"app/src/main/assets", ROOT/"ios/Web"
OUT.mkdir(exist_ok=True)
h = (SRC/"index.html").read_text("utf-8")

def sub(old, new):
    global h
    if h.count(old) != 1: sys.exit(f"바꿀 곳이 {h.count(old)}군데: {old[:70]}")
    h = h.replace(old, new)

def between(start, end, new):
    global h
    i = h.find(start); j = h.find(end, i)
    if i < 0 or j < 0 or h.count(start) != 1: sys.exit(f"구간을 못 찾음: {start[:70]}")
    h = h[:i] + new + h[j:]

# 아이폰 WebView 에서 멈추지 않는 로그인 준비 방식 (팝업 로그인 부품을 안 부름)
sub("const { getAuth, signInAnonymously }", "const { initializeAuth, indexedDBLocalPersistence, browserLocalPersistence, signInAnonymously }")
sub("const auth = getAuth(app), fs", "const auth = initializeAuth(app, { persistence: [indexedDBLocalPersistence, browserLocalPersistence] }), fs")

# 부르는 법: 구글 → 시리
sub('Diga &quot;Ok Google, abrir Ajudante da Casa&quot; (ou o nome, depois de configurar) e ela já escuta.', 'Diga &quot;E aí Siri, abrir Ajudante da Casa&quot; e ela já escuta.')
sub('"오케이 구글, 집 도우미 열어 줘"(설정하면 "오케이 구글, 이름")라고 하면 바로 들어요.', '"시리야, 집 도우미 열어 줘"라고 하면 바로 들어요.')
sub('''<button class="btn-ghost" id="hPin">📌 ${L(`'${esc(nm)}' 아이콘 만들기`,`Criar ícone '${esc(nm)}'`)}</button>''', "")
between("function howToCall(){", 'document.addEventListener("click",e=>{\n  if(e.target.closest("#hSave"))', '''function howToCall(){
  const call=esc(helperName());
  openModal(`<h3>🗣️ ${L("시리로 부르기","Chamar pela Siri")}</h3>
  <p>${L('<b>"시리야, 집 도우미 열어 줘"</b>라고 하면 앱이 열리고 바로 들어요.','Diga <b>"E aí Siri, abrir Ajudante da Casa"</b> e o app abre escutando.')}</p>
  <p class="muted">${L(`'${call}'(으)로 부르고 싶으면:`,`Para chamar de '${call}':`)}</p>
  <div class="kstep" style="background:#fff;border:1px solid var(--line);border-radius:14px;padding:12px">
  ${L(`1. 아이폰의 <b>단축어</b> 앱 열기<br>2. <b>＋</b> → <b>집 도우미</b> 검색 → <b>말하기</b> 선택<br>3. 위쪽 이름을 <b>${call}</b>(으)로 바꾸기<br>4. <b>완료</b>`,
     `1. Abra o app <b>Atalhos</b><br>2. <b>＋</b> → procure <b>Ajudante da Casa</b> → <b>Falar</b><br>3. Mude o nome para <b>${call}</b><br>4. <b>OK</b>`)}</div>
  <p class="muted">${L(`이제 <b>"시리야, ${call}"</b> 하면 돼요. 단축어에서 홈 화면 아이콘도 만들 수 있어요.`,`Agora diga <b>"E aí Siri, ${call}"</b>. Também dá para criar um ícone na Tela de Início.`)}</p>
  <button class="btn-ghost full" id="mCancel">${L("닫기","Fechar")}</button>`);
  $("mCancel").onclick=closeModal;
}
''')
sub(r'(오케이\\s*구글|헤이\\s*구글|ok\\s*google)?', r'(시리야|헤이\\s*시리|e\\s*a[ií]\\s*siri|hey\\s*siri)?')

# 아이폰은 앱이 집중 모드(방해 금지)를 무시할 수 없음 → 그 선택은 빼고 안내만
between('<label class="f">${L("핸드폰이 \'방해 금지 모드\'일 때"', '`;\n  const v=$("aVol")', '<p class="muted" style="margin:10px 0 0">${L("아이폰의 집중 모드(방해 금지)가 켜져 있으면 조용히 와요.","No modo Foco do iPhone, o aviso chega em silêncio.")}</p>')

# 아이폰은 버튼 글자가 기본으로 파란색이라 원래 글자색으로
sub("<style>\n  :root{", "<style>\n  button{color:var(--ink)}\n  :root{")
# 알림 허용은 첫 안내를 읽고 시작을 누른 다음에 물어봄
sub("const done=c=>{local.aiConsent=c;local.welcomed=true;saveLocal();closeModal();renderPriv();};", "const done=c=>{local.aiConsent=c;local.welcomed=true;saveLocal();closeModal();renderPriv();if(APP)Android.askNotify();};")

# 문서는 앱 안에 넣어 둔 것을 보여 줌
sub('<iframe src="${file}#${local.lang}"', '<iframe id="docFrame"')
sub('$("mCancel").onclick=closeModal; $("dWeb").onclick=()=>openUrl(file', '$("docFrame").srcdoc=(window.__DOCS[file]||"").replace("__LANG__",local.lang); $("mCancel").onclick=closeModal; $("dWeb").onclick=()=>openUrl(file')
(OUT/"index.html").write_text(h, "utf-8")

p = (SRC/"privacy.html").read_text("utf-8")
old = 'var pt=location.hash.indexOf("pt")>=0;'
if p.count(old) != 1: sys.exit("privacy.html 이 바뀌었어요")
(OUT/"privacy.html").write_text(p.replace(old, 'var pt=(location.hash||"#__LANG__").indexOf("pt")>=0;')
    .replace("핸드폰의 음성 인식(구글)이 해요", "아이폰의 음성 인식(애플)이 해요")
    .replace("feito pelo serviço do celular (Google)", "feito pelo iPhone (Apple)")
    .replace("위 기능을 위해 Google(음성 인식, Gemini, Firebase)에만 전달돼요. Google 서버는", "위 기능을 위해 Apple(음성 인식)과 Google(Gemini, Firebase)에만 전달돼요. 서버는")
    .replace("Só o Google recebe dados para as funções acima", "Só a Apple (fala) e o Google (Gemini, Firebase) recebem dados para as funções acima")
    .replace("Google Play 앱 페이지", "앱스토어 앱 페이지").replace("página do app no Google Play", "página do app na App Store"), "utf-8")
l = (SRC/"licenses.html").read_text("utf-8")
l = re.sub(r"<h2>AndroidX WebKit</h2><p>.*?</p>\n", "", l)
l = re.sub(r"<h2>Google Play services Code Scanner.*?</p>\n", "", l)
l = l.replace("Google, Gemini, Firebase, Google Home e Google Play são", "Google, Gemini e Firebase são")
if "Android" in l or "Play" in l: sys.exit("licenses.html 확인 필요")
(OUT/"licenses.html").write_text(l, "utf-8")
for name in ("index.html","privacy.html"):
    t = (OUT/name).read_text("utf-8")
    for w in ("오케이 구글","Ok Google","Google Home","Google Play"):
        if w in t: print("남은 말:", name, w, [t[max(0,m.start()-60):m.start()+60] for m in re.finditer(w,t)][:2])
print("ios/Web 준비 끝")
