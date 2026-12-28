// AI 요청, 검토, 수동 승인. 원고와 제안은 현재 탭에서만 비교한다.
function aiOpen(t,id){aiFocus={type:t,id:id||''};go('ai')}
function renderAI(content,p){
 const A=window.AuthorAI,rev=currentEntry().rev,a=activeProject(p);
 const target=kinds.includes(aiFocus?.type)?aiFocus.type:'all',initialId=aiFocus?.id||'';
 const unavailable=target!=='all'&&initialId&&!get(a,target,initialId);
 const verbs={add:'추가',update:'수정',remove:'삭제'},colors={add:'ok',update:'purple',remove:'bad'};
 const terms={module:'소유 모듈',title:'제목',kind:'구분',body:'본문',from:'출발 장면',to:'도착 장면',order:'순서',action:'행동',label:'버튼 문구',name:'이름',handle:'계정',role:'역할',voice:'말투',knows:'아는 사실',secret:'비밀',scene:'연결 장면',author:'표시 계정',writer:'실제 작성자',time:'게시 시각',parent:'상위 글',person:'대화 상대',question:'질문',reply:'답변',needs:'필요 첨부',fallback:'첨부 부족 안내',summary:'공개 가능 요약',sourceType:'자료 종류',source:'출처',origin:'원출처',fact:'확인된 사실',limit:'추론의 한계',slots:'근거 칸',answer:'허용 정답',hints:'단계별 힌트',requires:'선행 미션',success:'성공 장면',retry:'재시도 장면'};
 const suggestions={
  episode:'한밤중에 올라온 게시물 한 건에서 시작해, DM 한 통으로 모순을 찾는 짧은 사건을 만들어 줘. 처음 하는 사람도 풀 수 있게 해 줘.',
  all:'새 주변인 한 명과 그 인물이 쓴 일상 글 한 개, 글에서 확인할 수 있는 단서 한 개를 연결해 줘. 본편 진행과 결말은 그대로 둬.',
  people:'이 인물이 실제로 알고 있는 범위를 지키면서 말투에 개성을 더해 줘. 다른 인물과 구별할 수 있는 짧은 예문도 말투에 포함해 줘.',
  posts:'글의 사실과 게시 시각을 유지하고 친구에게 말하듯 자연스러운 한국어로 다듬어 줘. 첫 두 줄에서 상황이 보이게 해 줘.',
  choices:'누구에게 무엇을 묻는지 드러나게 버튼 문구를 짧게 바꿔 줘. 목적지와 행동은 유지해 줘.',
  scenes:'현재 장면에서 잠깐 들렀다가 돌아올 수 있는 짧은 기록 장면과 진입·복귀 버튼을 추가해 줘. 필수 진행과 결말은 유지해 줘.',
  dms:'상대가 직접 확인한 일만 말하는 DM을 하나 추가해 줘. 자료가 부족할 때 무엇을 첨부할지 알려 주고, 공개 가능한 내용은 따로 구분해 줘.',
  clues:'단서 제목에서 인물의 의도나 결론을 빼고, 관찰할 수 있는 물건이나 기록이 먼저 보이게 다듬어 줘.',
  missions:'정답을 노출하지 않게 미션 질문을 고쳐 줘. 무엇을 비교해야 하는지 첫 문장에서 알 수 있게 해 줘.'
 };
 const quick=[
  ['더 쉽게','낯선 용어를 쉬운 말로 고치고, 다음 행동은 한 번에 하나씩 안내해 줘.'],
  ['은근한 공포','구체적인 소리나 사물 하나로 불안한 느낌을 살려 줘. 사건의 진상은 바꾸지 마.'],
  ['단서 보강','기존의 관찰을 확인할 수 있는 다른 자료를 하나 추가해 줘. 같은 관찰이면 같은 원출처를 써 줘.'],
  ['분기 만들기','선택지 두 개를 만들고 하나는 공개 글, 하나는 DM을 확인하는 새 장면으로 보내 줘. 두 장면 모두 원래 경로로 복귀하게 해 줘.'],
  ['선택 미션','본편을 건너뛰지 않는 짧은 선택 미션을 추가해 줘. 인물과 글, 단서, 진입과 복귀 선택지, 두 단계 힌트를 함께 연결해 줘.']
 ];
 const step=(n,s)=>'<div class="row"><span class="stepnum">'+n+'</span><h3>'+s+'</h3></div>';
 const api=()=>({type:$('aiType').value,id:$('aiItem').value,task:$('aiTask').value.trim(),private:$('aiPrivate').checked,rev});
 let pending=null,trial=false,repairText='',lastTask=suggestions[target];
 content.innerHTML=heading('AI 초안','요청문을 원하는 AI에 전달하고, 받은 제안을 원고와 비교한 뒤 적용 여부를 정하세요.',btn('예제로 체험',demo,'tone','ai'))+
 '<div class="stack"><div class="grid2">'+
 '<section class="box stack">'+step(1,'도움을 받을 범위 정하기')+
 (unavailable?'<div class="notice warn">꺼진 모듈의 항목은 제외했어요. 해당 항목을 고치려면 사건 관리에서 모듈을 먼저 켜세요.</div>':'')+
 '<div class="fields"><div class="field"><label for="aiType">원고 종류</label><select id="aiType">'+opt('all','사건 전체',target)+opt('episode','짧은 추리 만들기',target)+kinds.map(t=>opt(t,labels[t],target)).join('')+'</select></div><div class="field"><label for="aiItem">대상</label><select id="aiItem"></select></div></div>'+
 '<div class="field"><label for="aiTask">작가의 요청</label><textarea id="aiTask" rows="4" maxlength="2500" placeholder="어떤 부분을 어떻게 바꿀까요?"></textarea><div class="wraprow">'+quick.map(([label,s])=>btn(label,()=>append(s),'mini','plus')).join('')+'</div></div>'+
 '<div class="field"><label class="checklabel"><input type="checkbox" id="aiPrivate">비공개 원고도 포함</label><div id="aiScope"></div></div>'+
 '<details id="aiDetails"><summary>AI에 전달할 요청문 미리보기</summary><textarea id="aiInstruction" aria-label="복사할 요청문" readonly rows="7" style="margin-top:9px"></textarea></details>'+
 '<div class="apart"><small id="aiSize"></small><div class="wraprow">'+btn('요청문 파일',()=>{if(!task.value.trim())throw Error('작업할 내용을 먼저 적어 주세요.');projDownload('DEADFEED-request-r'+rev+'.txt',new Blob([A.prompt(p,api())],{type:'text/plain;charset=utf-8'}))},'mini','save')+btn('요청문 복사',copyPrompt,'main','copy')+'</div></div></section>'+
 '<section class="box stack">'+step(2,'받은 답변 가져오기')+
 '<p class="smallcopy">복사한 요청문을 사용 중인 AI 대화창에 붙여 넣으세요. 답변을 통째로 아래에 옮기면 변경된 원고를 한국어로 보여 드려요.</p>'+
 '<div class="field"><label for="aiReply">AI 답변</label><textarea id="aiReply" rows="8" spellcheck="false" autocomplete="off" placeholder="AI가 보낸 변경안을 여기에 붙여 넣으세요. 별도 편집은 필요 없어요."></textarea><small id="aiHint">검토 전에는 원고가 바뀌지 않아요.</small></div>'+
 '<input id="aiFromFile" type="file" aria-label="AI 답변 파일" accept=".json,.txt,.md" hidden><div class="apart"><div class="wraprow">'+btn('답변 파일 열기',()=>$('aiFromFile').click(),'mini','load')+btn('비우기',clearReply,'mini ghost','close')+'</div>'+btn('변경안 검토',review,'main','check')+'</div>'+
 '<div class="notice"><b>먼저 흐름만 살펴보려면</b><p>외부 연결 없이 미리 만든 예시를 비교할 수 있어요. 선택한 종류에 따라 예시가 달라져요.</p><div class="wraprow" style="margin-top:8px">'+btn('예시 불러와 비교',demo,'mini','ai')+'</div></div></section>'+
 '</div><div id="previewResult" aria-live="polite" style="scroll-margin-top:74px"></div><small>외부 전송은 작가가 직접 합니다. 이 편집기는 외부 AI에 연결하지 않아요. 작업본에는 적용한 원고만 저장돼요. 요청과 답변은 화면을 떠나면 사라집니다.</small></div>';
 const input=$('aiReply'),out=$('previewResult'),task=$('aiTask');
 function setOptions(id=''){
  const t=$('aiType').value,all=t==='all';
  $('aiItem').disabled=all;
  if(t==='episode'){
   $('aiItem').innerHTML=a.scenes.filter(r=>r.module==='core'&&r.kind==='normal').map(r=>opt(r.id,r.title,id||p.start)).join('');
   $('aiItem').value=id||p.start;
   return;
  }
  $('aiItem').innerHTML=all?opt('','활성 원고 전체',''):options(a,t,id,'전체 '+labels[t]);
 }
 function changed(){
  pending=null;out.innerHTML='';repairText='';
  $('aiHint').textContent=trial?'편집기에서 만든 체험용 예시예요.':input.value.trim()?'다시 검토해야 적용할 수 있어요.':'검토 전에는 원고가 바뀌지 않아요.';
 }
 function update(){
  const episode=$('aiType').value==='episode';
  $('aiPrivate').disabled=episode;
  if(episode)$('aiPrivate').checked=false;
  changed();const c=api(),text=A.prompt(p,c);
  $('aiInstruction').value=text;
  $('aiSize').textContent='수정본 '+rev+' · '+text.length.toLocaleString('ko-KR')+'자';
  $('aiScope').innerHTML=episode?'<small>선택한 장면에 선택 조사를 연결해요. AI는 글과 대사만 쓰고 편집기가 단서 3개, 미션과 복귀 경로를 만들어요. 요청문에는 사건 ID, 장면 ID, 수정 번호와 직접 쓴 요청만 들어가요.</small>':c.private?'<div class="notice warn">선택 범위의 DM·인물 비밀·미션 정답이 포함될 수 있어요. 전달 전 꼭 미리보세요.</div>':'<small>기존 DM, DM에서 얻은 단서, 결말은 수정할 수 없어요. 실제 작성자, 비밀과 정답은 제외해요. 직접 입력한 요청은 그대로 포함돼요.</small>';
 }
 $('aiType').value=target;task.value=lastTask;setOptions(unavailable?'':initialId);update();
 $('aiType').onchange=()=>{
  if(trial){input.value='';trial=false}
  setOptions();
  const next=suggestions[$('aiType').value];
  if(task.value===lastTask||!task.value.trim())task.value=next;
  lastTask=next;update();
 };
 $('aiItem').onchange=update;task.oninput=update;
 $('aiPrivate').onchange=()=>{
  if(trial&&!$('aiPrivate').checked){input.value='';trial=false}
  update()
 };
 input.oninput=()=>{trial=false;changed()};
 const answerFile=$('aiFromFile');
 answerFile.onchange=async()=>{
  const file=answerFile.files?.[0];if(!file)return;
  const config=JSON.stringify(api()),previous=input.value;
  try{
    if(file.size>262144)throw Error('답변을 256 KiB 이하로 나눠 주세요.');
    const raw=await file.text();
    if(!validVersion()||file!==answerFile.files?.[0])return;
    if(config!==JSON.stringify(api())||previous!==input.value)return toast('설정이나 답변이 달라졌어요. 파일을 다시 선택하세요.');
    const set=()=>{closeBox();trial=false;input.value=raw;changed();review()};
    if(input.value.trim())modal('받은 답변을 교체할까요?','<p>이전 답변과 검토 결과가 사라집니다. 적용한 원고는 그대로 유지됩니다.</p>','교체 후 검토',set);else set()
  }catch(e){if(validVersion()&&file===answerFile.files?.[0])failUI(e)}finally{if(file===answerFile.files?.[0])answerFile.value=''}
 };
 function append(s){
  if(!task.value.includes(s))task.value=(task.value.trim()+'\n'+s).trim().slice(0,2500);
  update();task.focus()
 }
 function clearReply(){input.value='';trial=false;changed();input.focus()}
 function validVersion(){return current()===p&&currentEntry().rev===rev&&$('aiReply')===input}
 async function copyText(text){
  try{await navigator.clipboard.writeText(text);toast('복사했어요. 원하는 AI 대화창에 붙여 넣으세요.')}
  catch(e){
   modal('직접 복사하기','<p>브라우저가 자동 복사를 허용하지 않았어요. 아래 내용을 전체 선택한 뒤 복사하세요.</p><textarea readonly id="aiManual" aria-label="직접 복사할 내용" rows="10"></textarea>','');
   $('aiManual').value=text;$('aiManual').focus();$('aiManual').select()
  }
 }
 function copyPrompt(){
  if(!task.value.trim()){task.focus();toast('먼저 작가의 요청을 적어 주세요.');return}
  if(!validVersion()){toast('원고가 바뀌었어요. 화면을 다시 열어 주세요.');return}
  const c=api();return copyText(A.prompt(p,c))
 }
 function demo(){
  const load=()=>{closeBox();input.value=A.example(p,api());trial=true;changed();review()};
  if(input.value.trim()&&!trial)modal('현재 답변을 예시로 바꿀까요?','<p>아직 적용하지 않은 답변과 검토 결과는 사라져요. 원고는 유지돼요.</p>','예시로 바꾸기',load);
  else load()
 }
 function errorBox({errors,repairErrors=errors}){
  pending=null;
  // 숨긴 원고에서 발견한 오류 메시지를 외부로 자동 복사하지 않는다.
  const issues=errors.slice(0,12);
  repairText=A.prompt(p,api())+'\n\n직전 답변을 수정해 전체 변경안 하나를 다시 작성해 줘. 아래는 편집기의 검사 결과야.\n'+repairErrors.slice(0,12).map(v=>'• '+v).join('\n');
  out.innerHTML='<section class="box stack">'+step(3,'적용 전에 고칠 내용')+'<div class="notice err"><b>원고는 그대로 두었어요.</b>'+
   issues.map(s=>'<p>'+esc(s)+'</p>').join('')+(errors.length>12?'<p>외 '+(errors.length-12)+'건</p>':'')+'</div>'+
   '<p class="smallcopy">수정 요청문을 같은 대화창에 보내고, 새 답변으로 바꾼 뒤 다시 검토하세요. 일반 문장으로 답한 경우에는 형식에 맞는 답변을 요청하세요.</p>'+
   '<details><summary>수정 요청문 보기</summary><textarea id="aiFix" aria-label="수정 요청문" rows="5" readonly></textarea></details>'+
   '<div class="wraprow">'+btn('수정 요청문 복사',()=>copyText(repairText),'tone','copy')+btn('답변으로 돌아가기',()=>{input.focus();input.select()},'','back')+'</div></section>';
  $('aiFix').value=repairText;
 }
 function pretty(key,value,obj,proj){
  const name=(t,id)=>{const item=get(proj,t,id);return item?caption(proj,t,item):'연결 대상을 찾지 못했어요'};
  if(value===undefined||value===null||value===''||Array.isArray(value)&&!value.length)return '비어 있음';
  const rel={module:'modules',from:'scenes',to:'scenes',scene:'scenes',author:'people',writer:'people',parent:'posts',person:'people',source:obj.sourceType,success:'scenes',retry:'scenes'};
  if(rel[key])return name(rel[key],value);
  if(key==='origin'){
   const others=proj.clues.filter(x=>x.origin===value&&x.id!==obj.id);
   return (others.length?'같은 관찰 · '+others.map(x=>x.title).join(', '):'독립된 관찰')+' ('+value+')'
  }
  if(key==='action')return actions[value];
  if(key==='sourceType')return labels[value];
  if(key==='kind')return ({normal:'일반 장면',ending:'결말',main:'본편',side:'선택 조사'})[value];
  if(key==='needs'||key==='requires')return value.map(id=>name(key==='needs'?'clues':'missions',id)).join(' · ');
  if(key==='hints')return value.map((v,i)=>(i+1)+'단계  '+(v||'미작성')).join('\n');
  if(key==='slots')return value.map(s=>s.label+' → '+s.options.map(id=>name('clues',id)).join(' 또는 ')).join('\n');
  return String(value)
 }
 function row(change,next){
  const {type,op,before,after}=change,body=after||before;
  const keys=Object.keys(body).filter(key=>key!=='id'&&JSON.stringify(before?.[key])!==JSON.stringify(after?.[key])&&
   (before&&after||body[key]!==''&&(!Array.isArray(body[key])||body[key].length>0)));
  return '<article class="box stack"><div class="wraprow">'+pill(verbs[op],colors[op])+pill(labels[type])+'<h3>'+esc(clip(titleOf(type,body),70))+'</h3></div><div>'+
   keys.map(key=>'<div class="diff"><b>'+esc(terms[key]||key)+'</b><div>'+
   (before?'<del>'+esc(pretty(key,before[key],before,p))+'</del>':'')+
   (after?'<ins>'+esc(pretty(key,after[key],after,next))+'</ins>':'')+'</div></div>').join('')+'</div></article>';
 }
 function check(){
  if(!validVersion())return {errors:['원고가 변경됐어요. 최신 원고에서 요청문을 다시 만드세요.']};
  const c=api(),v=A.preview(p,input.value,c);
  if(v.errors.length)return v;
  try{
   checkShape(v.next);
   const problems=addedIssues(p,v.next);
   if(problems.length){
    // 연결 검사는 꺼진 모듈까지 읽는다. 원문·연결 이름은 로컬 화면에서만 보여 준다.
    const details=x=>(kindsLabel[x.type]||'사건')+' '+x.id+' · '+x.msg;
    const repairErrors=problems.filter(x=>x.route).map(details);
    if(repairErrors.length<problems.length)repairErrors.push('원고의 기존 연결을 유지하세요. 삭제·대상 변경을 다시 확인하고 필요한 근거와 원출처를 보존하세요.');
    return {errors:problems.map(details),repairErrors}
   }
   return v
  }catch(e){return {errors:[e.message],repairErrors:['변경안의 원고 형식과 항목 수를 확인하세요.']}}
 }
 function reveal(){out.scrollIntoView?.({block:'start'})}
 function review(){
  changed();
  if(!input.value.trim()){input.focus();toast('검토할 답변을 붙여 넣거나 예시를 불러오세요.');return}
  const result=check();
  if(result.errors.length){errorBox(result);reveal();return}
  const {changes,next}=result,n=changes.length;
  const counts=Object.keys(verbs).map(k=>({op:k,count:changes.filter(x=>x.op===k).length})).filter(x=>x.count);
  const summary=counts.map(x=>verbs[x.op]+' '+x.count+'건').join(' · '),hasDelete=counts.some(x=>x.op==='remove');
  const after=audit(next),a0=report;
  pending={input:input.value,cfg:JSON.stringify(api()),summary,hasDelete,n};
  out.innerHTML='<section class="stack"><div class="box stack"><div class="apart">'+step(3,'바뀌는 원고 확인')+
   '<div class="wraprow">'+(trial?pill('체험용 예시','warn'):'')+counts.map(x=>pill(verbs[x.op]+' '+x.count,colors[x.op])).join('')+'</div></div>'+
   '<div class="wraprow">'+pill('새 연결 오류 없음','ok')+pill('도달 결말 '+a0.hits+'/'+a0.ends+' → '+after.hits+'/'+after.ends)+pill('막힌 장면 '+a0.dead+' → '+after.dead)+'</div>'+
   (after.errors.length?'<p class="notice warn">기존 연결 문제 '+after.errors.length+'건이 남아 있어요. 적용 뒤 연결 검사에서 확인하세요.</p>':'')+
   '<p class="smallcopy">붉은 행은 기존 내용, 초록 행은 반영할 내용이에요. 사건의 시간과 인물의 지식, 공개 가능한 범위를 직접 확인하세요.</p></div>'+
   changes.map(x=>row(x,next)).join('')+
   '<div class="box apart"><p class="smallcopy">검토한 '+n+'건을 한 번에 적용해요. 이후 상단에서 되돌릴 수 있어요.</p><div class="actionsbar">'+btn('제안 취소',clearReply,'ghost','close')+btn('변경안 적용',confirmApply,'main','check')+'</div></div></section>';
  reveal()
 }
 function confirmApply(){
  const v=pending;
  const fresh=()=>v&&pending===v&&validVersion()&&v.input===input.value&&v.cfg===JSON.stringify(api());
  if(!fresh()){changed();return toast('설정이나 답변이 달라졌어요. 다시 검토하세요.')}
  modal('검토한 '+v.n+'건을 적용할까요?','<div class="notice '+(v.hasDelete?'warn':'')+'"><strong>'+esc(v.summary)+'</strong><p>'+esc(p.title)+'의 수정본 '+rev+'에 변경을 한꺼번에 적용합니다.'+(v.hasDelete?' 삭제할 원고가 포함돼 있어요.':'')+'</p></div>'+
   (trial?'<p>미리 준비한 체험용 예시가 실제 작업본에 들어가요.</p>':'')+'<p>적용 뒤 연결 검사로 이동합니다. 상단의 되돌리기로 한 번에 취소할 수 있어요.</p>','원고에 적용',()=>{
    if(!fresh())throw Error('작업본이 달라졌어요. 창을 닫고 다시 검토하세요.');
    const result=check();if(result.errors.length){closeBox();errorBox(result);reveal();return}
    aiFocus=null;saveProject(result.next,'변경안 '+v.n+'건을 적용했어요.','audit');window.scrollTo(0,0)
   },'',v.hasDelete)
 }
}
