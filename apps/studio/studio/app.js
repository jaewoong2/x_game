
const $=id=>document.getElementById(id),esc=s=>String(s??'').replace(/[&<>"']/g,t=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[t])),clip=(v,n=46)=>String(v??'').length>n?String(v).slice(0,n)+'…':String(v??'');
const paths={
 media:'M3 4h18v16H3zM3 17l6-6 4 4 3-3 5 5M16 8h1',
 flow:'M5 8V3h14v5ZM3 16h7v5H3Zm11 0h7v5h-7ZM12 8v4M6 16v-4h12v4',
 scenes:'M3 4h18v16H3zM3 9h18M8 4v5M16 4v5m-6 3 5 2.5-5 2.5Z',
 choices:'M6 20V4m0 0-3 3m3-3 3 3M6 17q0-6 6-6h8m0 0-4-4m4 4-4 4',
 people:'M14 8a4 4 0 1 1-8 0 4 4 0 1 1 8 0ZM3 21v-2c0-6 14-6 14 0v2M17 5q6 3 0 6m2 4q3 1 3 5',
 posts:'M4 3h16v18H4zM8 8h8m-8 4h8m-8 4h5',
 dms:'M21 12a9 9 0 0 1-13 8l-5 1 1-5A9 9 0 1 1 21 12ZM8 10h8m-8 4h5',
 clues:'M10 4h4l1 3 4 1 2 4-9 9-9-9 2-4 4-1ZM3 12h18m-12 0 3 9 3-9-3-4Z',
 missions:'M20 11v1a8.5 8.5 0 1 1-7-8M16 12a4 4 0 1 1-4-4m0 4 6-6m0 0V3l3-1v4h-3Z',
 audit:'M21 11v1A9 9 0 1 1 16 4m-8 8 3 3 10-10',
 help:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0ZM9 9c0-4 6-4 6 0 0 2-3 2-3 5m0 3h.01',
 ai:'M10 5c1 7 2 8 9 9-7 1-8 2-9 8-1-6-2-7-8-8 6-1 7-2 8-9Zm8-4c.5 3 1 4 4 4-3 .6-3.5 1-4 4-.6-3-1-3.5-4-4 3-.6 3.5-1 4-4Z',
 project:'M2 5h8l2 3h10v12H2zM2 11h20',plus:'M12 5v14M5 12h14',close:'M6 6l12 12M6 18 18 6',menu:'M3 6h18M3 12h18M3 18h18',chev:'m9 5 7 7-7 7',down:'m5 9 7 7 7-7',edit:'m5 15 12-12 4 4L9 19l-6 2Zm10-10 4 4',
 trash:'M4 6h16M9 6V3h6v3M6 7l1 14h10l1-14m-8 3v7m4-7v7',save:'M12 3v12m-5-5 5 5 5-5M4 16v5h16v-5',
 undo:'M8 4 3 9l5 5M3 9h11c9 0 9 11 0 11h-3',redo:'M16 4l5 5-5 5m5-5H10c-9 0-9 11 0 11h3',
 search:'M17 10.5a6.5 6.5 0 1 1-13 0 6.5 6.5 0 1 1 13 0ZM15 15l6 6',
 copy:'M9 9h12v12H9zM5 15H3V3h12v2',check:'M4 13l5 5L20 6',x:'M12 3 2 21h20ZM12 10v4m0 3v.1',
 pin:'M6 3h12v18l-6-4-6 4z',load:'M12 15V3m-5 5 5-5 5 5M4 16v5h16v-5',back:'M20 12H4m6-6-6 6 6 6',more:'M5 12h.2m6.8 0h.2m6.8 0h.2'
};
const I=(k,n=17)=>`<svg class="icon" aria-hidden="true" width="${n}" height="${n}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.8"><path d="${paths[k]||paths.posts}"/></svg>`;
const pill=(label,color='')=>`<span class="pill ${color}">${esc(label)}</span>`;
let toolsIndex=0,cb=new Map(),toastTimer;
function hook(fn){let key='c'+(++toolsIndex);cb.set(key,fn);return `data-run="${key}"`}
const btn=(text,fn,cls='',icon='',attr='')=>`<button type="button" class="btn ${cls}" ${hook(fn)} ${attr}>${icon?I(icon,cls.includes('mini')?14:16):''}${esc(text)}</button>`;
const ib=(text,fn,k,disabled=false,cls='ghost')=>btn('',fn,'sq '+cls,k,`title="${esc(text)}" aria-label="${esc(text)}" ${disabled?'disabled':''}`);
const opt=(id,name,sel)=>`<option value="${esc(id)}" ${id===sel?'selected':''}>${esc(name)}</option>`;
const byName=(t,id,p=current())=>titleOf(t,get(p,t,id));
const nameLink=(t,id,title='')=>`<button type="button" class="link" ${hook(()=>edit(t,id))}>${esc(title||byName(t,id))}</button>`;
const options=(p,t,sel,empty='선택하세요',except='',filter=null)=>opt('',empty,sel)+p[t].filter(o=>o.id!==except&&(!filter||filter(o))).map(o=>opt(o.id,caption(p,t,o),sel)).join('');
function caption(p,t,o){
 let body=clip(titleOf(t,o),46),prefix=t==='scenes'?String(p.scenes.indexOf(o)+1).padStart(2,'0')+'  ·  ':t==='posts'?byName('people',o.author,p)+'  ·  ':t==='dms'?byName('people',o.person,p)+'  ·  ':t==='choices'?byName('scenes',o.from,p)+'  ·  ':'';
 return prefix+body
}
document.addEventListener('click',e=>{let b=e.target.closest('[data-run]');if(!b||b.disabled)return;let fn=cb.get(b.dataset.run);if(fn){e.preventDefault();try{let x=fn(e);if(x?.catch)x.catch(failUI)}catch(err){failUI(err)}}});
function failUI(err){if($('modal').open&&$('error'))$('error').textContent=err.message;else toast(err.message)}
function toast(msg){clearTimeout(toastTimer);$('toast').textContent=msg;toastTimer=setTimeout(()=>$('toast').textContent='',3700)}
function closeBox(){if($('modal').open)$('modal').close()}
function modal(h,body,label,fn,extra='',danger=false){
 let dlg=$('modal');dlg.innerHTML=`<form id="editform"><div class="dhead apart"><h2 id="dialogTitle">${esc(h)}</h2>${ib('닫기',closeBox,'close')}</div><div class="dbody stack">${body}</div><div id="error" role="alert"></div><div class="dfoot apart"><div class="actionsbar">${extra}</div><div class="actionsbar">${btn(label?'취소':'닫기',closeBox,'ghost')}${label?`<button type="submit" class="btn ${danger?'danger':'main'}">${esc(label)}</button>`:''}</div></div></form>`;
 $('editform').onsubmit=e=>{e.preventDefault();try{fn?.()}catch(err){failUI(err)}};if(!dlg.open)dlg.showModal();dlg.querySelector('.dbody').scrollTop=0
}
const raw64=s=>new TextDecoder().decode(Uint8Array.from(atob(s),x=>x.charCodeAt(0)));
const to64=s=>{const buf=new TextEncoder().encode(s);let out='';for(let i=0;i<buf.length;i+=8192)out+=String.fromCharCode(...buf.subarray(i,i+8192));return btoa(out)};
const DEMO=JSON.parse(raw64(DEMO64));
let workspace=DRAFT64?JSON.parse(raw64(DRAFT64)):{cases:[{p:clone(DEMO),hidden:false,rev:1}],focus:DEMO.id};
const currentEntry=()=>workspace.cases.find(a=>a.p.id===workspace.focus),current=()=>currentEntry().p;
let tab='flow',focused='',filters={q:'',module:'',scene:'',inactive:false},report,saveNote='원본 열림',aiFocus=null,undoList=[],redoList=[],dirty=false;
function verifyWork(w){
 if(!w||!Array.isArray(w.cases)||!w.cases.length||w.cases.length>100)throw Error('작업본의 사건 목록을 확인해 주세요.');
 for(let x of w.cases){checkShape(x.p);if(x.media!==undefined)Media.validate(x.media);if(!Number.isSafeInteger(x.rev)||x.rev<1||typeof x.hidden!=='boolean')throw Error('작업본의 수정 번호나 상태가 올바르지 않습니다.')}
 if(new Set(w.cases.map(x=>x.p.id)).size!==w.cases.length||!w.cases.some(x=>x.p.id===w.focus))throw Error('사건 이름표 또는 현재 사건을 확인하세요.');
}
function checkpoint(){let x=clone(workspace);undoList.push(x);if(undoList.length>35)undoList.shift();redoList=[]}
function persist(){
 dirty=true;saveNote='저장 필요';
 try{localStorage.setItem('deadfeed:studio:v2:recover',JSON.stringify({at:Date.now(),workspace}));saveNote='임시 저장됨'}catch(e){}
}
function recover(){try{let d=JSON.parse(localStorage.getItem('deadfeed:studio:v2:recover'));if(!d)return null;verifyWork(d.workspace);return d}catch(e){return null}}
function changeWork(next,info,nextTab=tab){
 verifyWork(next);checkpoint();let old=workspace.focus;workspace=next;if(old!==workspace.focus){focused='';clearFilters();aiFocus=null}
 persist();tab=nextTab;render();toast(info)
}
function saveProject(p,info,nextTab=tab){
 checkShape(p);let copy=clone(workspace),entry=copy.cases.find(x=>x.p.id===copy.focus);entry.p=p;entry.rev++;
 if(nextTab==='ai'){aiFocus=null;nextTab='audit'}
 changeWork(copy,info,nextTab)
}
function historyMove(back){
 let src=back?undoList:redoList,dst=back?redoList:undoList;if(!src.length)return;
 let other=src.pop();for(let x of other.cases){let newer=workspace.cases.find(a=>a.p.id===x.p.id);x.rev=Math.max(x.rev,newer?.rev||0)+1}
 dst.push(workspace);workspace=other;focused='';aiFocus=null;clearFilters();persist();render();toast(back?'변경을 되돌렸어요.':'변경을 다시 적용했어요.')
}
function clearFilters(){filters={q:'',module:'',scene:'',inactive:false}}
function go(dest,options={}){
 if(tab==='ai'&&dest!=='ai')aiFocus=null;
 clearFilters();Object.assign(filters,options);tab=dest;render();window.scrollTo(0,0)
}
function openFlow(id=''){focused=id;go('flow')}
function menuItem(t,n,hi=false){return `<button type="button" class="menubtn ${tab===t?'selected':''}" ${hook(()=>go(t))} ${tab===t?'aria-current="page"':''}>${I(t,18)}<span class="grow">${pageNames[t]}</span>${n!==undefined?`<em class="${hi?'red':''}">${n}</em>`:''}</button>`}
function heading(title,body,tools=''){return `<header class="heading apart"><div><h1>${esc(title)}</h1>${body?`<p>${esc(body)}</p>`:''}</div><div class="actionsbar">${tools}</div></header>`}
function render(){
 closeBox();document.body.classList.remove('menuopen');window.FlowMap.destroy();cb.clear();
 let p=current();report=audit(p);let a=report.active,errorCount=report.errors.length;
 $('rail').innerHTML=`<div class="brand"><span class="mark"><svg width="23" height="23" viewBox="0 0 28 28" fill="none"><path d="M4 5h9a9 9 0 0 1 0 18H4M2 14h6l3-5 4 10 3-5h7" stroke="white" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round"/></svg></span><div>DEADFEED<small>STUDIO  /  2.0</small></div></div>
 <button class="projectbox row" ${hook(()=>go('project'))}><span class="grow"><small>편집 중인 사건</small><b>${esc(p.title)}</b></span>${I('down',16)}</button>
 <div class="navlab">구성</div>${menuItem('flow')}${menuItem('scenes',a.scenes.length)}${menuItem('choices',a.choices.length)}
 <div class="navlab">원고</div>${['people','posts','dms','clues','missions'].map(t=>menuItem(t,a[t].length)).join('')}
 <div class="navlab">제작 도구</div>${menuItem('ai')}${menuItem('media')}${menuItem('audit',errorCount?errorCount:'',!!errorCount)}${menuItem('project')}
 <div class="between"></div><div class="railfoot">${menuItem('help')}</div>`;
 $('topbar').innerHTML=`<div class="path row">${ib('메뉴 열기',()=>document.body.classList.add('menuopen'),'menu',false,'ghost narrow')}<span class="cut">${esc(p.title)}</span><span class="chev">${I('chev',13)}</span><strong>${pageNames[tab]}</strong></div>
 <div class="actionsbar"><span class="saveState">${I('audit',15)}　${esc(saveNote)}  ·  r${currentEntry().rev}</span>
 ${ib('되돌리기',()=>historyMove(true),'undo',!undoList.length)}${ib('다시 실행',()=>historyMove(false),'redo',!redoList.length)}<span class="sep"></span>
 ${ib('불러오기 및 내보내기',fileBox,'project',false,'')}${btn('작업본 저장',saveCopy,'main','save')}</div>`;
 let content=$('bodyArea');content.className=tab==='flow'?'flowArea':'';
 if(tab==='flow'){
  content.innerHTML=heading('전체 흐름도',`장면 ${a.scenes.length}개  ·  선택지 ${a.choices.length}개  ·  도달 결말 ${report.hits}/${report.ends}개`,
  `<button type="button" class="health ${errorCount?'badbg':'okbg'}" ${hook(()=>go('audit'))}>${I(errorCount?'x':'check',15)}${errorCount?'확인할 연결 '+errorCount+'건':'연결 이상 없음'}</button>`+btn('지도 저장',()=>projDownload(p.id+'-flow.svg',new Blob([window.FlowMap.diagram(a)],{type:'image/svg+xml;charset=utf-8'})),'','save')+btn('AI 초안',()=>go('ai'),'tone wide','ai')+btn('장면 추가',()=>edit('scenes'),'main','plus'))+'<div id="diagram"></div>';
  let f=focused&&get(a,'scenes',focused)?focused:'';
  window.FlowMap.mount($('diagram'),a,{selected:f,select:id=>focused=id,editScene:id=>edit('scenes',id),editChoice:id=>edit('choices',id),openLinked:(t,id)=>edit(t,id),editMission:id=>edit('missions',id),addChoice:(from,to)=>edit('choices','',{from,to:to||''}),addScene:from=>edit('scenes','',{connect:from||''})});
 }else if(tab==='project')renderProjects(content,p);
 else if(tab==='audit')renderAudit(content,p);
 else if(tab==='ai')renderAI(content,p);
 else if(tab==='media')renderMedia(content,p);
 else if(tab==='help')renderHelp(content);
 else renderList(content,p)
}
function listField(t,o){return t==='scenes'?o.id:t==='choices'?o.from:o.scene}
function renderList(content,p){
 let t=tab,notes={posts:'피드에 보이는 계정과 실제 작성자를 구분합니다. 답글은 원글을 골라 연결하세요.',people:'말투와 아는 사실, 숨기는 정보를 인물별로 관리합니다.',dms:'상대와 첨부 조건에 따라 답변과 공개 가능한 요약을 따로 적습니다.',clues:'한 관찰에서 나온 다른 자료는 같은 원출처로 묶습니다.',missions:'근거 칸과 허용 자료, 선행 미션, 성공과 재시도 장면을 정합니다.',scenes:'장면을 선택해 연결된 선택지와 원고를 확인하세요.',choices:'출발 장면과 도착 장면을 골라 순서를 바꿉니다.'};
 content.innerHTML=heading(pageNames[t],notes[t],btn('AI 초안',()=>aiOpen(t,''),'tone','ai')+btn(labels[t]+' 추가',()=>edit(t,'',{scene:filters.scene,from:t==='choices'?filters.scene:undefined,module:filters.module}),'main','plus'))+
 `<div class="filter"><div class="finder">${I('search',17)}<input id="find" type="search" aria-label="원고 검색" value="${esc(filters.q)}" placeholder="이름이나 문장으로 검색"></div>
 ${t!=='people'?`<select id="byScene" aria-label="장면별 보기">${options(p,'scenes',filters.scene,'모든 장면')}</select>`:''}
 <select id="byModule" aria-label="모듈별 보기">${options(p,'modules',filters.module,'모든 모듈')}</select>
 <label class="checklabel"><input type="checkbox" id="inactive" ${filters.inactive?'checked':''}>꺼진 모듈 포함</label><small id="num"></small></div>
 <div id="results"></div>`;
 function update(){
  filters={q:$('find').value,module:$('byModule').value,scene:$('byScene')?.value||'',inactive:$('inactive').checked};
  let items=p[t].filter(o=>(get(p,'modules',o.module)?.enabled||filters.inactive)&&(!filters.module||filters.module===o.module)&&(!filters.scene||filters.scene===listField(t,o))&&(!filters.q||[...Object.values(o),...refs(t,o).map(r=>byName(r.to,r.id))].join(' ').toLowerCase().includes(filters.q.toLowerCase())));
  if(t==='choices')items.sort((x,y)=>p.scenes.findIndex(v=>v.id===x.from)-p.scenes.findIndex(v=>v.id===y.from)||x.order-y.order);
  $('num').textContent=items.length+'개 표시';let lists=['scenes','choices'].includes(t);
  $('results').className=lists?'box listbox':'cards';
  $('results').innerHTML=items.length?items.map(o=>rowView(t,o,p)).join(''):`<div class="empty">${I(t,28)}<h3>표시할 ${labels[t]} 항목이 없어요</h3><p class="subtle">새 항목을 만들거나 필터를 바꿔 보세요.</p>${btn(labels[t]+' 추가',()=>edit(t),'main','plus')}</div>`
 }
 $('find').oninput=update;for(let id of ['inactive','byScene','byModule'])if($(id))$(id).onchange=update;update()
}
function avatar(p,o){let i=p.people.indexOf(o);return `<span class="dot f${Math.abs(i)%6}">${esc(o?.name?.slice(-2)||'?')}</span>`}
function rowView(t,o,p){
 let em=get(p,'modules',o.module),aid=t==='posts'?o.author:o.person,actor=get(p,'people',aid),sid=listField(t,o);
 const jump=sid?btn('흐름도',()=>openFlow(sid),'mini ghost','flow'):'';
 const acts=ib('AI로 다듬기',()=>aiOpen(t,o.id),'ai')+ib('삭제 및 연결 확인',()=>deleteBox(t,o.id),'trash')+btn('수정',()=>edit(t,o.id),'mini','edit');
 let badge=!em?.enabled?pill('꺼짐','warn'):o.module==='core'?'':pill(em.title,'purple');
 let name=nameLink(t,o.id),cls=em?.enabled?'':' dimmed',header='';
 if(t==='scenes'||t==='choices'){
  let primary=t==='scenes',list=primary?p.choices.filter(c=>c.from===o.id):[];
  return `<div class="listrow${cls}"><div class="row grow"><span class="dot ${o.kind==='ending'?'f1':'f0'}">${primary?String(p.scenes.indexOf(o)+1).padStart(2,'0'):o.order}</span><div class="grow"><b>${name} ${badge}</b><small>${primary?(p.start===o.id?'시작 장면 · ':o.kind==='ending'?'결말 · ':'')+'선택지 '+list.length+'개　'+esc(clip(o.body,45)):esc(byName('scenes',o.from)+' → '+byName('scenes',o.to)+'　·　'+actions[o.action])}</small></div></div><div class="actionsbar">${primary?ib('선택지 추가',()=>edit('choices','',{from:o.id}),'plus'):''}${jump}${acts}</div></div>`
 }
 let body='';
 if(['posts','dms','people'].includes(t)){
  let r=t==='people'?o:actor;
  header=`<div class="row">${avatar(p,r)}<div class="grow"><h3>${t==='people'?name:esc(r?.name||'상대 미지정')}</h3><small>${esc(r?.handle)} ${t==='posts'?esc(o.time):t==='people'?esc(clip(r?.role,27)):'· 개인 메시지'}</small></div>${badge}</div>`;
  if(t==='posts')body=`<div class="cardbody blurb">${o.parent?pill('답글','purple')+' ':''}${esc(o.body)}</div><small>${esc(byName('scenes',o.scene))}${o.writer?' · 실제 작성자 '+esc(byName('people',o.writer)):''}</small>`;
  if(t==='people')body=`<div class="cardbody blurb soft">${esc(o.voice||'아직 정해진 말투가 없어요.')}</div><div class="wraprow">${pill('글 '+p.posts.filter(x=>x.author===o.id||x.writer===o.id).length)}${pill('DM '+p.dms.filter(x=>x.person===o.id).length)}${o.secret?pill('비밀 설정','purple'):''}</div>`;
  if(t==='dms')body=`<div class="chat me">${esc(clip(o.question,130))}</div><div class="chat">${esc(clip(o.reply,160))}</div><small>${o.needs.length?'필요한 첨부 '+o.needs.length+'개':'첨부 조건 없음'}  ·  ${esc(byName('scenes',o.scene))}</small>`;
 }else{
  header=`<div class="row"><span class="dot ${t==='missions'?'f0':'f1'}">${I(t,21)}</span><div class="grow"><h3>${name}</h3><small>${esc(byName('scenes',o.scene))}</small></div>${badge}</div>`;
  body=t==='clues'?`<div class="cardbody blurb">${esc(o.fact)}</div><div class="smallcopy">${pill(o.sourceType==='dms'?'비공개 DM':labels[o.sourceType],o.sourceType==='dms'?'warn':'ok')}　${esc(clip(byName(o.sourceType,o.source),48))}</div>`:
  `<p class="cardbody">${esc(o.question)}</p><div class="wraprow">${pill(o.kind==='main'?'본편':'선택',o.kind==='main'?'purple':'ok')}${pill('근거 칸 '+o.slots.length+'개')}${pill('선행 '+o.requires.length+'개')}</div><small>성공 → ${esc(byName('scenes',o.success))}<br>재시도 → ${esc(byName('scenes',o.retry))}</small>`
 }
 return `<article class="box${cls}">${header}${body}<div class="cardfoot">${t==='posts'?btn('답글 추가',()=>edit('posts','',{parent:o.id,scene:o.scene,module:o.module}),'mini ghost','plus'):t==='people'?btn('글 추가',()=>edit('posts','',{author:o.id,module:o.module}),'mini ghost','plus'):jump}${acts}</div></article>`
}
