// Project manager. Only data in saved files is read. Never load markup into a document.
function projDownload(name,content){
 const link=document.createElement('a'),url=URL.createObjectURL(content);
 link.href=url;link.download=name;document.body.append(link);
 try{link.click()}finally{link.remove();setTimeout(()=>URL.revokeObjectURL(url),30000)}
}
function saveCopy(){
 verifyWork(workspace);
 let base=raw64(SHELL64);
 if(!base.includes('__SHELL'+'64__')||!base.includes('__DRAFT'+'64__'))throw Error('저장용 서식을 확인할 수 없어요. 파일 메뉴에서 현재 사건 원고를 내보내세요.');
 const data=to64(JSON.stringify(workspace));
 let output=base.replace('__SHELL'+'64__',SHELL64).replace('__DRAFT'+'64__',data);
 const stamp=new Date().toISOString().replace(/[-:]/g,'').slice(0,15);
 projDownload('DEADFEED-Studio-'+stamp+'.html',new Blob([output],{type:'text/html;charset=utf-8'}));
 dirty=false;saveNote='사본 저장 요청';
 const status=document.querySelector('.saveState');
 if(status)status.innerHTML=I('save',15)+'　사본 저장 요청 · r'+currentEntry().rev;
 closeBox();toast('HTML 사본을 요청했어요. 다운로드를 확인한 뒤 다음에는 그 사본을 열어 주세요.')
}
function projReadFile(text){
 if(typeof text!=='string'||text.length>64*1024*1024)throw Error('크기가 64 MiB 이내인 작업본을 선택하세요.');
 text=text.replace(/^\uFEFF/,'').trim();
 if(!text)throw Error('빈 파일입니다.');
 if(text.startsWith('{')){
  const p=parseStudioJSON(text,'사건 원고를 읽지 못했어요. 내보낸 원본 파일을 확인하세요.');
  checkShape(p);return {focus:p.id,cases:[{p,hidden:false,rev:1}]}
 }
 if(!/^<!doctype\s+html\b|^<html\b/i.test(text))throw Error('작업본 HTML 또는 현재 사건 원고 파일을 선택하세요. 체험판용 ZIP에는 전체 원고가 없어요.');
 const markers=[...text.matchAll(/\bconst\s+DRAFT64\s*=\s*"([A-Za-z0-9+/]*={0,2})"\s*;/g)];
 let w;
 if(markers.length){
  if(markers.length!==1)throw Error('저장 정보가 중복되어 있어요. 원래 사본을 선택하세요.');
  let payload=markers[0][1];
  if(!payload)throw Error('편집기 기본 파일입니다. 사건 관리에서 원본 예제를 추가할 수 있어요.');
  try{w=parseStudioJSON(raw64(payload),'작업본 데이터가 손상됐어요.')}catch{throw Error('작업본 데이터가 손상됐어요. 다른 사본을 선택하세요.')}
 }else{
  const old=window.WorkIO.legacy(text);
  w={cases:old.map(x=>({p:x.p,hidden:x.hidden,rev:1})),focus:(old.find(x=>!x.hidden)||old[0]).p.id}
 }
 verifyWork(w);
 return {focus:w.focus,cases:w.cases.map(x=>({p:x.p,hidden:x.hidden,rev:x.rev,...(x.media?{media:x.media}:{})}))}
}
function projMerge(source,reason){
 verifyWork(source);
 let next=clone(workspace);
 if(next.cases.length+source.cases.length>100)throw Error('한 작업본에는 숨긴 사건을 합쳐 100개까지 보관할 수 있어요. 필요한 사건만 따로 내보내서 가져오세요.');
 const ids=new Set(next.cases.map(x=>x.p.id)),titles=new Set(next.cases.map(x=>x.p.title));
 const fresh=[];let newfocus='';
 for(let item of source.cases){
  const p=clone(item.p),originalID=p.id;
  while(ids.has(p.id))p.id=newid('project');
  ids.add(p.id);
  if(titles.has(p.title)){
   let prefix=p.title.slice(0,29980),n=1;
   do{p.title=prefix+' · 사본'+(n===1?'':' '+n);n++}while(titles.has(p.title))
  }
  titles.add(p.title);
  fresh.push({p,hidden:item.hidden,rev:item.rev,...(item.media?{media:clone(item.media)}:{})});
  if(originalID===source.focus&&!item.hidden)newfocus=p.id
 }
 next.cases.push(...fresh);
 next.focus=newfocus||fresh.find(o=>!o.hidden)?.p.id||next.focus;
 const count=fresh.filter(x=>x.hidden).length;
 changeWork(next,reason+' '+fresh.length+'개를 추가했어요.'+(count?' 숨김 '+count+'개도 유지했어요.':''),'project')
}
function projImportReview(w,reason){
 verifyWork(w);
 const conflict=w.cases.filter(a=>workspace.cases.some(x=>x.p.id===a.p.id)).length;
 const overview=w.cases.map(a=>'<div class="listrow"><div class="grow"><b>'+esc(a.p.title)+'</b><small>장면 '+a.p.scenes.length+'개 · 선택지 '+a.p.choices.length+'개 · 미션 '+a.p.missions.length+'개</small></div>'+(a.hidden?pill('숨김 유지','warn'):'')+'</div>').join('');
 modal(reason+' 확인','<p>현재 사건 '+workspace.cases.length+'개를 보존하고 '+w.cases.length+'개를 추가합니다. 목록의 숨김 상태와 꺼진 모듈의 원고도 유지해요.</p>'+(conflict?'<div class="notice">같은 식별자의 사건 '+conflict+'개는 별도 사본으로 추가합니다. 기존 사건은 바뀌지 않아요.</div>':'')+'<section class="box listbox">'+overview+'</section>','목록에 추가',()=>projMerge(w,reason))
}
function fileBox(){
 const p=current(),saved=recover(),name=p.id+'-r'+currentEntry().rev;
 let recovery='';
 if(saved){
  const dt=new Date(saved.at);
  const stamp=Number.isNaN(dt.valueOf())?'저장 시각 미상':dt.toLocaleString('ko-KR');
  recovery='<section class="apart soft"><div><h3>최근 임시 저장</h3><small>'+esc(stamp)+' · 사건 '+saved.workspace.cases.length+'개</small></div>'+btn('사본 가져오기',()=>projImportReview(saved.workspace,'임시 저장본'),'mini','load')+'</section>'
 }
 function rawExport(){
  checkShape(p);
  projDownload(name+'.json',new Blob([JSON.stringify(p,null,2)+'\n'],{type:'application/json;charset=utf-8'}));closeBox();toast('현재 사건 원고 다운로드를 요청했어요.')
 }
 function navExport(){
  const zip=window.WorkIO.exportPreview(p);
  projDownload(name+'-preview.zip',zip);closeBox();toast('체험판 연결 검사용 ZIP 다운로드를 요청했어요.')
 }
 const body='<section class="notice stack"><div><h3>다음에 이어서 편집하려면</h3><p>숨긴 사건까지 '+workspace.cases.length+'개를 편집기와 함께 HTML 사본으로 저장합니다. 다음에는 새 사본을 직접 열어 주세요. 되돌리기 기록은 포함되지 않아요.</p></div><div class="wraprow">'+btn('작업본 저장',saveCopy,'main','save')+'</div></section>'+
 '<section class="stack"><div><h3>사건 가져오기</h3><small>저장한 HTML 사본이나 편집기에서 내보낸 사건 원고를 선택하세요. 이전 버전의 HTML은 장면과 선택지를 옮기고, 사라진 DJ의 원고는 기본 예제로 채워요.</small></div><div class="wraprow"><input id="projInput" type="file" aria-label="작업본 또는 사건 원고 선택" accept=".html,.htm,.json" class="grow">'+btn('내용 확인',async()=>{
  const picker=$('projInput'),file=picker.files?.[0];if(!file)throw Error('먼저 가져올 파일을 선택하세요.');
  if(file.size>64*1024*1024)throw Error('64 MiB 이내의 파일을 선택해 주세요.');
  let data;try{data=await file.text()}catch{throw Error('파일을 열지 못했어요. 로컬에 저장한 사본을 선택해 주세요.')}
  if(!$('modal').open||picker!==$('projInput')||file!==picker.files[0])return;
  projImportReview(projReadFile(data),'불러온 사건')
 },'tone','load')+'</div></section>'+recovery+
 '<section class="stack"><div><h3>현재 사건 내보내기</h3><p class="smallcopy">'+esc(p.title)+' · 수정 '+currentEntry().rev+'</p></div><div class="box listbox"><div class="listrow"><div class="grow"><b>사건 원고</b><small>이 편집기에 다시 가져올 수 있어요. 비밀 설정, DM, 정답까지 포함된 제작진용 파일입니다.</small></div>'+btn('원고 파일',rawExport,'mini','save')+'</div><div class="listrow"><div class="grow"><b>체험판 연결 검사</b><small>기존 검사기용 파일 4개입니다. 장면·선택지·모듈만 담아 전체 원고를 복구할 수 없어요.</small></div>'+btn('검사용 ZIP',navExport,'mini','save')+'</div></div></section>';
 modal('불러오기 및 내보내기',body,'')
}
function projChangeFocus(id,mode='show'){
 const next=clone(workspace),row=next.cases.find(x=>x.p.id===id);
 if(!row)throw Error('해당 사건을 찾을 수 없어요.');
 row.hidden=mode==='hide';
 if(!row.hidden)next.focus=id;
 else if(id===next.focus)next.focus=next.cases.find(x=>!x.hidden)?.p.id||id;
 const msg=mode==='hide'?'원고는 유지하고 목록에서 숨겼어요.':mode==='restore'?'숨긴 사건을 다시 표시했어요.':'편집할 사건을 바꿨어요.';
 changeWork(next,msg,'project')
}
function projDetails(mode,p=null){
 const editExisting=mode==='edit',copying=mode==='copy',title=copying?clip(p.title,100)+' · 사본':p?.title||'';
 const body='<div class="field"><label for="projTitle">사건 제목</label><input id="projTitle" required maxlength="30000" value="'+esc(title)+'" placeholder="새 사건의 제목을 적으세요"></div><div class="field"><label for="projDesc">소개</label><textarea id="projDesc" rows="4" maxlength="30000" placeholder="무엇을 조사하는 사건인지 적으세요.">'+esc(p?.description||'')+'</textarea></div>'+
 (p?'<div class="field"><label for="projEntry">첫 장면</label><select id="projEntry" required>'+options(p,'scenes',p.start,'시작할 장면 선택','',s=>s.kind==='normal'&&s.module==='core')+'</select><small>기본 진행에 속하는 일반 장면 중에서 정합니다.</small></div>':'<div class="notice">시작, 선택 조사, 마침으로 구성된 장면 세 개와 연결된 선택지를 만듭니다. 첫 장면부터 자유롭게 바꿔 보세요.</div>');
 modal(editExisting?'사건 정보 수정':copying?'사건 복제':'새 사건 만들기',body,editExisting?'수정 적용':copying?'사본 만들기':'사건 만들기',()=>{
  const title=$('projTitle').value.trim();if(!title)throw Error('사건 제목을 입력하세요.');
  const q=p?clone(p):starter(title);
  q.title=title;q.description=$('projDesc').value;
  if(p)q.start=$('projEntry').value;
  if(editExisting){
   if(addedIssues(p,q).length&&p.start!==q.start){
    const errs=addedIssues(p,q);
    modal('첫 장면 변경 영향','<div class="notice warn">처음부터 갈 수 없는 장면 등 연결 문제 '+errs.length+'건이 새로 생겨요. 변경 후 연결 검사에서 수정할 수 있어요.</div><p>'+esc(errs.slice(0,3).map(x=>byName(x.type,x.id,p)+' · '+x.msg).join(' / '))+'</p>','변경 후 검사',()=>saveProject(q,'첫 장면을 바꿨어요.','audit'));return
   }
   return saveProject(q,'사건 정보를 바꿨어요.','project')
  }
  if(copying)q.id=newid('project');
  projMerge({cases:[{p:q,hidden:false,rev:1,...(copying&&currentEntry().media?{media:currentEntry().media}:{})}],focus:q.id},copying?'사건 사본':'새 사건')
 });
 $('projTitle').focus()
}
function projModule(p,mod){
 const body='<div class="field"><label for="projModuleName">모듈 이름</label><input id="projModuleName" required maxlength="120" value="'+esc(mod?.title)+'" placeholder="예시 · 목격자 추가 조사"><small>장면과 선택지, 원고에 이 모듈을 지정하면 한 번에 켜고 끌 수 있어요.</small></div>';
 modal(mod?'모듈 이름 변경':'선택 모듈 추가',body,mod?'이름 변경':'모듈 추가',()=>{
  const title=$('projModuleName').value.trim();if(!title||p.modules.some(m=>m.id!==mod?.id&&m.title===title))throw Error('다른 모듈과 겹치지 않는 이름을 적어 주세요.');
  let q=clone(p);
  if(mod)get(q,'modules',mod.id).title=title;
  else q.modules.push({id:newid('modules'),title,enabled:true});
  saveProject(q,mod?'모듈 이름을 바꿨어요.':'선택 모듈을 추가했어요.','project')
 });$('projModuleName').focus()
}
function projToggle(p,m){
 if(m.id==='core')throw Error('기본 진행 모듈은 항상 켜져 있어요.');
 const q=clone(p);get(q,'modules',m.id).enabled=!m.enabled;
 const after=audit(q),errs=addedIssues(p,q);
 const complete=()=>saveProject(q,m.title+(m.enabled?' 모듈을 껐어요.':' 모듈을 켰어요.'),'project');
 if(!errs.length)return complete();
 modal('모듈 변경 영향','<div class="notice warn">새로 확인할 연결 '+errs.length+'건이 있어요. 원고는 그대로 유지됩니다.</div><p>도달 결말 '+after.hits+' / '+after.ends+' · 막힌 장면 '+after.dead+'개</p><p>'+esc(errs.slice(0,3).map(x=>x.msg).join(' / '))+'</p>','변경 적용',complete)
}
function renderProjects(content,p){
 const show=workspace.cases.filter(x=>!x.hidden),hidden=workspace.cases.filter(x=>x.hidden),a=report.active;
 const row=x=>{
  const active=x.p.id===p.id;
  return '<div class="listrow"><div class="grow"><b>'+esc(x.p.title)+' '+(active?pill('현재 편집','purple'):'')+'</b><small>장면 '+x.p.scenes.length+'개 · 미션 '+x.p.missions.length+'개 · 수정 '+x.rev+'</small></div><div class="actionsbar">'+
   (x.hidden?btn('다시 표시',()=>projChangeFocus(x.p.id,'restore'),'mini tone','undo'):
    (active?'':btn('열기',()=>projChangeFocus(x.p.id),'mini tone'))+btn('숨기기',()=>projChangeFocus(x.p.id,'hide'),'mini ghost'))+ib('사건 복제',()=>projDetails('copy',x.p),'copy')+'</div></div>'
 };
 const moduleRow=m=>{
  const counts=kinds.map(t=>[t,p[t].filter(o=>o.module===m.id).length]).filter(x=>x[1]);
  const description=counts.map(([t,n])=>labels[t]+' '+n).join(' · ');
  const remove=()=>{
   if(m.id==='core'||incoming(p,'modules',m.id).length)throw Error('먼저 연결된 항목을 다른 모듈로 옮겨 주세요.');
   const q=removeRebind(p,'modules',m.id);
   modal('빈 모듈 제거','<p>‘'+esc(m.title)+'’ 모듈에 연결된 항목이 없어요. 이 모듈을 제거할까요?</p>','모듈 제거',()=>saveProject(q,'빈 모듈을 제거했어요.','project'),'',true)
  };
  return '<div class="listrow"><div class="grow"><b>'+esc(m.title)+'</b><small>'+esc(description||'연결한 원고가 없어요.')+'</small></div><div class="actionsbar">'+(m.id==='core'?pill('항상 켬','ok'):btn(m.enabled?'켜짐':'꺼짐',()=>projToggle(p,m),'mini '+(m.enabled?'tone':''),'','role="switch" aria-label="'+esc(m.title)+' 모듈" aria-checked="'+m.enabled+'"'))+
  ib('모듈 이름 변경',()=>projModule(p,m),'edit')+(m.id!=='core'&&!counts.length?ib('빈 모듈 제거',remove,'trash'):'')+'</div></div>'
 };
 const addDemo=()=>projMerge({cases:[{p:clone(DEMO),hidden:false,rev:1}],focus:DEMO.id},'원본 예제');
 content.innerHTML=heading('사건 관리','사건을 전환하고 함께 사용할 장면과 원고를 정하세요.',btn('파일 관리',fileBox,'','project')+btn('새 사건',()=>projDetails('new'),'main','plus'))+
 '<div class="grid2"><section class="stack"><div class="box stack"><div class="apart"><div class="wraprow">'+pill('현재 편집','purple')+(currentEntry().hidden?pill('목록에서 숨김','warn'):'')+'</div>'+btn('정보 수정',()=>projDetails('edit',p),'mini ghost','edit')+'</div><h2>'+esc(p.title)+'</h2><div class="cardbody blurb">'+esc(p.description||'아직 작성한 소개가 없어요.')+'</div><div class="wraprow">'+pill('장면 '+a.scenes.length)+pill('선택지 '+a.choices.length)+pill('미션 '+a.missions.length)+pill('결말 '+report.hits+'/'+report.ends,report.hits===report.ends&&report.ends?'ok':'warn')+'</div><div class="apart soft"><div class="grow"><small>첫 장면</small><h3>'+esc(byName('scenes',p.start,p))+'</h3></div>'+btn('흐름도',()=>openFlow(p.start),'mini','flow')+'</div></div>'+
 '<div class="apart"><h3>사건 목록 · '+show.length+'</h3>'+btn('원본 예제 추가',addDemo,'mini ghost','copy')+'</div>'+(show.length?'<div class="box listbox">'+show.map(row).join('')+'</div>':'<div class="notice">모든 사건을 숨겼어요. 현재 원고는 계속 편집할 수 있습니다. 아래 목록에서 다시 표시하세요.</div>')+
 (hidden.length?'<h3>숨긴 사건 · '+hidden.length+'</h3><div class="box listbox">'+hidden.map(row).join('')+'</div>':'')+
 '<small>숨긴 사건도 작업본에 저장됩니다. 복제하면 원고와 분기를 그대로 가져와 별도 사건으로 편집합니다.</small></section>'+
 '<section class="stack"><div class="apart"><h2>모듈 구성</h2>'+btn('모듈 추가',()=>projModule(p),'mini','plus')+'</div><p class="smallcopy">한 모듈을 끄면 이 모듈에 속한 장면과 선택지, 원고가 흐름도에서 함께 빠집니다. 다시 켜면 원래 작업이 그대로 돌아옵니다.</p><div class="box listbox">'+p.modules.map(moduleRow).join('')+'</div><div class="apart notice'+(report.errors.length?' warn':'')+'"><div class="grow">'+(report.errors.length?'확인할 연결 '+report.errors.length+'건':'활성 장면 '+a.scenes.length+'개 · 막힌 장면 '+report.dead+'개')+'</div>'+btn('연결 검사',()=>go('audit'),'mini','audit')+'</div><small>원고 화면에서 ‘꺼진 모듈 포함’을 선택하면 비활성 항목도 수정할 수 있어요. 항목을 모두 옮기면 빈 선택 모듈을 제거할 수 있습니다.</small></section></div>'
}
