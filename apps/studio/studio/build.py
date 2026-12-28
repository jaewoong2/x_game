
from pathlib import Path
import json, base64,re
base=Path('studio')
def data(s):return base64.b64encode(s.encode()).decode()
js=['model.js','storage.js','map.js','episode.js','ai.js','media.js','app.js','forms.js','projects.js','aipanel.js','mediapanel.js','end.js']
payload=';\n'.join((base/t).read_text() for t in js)
assert '</script' not in payload.lower()
seed=json.dumps(json.loads((base/'seed.json').read_text()),ensure_ascii=False,separators=(',',':'))
page='''<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; base-uri 'none'; connect-src 'none'; img-src data: blob:; media-src blob:; form-action 'none'; object-src 'none';">
<title>DEADFEED Studio · 사건 편집기</title>
<style>'''+(base/'ui.css').read_text()+'\\n'.replace('\\n','\n')+(base/'map.css').read_text()+'''
/* reset graph fields without touching the other writing forms */
#diagram .fm-find input[type],#diagram .fm-find input {padding:6px 8px 6px 35px;background:#f7f8fb;border-color:#e0e3ed;font-size:13px;min-height:35px;height:35px}
#diagram .fm-filter{min-height:35px}
@media(max-width:480px){.bar .btn.sq{width:28px}.bar .actionsbar{gap:2px}.bar .btn.main{font-size:12px;gap:3px;padding:5px 7px}.bar .path{gap:3px}.bar .actionsbar .btn svg{width:15px}.cut{max-width:74px}.bar .path strong{max-width:85px;overflow:hidden;text-overflow:ellipsis}.rail .menubtn{min-height:41px}.rail .navlab{padding-top:12px}.rail .brand{height:60px}}
</style>
</head>
<body>
<div class="shell">
<div id="veil"></div>
<nav id="rail" class="rail" aria-label="편집 메뉴"></nav>
<div class="stage">
<div class="bar" id="topbar"></div>
<main id="bodyArea"><p style="padding:30px">사건 원고를 여는 중입니다.</p></main>
</div>
</div>
<div role="status" id="toast" aria-live="polite"></div>
<dialog id="modal" aria-labelledby="dialogTitle"></dialog>
<noscript>내려받은 HTML 사본을 자바스크립트가 허용된 브라우저에서 열어 주세요.</noscript>
<script>
'use strict';
const SHELL64="__SHELL64__";
const DRAFT64="__DRAFT64__";
const DEMO64="'''+data(seed)+'''";
'''+payload+'''
</script>
</body>
</html>'''
assert page.count('__SHELL64__')==1 and page.count('__DRAFT64__')==1
release=page.replace('__SHELL64__',data(page)).replace('__DRAFT64__','')
(base/'public').mkdir(exist_ok=True)
(base/'public'/'index.html').write_text(release)
(base/'combined.js').write_text(release.split('<script>')[1].split('</script>')[0])
print(len(release.encode()), 'bytes')
