
function renderAudit(content,p){
 let a=report.active;
 const metric=(label,value,detail,cls)=>`<div class="box stack" style="gap:6px"><div class="apart"><strong>${esc(label)}</strong>${pill(value,cls)}</div><p class="smallcopy">${esc(detail)}</p></div>`;
 let issues=report.issues.slice().sort((x,y)=>Number(y.level==='error')-Number(x.level==='error'));
 content.innerHTML=heading('연결 검사','수정한 원고와 현재 켜진 장면의 이동 경로를 함께 살펴봅니다.',btn('사건 관리',()=>go('project'),'','project')+btn('흐름도 열기',()=>openFlow(),'main','flow'))+
 `<div class="stack"><div class="grid2">${metric('도달 결말',report.hits+' / '+report.ends,'활성 장면 '+a.scenes.length+'개와 선택지 '+a.choices.length+'개를 확인했어요.',report.hits===report.ends&&report.hits?'ok':'bad')}
 ${metric('진입 후 막힌 장면',report.dead+'개','첫 결말에 도달한 뒤의 다시 보기 버튼은 판정에서 제외해요.',report.dead?'bad':'ok')}</div>
 <div class="apart"><h3>원고와 경로</h3><div class="wraprow">${pill('오류 '+report.errors.length,report.errors.length?'bad':'ok')}${pill('확인 권장 '+(issues.length-report.errors.length),'warn')}</div></div>
 ${issues.length?`<div class="box listbox">${issues.map(o=>{
  let obj=o.type==='project'?p:get(p,o.type,o.id);
  let open=()=>o.type==='project'||o.type==='modules'?go('project'):edit(o.type,o.id);
  return `<div class="listrow">${pill(o.level==='error'?'오류':'검토',o.level==='error'?'bad':'warn')}<div class="grow"><b>${esc(o.msg)}</b><small>${kindsLabel[o.type]||'사건'} · ${esc(clip(titleOf(o.type,obj),70))}</small></div><div class="actionsbar">${o.type==='scenes'?btn('지도',()=>openFlow(o.id),'mini ghost','flow'):''}${btn('확인',open,'mini','edit')}</div></div>`
 }).join('')}</div>`:`<div class="notice">기본 진행의 결말과 활성 경로를 확인했습니다. 사라진 참조나 같은 관찰을 중복으로 요구하는 근거 칸이 발견되지 않았어요.</div>`}
 <div class="apart"><h3>미션별 근거</h3><small>칸 사이는 모두 필요 · 한 칸 안에서는 한 가지 선택</small></div>
 <div class="box listbox">${a.missions.map(m=>`<div class="listrow"><div class="grow"><b>${esc(m.title)} ${pill(m.kind==='main'?'본편':'선택','purple')}</b>${m.slots.map(s=>`<p class="smallcopy">${esc(s.label)} · ${s.options.map(c=>nameLink('clues',c)).join(' 또는 ')||'후보 없음'}</p>`).join('')}<small>${m.slots.length}칸 · 서로 다른 관찰 ${unique(m.slots.flatMap(s=>s.options.map(k=>get(p,'clues',k)?.origin))).length}개</small></div>${btn('수정',()=>edit('missions',m.id),'mini','edit')}</div>`).join('')||'<div class="listrow">등록한 미션이 없습니다.</div>'}</div>
 <section class="box stack"><div class="apart"><h3>모듈 조합 검사</h3>${btn('조합 비교',testCombos,'tone','audit')}</div><small>선택 모듈을 켜고 끌 때 이동 경로가 유지되는지 확인합니다. 최대 6개 모듈까지 모든 조합을 비교할 수 있어요. 나머지 경우는 현재 상태에서 하나씩 전환합니다.</small><div id="combo"></div></section>
 <p class="smallcopy">형식과 참조, 장면 도달 여부, 일부 순환 및 독립 출처 조건을 확인합니다. 이야기의 모순, 인물의 지식 범위, 실제 대화로 자료를 획득할 수 있는지, 게임의 모든 상태와 결말은 별도 플레이 검토가 필요합니다.</p></div>`;
 function testCombos(){
  let mods=p.modules.filter(x=>x.id!=='core'),all=mods.length<=6,out=[];
  for(let i=0;i<(all?2**mods.length:mods.length+1);i++){
   let q=clone(p);mods.forEach((x,j)=>get(q,'modules',x.id).enabled=all?!!(i&(1<<j)):i===j+1?!x.enabled:x.enabled);
   let r=audit(q),title=all?(q.modules.filter(x=>x.enabled&&x.id!=='core').map(x=>x.title).join(' + ')||'기본 진행만'):i?'전환 · '+mods[i-1].title:'현재 설정';
   out.push(`<div class="listrow"><div class="grow"><b>${esc(title)}</b><small>장면 ${r.active.scenes.length} · 선택지 ${r.active.choices.length} · 결말 ${r.hits}/${r.ends} · 막힘 ${r.dead}개</small>${r.errors[0]?`<small>${esc(r.errors[0].msg)}</small>`:''}</div>${pill(r.errors.length?'오류 '+r.errors.length:'통과',r.errors.length?'bad':'ok')}</div>`)
  }
  $('combo').innerHTML=out.join('')
 }
}
function renderHelp(el){
 const tour=[
 ['flow','원고를 한눈에 읽기','흐름도에서 장면을 누르면 선택지 문구와 도착 장면, 연결된 글과 DM이 열립니다. 검색창으로 이름이나 문장을 찾고, 지도를 끌거나 배율을 바꾸세요. 장면을 누른 다음 지도에서 연결을 선택하면 두 번째로 고른 장면이 목적지가 됩니다. 지도 저장은 현재 켜진 모듈의 전체 지도를 확대 가능한 SVG로 내보냅니다.'],
 ['project','사건 단위로 시작하기','기존 사건을 복제하거나 새 사건을 만드세요. 시작과 마침 사이에 새 장면을 넣을 때는 들어오는 선택지와 나가는 선택지를 함께 추가할 수 있어요. 모듈을 끄면 원고는 보관되고 흐름도에서만 빠집니다.'],
 ['posts','등장인물과 증언 연결하기','인물과 계정을 먼저 만들고 게시글이나 답글을 씁니다. 공유 계정은 실제 작성자를 따로 적으세요. DM에서는 필요한 첨부, 자료가 부족할 때의 답변, 공개해도 되는 요약을 구분합니다.'],
 ['missions','단서와 미션 구성하기','게시글, 장면 또는 비공개 DM을 단서의 출처로 고르세요. 같은 관찰을 재전달한 자료는 묶어 주세요. 미션에서 근거 칸마다 후보를 고르고 성공과 재시도 장면을 정합니다. 이 두 장면은 작가용 판정 계획이며 선택지를 대신하지 않습니다.'],
 ['ai','AI에 맡길 작업 정하기','AI 초안에서 원고의 범위와 할 일을 고른 뒤 요청문을 복사하세요. 사용하는 AI에 요청문을 전달하고 답변 전체를 붙여 넣습니다. 적용 전 변경점을 검토하세요. 미리 만든 예시로도 연습할 수 있습니다.'],
 ['audit','지우거나 되돌리기','항목의 휴지통 버튼을 누르면 영향을 받는 원고를 볼 수 있어요. 사용 중인 자료는 대체 항목을 정하거나 기존 연결을 먼저 수정하세요. 편집 중 생긴 막힘은 연결 검사에서 확인하고 상단 화살표로 되돌릴 수 있습니다.']
 ];
 el.innerHTML=heading('사용 안내','기획자와 작가를 위한 오프라인 편집기입니다. 이 작업본에는 사건의 정답이 들어 있습니다.',btn('파일 관리',fileBox,'main','project'))+
 `<div class="stack"><div class="notice"><b>다음에도 이어서 편집하려면 ‘작업본 저장’을 누르세요.</b><p>다운로드한 HTML 사본을 열면 편집을 계속할 수 있어요. 작업 중인 사건과 숨긴 사건도 들어갑니다. 같은 브라우저의 최근 임시 저장은 파일 관리에서 별도 사본으로 복구할 수 있어요. 브라우저 설정에 따라 임시 저장은 지원되지 않을 수 있습니다.</p></div>
 <div class="grid2">${tour.map(([k,t,d],i)=>`<section class="box stack"><div class="row"><span class="stepnum">${i+1}</span><h3>${t}</h3></div><p class="cardbody">${d}</p><div>${btn(pageNames[k]+' 열기',()=>go(k),'mini tone',k)}</div></section>`).join('')}</div>
 <section class="box stack"><h3>검토용 예제와 적용 범위</h3><p>〈사라진 DJ〉의 장면과 선택지는 기획 키트 1.1과 〈들리면 두 번〉 체험판을 따릅니다. 인물 소개, 장면 설명, 일부 계정·시각·힌트는 편집을 보여 주기 위해 각색했습니다. 체험판의 두 결말을 기준으로 이동을 확인합니다.</p>
 <p>이 편집기는 원고를 로컬에서 다룹니다. 서버 발행, 모델 호출, 게임 플레이, 클라우드 저장은 포함하지 않습니다. AI 요청문은 직접 전달하기 전에 비밀이나 실제 인물 정보가 없는지 확인하세요. 작업본과 사건 원고에는 비공개 내용도 포함되므로 제작진 안에서 다루세요.</p>
 <div>${btn('이 브라우저의 임시 저장 지우기',()=>modal('임시 저장을 지울까요?','<p>다운로드한 파일과 현재 편집 중인 원고는 그대로 둡니다. 이 브라우저에서 복구할 수 있는 임시 저장만 지웁니다.</p>','임시 저장 삭제',()=>{localStorage.removeItem('deadfeed:studio:v2:recover');saveNote='임시 저장 삭제됨';render();toast('최근 임시 저장을 지웠어요.')},'',true),'mini danger','trash')}</div></section></div>`
}
$('veil').onclick=()=>document.body.classList.remove('menuopen');
document.addEventListener('keydown',e=>{
 if(e.key==='Escape')document.body.classList.remove('menuopen');
 if($('modal').open||!(e.ctrlKey||e.metaKey))return;
 const k=e.key.toLowerCase();
 if(k==='s'){e.preventDefault();saveCopy();return}
 if(['INPUT','TEXTAREA','SELECT'].includes(e.target.tagName))return;
 if(k==='z'||k==='y'){e.preventDefault();historyMove(k==='z'&&!e.shiftKey)}
});
window.addEventListener('beforeunload',e=>{if(dirty){e.preventDefault();e.returnValue=''}});
verifyWork(workspace);
if(DRAFT64)saveNote='저장본 열림';
render();
