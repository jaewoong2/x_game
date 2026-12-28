
function edit(t,id='',seed={}){
 const p=current(),prev=get(p,t,id),isNew=!prev;
 if(id&&!prev)throw Error('원고를 찾지 못했어요.');
 let o=clone(prev||defaults(t)),createId=prev?.id||newid(t),conn=seed.connect||'';
 if(!prev){
  o.id=createId;
  for(let k of Object.keys(o))if(seed[k])o[k]=seed[k];
  if('scene' in o&&!o.scene)o.scene=focused||p.start;
  if(t==='choices'){
    o.from=o.from||focused||p.start;
    o.order=nextOrder(p,o.from);
    if(get(p,'scenes',o.from)?.kind==='ending')o.action='preview_replay'
  }
  if(t==='missions'){o.retry=o.scene;o.success=p.choices.find(c=>c.from===o.scene)?.to||''}
  if(t==='clues')o.origin=newid('clues').replace('src_','origin_');
  let related=[o.scene,o.from,o.to,conn].map(x=>get(p,'scenes',x)?.module).find(x=>x&&x!=='core');
  if(related)o.module=related;
  if(t==='missions'&&o.module!=='core')o.kind='side';
 }
 let fields='',extra='',init=[];
 const group=(label,s,cls='')=>`<fieldset class="full stack ${cls}"><legend>${label}</legend>${s}</fieldset>`;
 function field(name,label,input,full=true,note=''){return `<div class="field ${full?'full':''}"><label for="ed_${name}">${label}</label>${input}${note?`<small>${esc(note)}</small>`:''}</div>`}
 function textIn(k,label,ph='',req=false,rows=0,full=true,value=o[k],note=''){
  const attrs=`id="ed_${k}" placeholder="${esc(ph)}" ${req?'required':''} maxlength="${rows?12000:300}"`;
  return field(k,label,rows?`<textarea ${attrs} rows="${rows}">${esc(value)}</textarea>`:`<input ${attrs} value="${esc(value)}">`,full,note)
 }
 const sel=(k,label,opts,full=false,req=true,note='')=>field(k,label,`<select id="ed_${k}" ${req?'required':''}>${opts}</select>`,full,note);
 const pick=(k,label,typ,full=false,required=true,empty='선택하세요',exclude='',value=o[k],note='')=>sel(k,label,options(p,typ,value,empty,exclude),full,required,note);
 const choose=(k,label,items,full=false)=>sel(k,label,Object.entries(items).map(([v,n])=>opt(v,n,o[k])).join(''),full);
 const el=k=>$('ed_'+k),val=k=>el(k)?.value.trim()||'';
 const checkRows=(key,typ,ids,except='')=>{
  let opts=p[typ].filter(x=>x.id!==except);
  return opts.length?`<div class="check-list" id="ed_${key}">${opts.map(x=>`<label><input type="checkbox" name="pick_${key}" value="${esc(x.id)}" ${ids.includes(x.id)?'checked':''}><span>${esc(clip(titleOf(typ,x),50))} ${x.module==='core'?'':pill(byName('modules',x.module),'purple')}</span></label>`).join('')}</div>`:`<small>아직 선택 가능한 ${labels[typ]} 항목이 없어요.</small>`
 };
 const checked=k=>Array.from($('editform').querySelectorAll(`input[name="pick_${k}"]:checked`),x=>x.value);
 const scene=()=>pick('scene',t==='missions'?'시작 장면':'연결할 장면','scenes',true);
 const missing=(type)=>`<div class="notice warn full">먼저 ${labels[type]} 항목을 만들어야 해요. ${btn(labels[type]+' 만들기',()=>edit(type),'mini','plus')}</div>`;
 if(['posts','dms'].includes(t)&&!p.people.length)fields+=missing('people');
 if(t==='people'){
  fields+=textIn('name','이름','예  한도윤',true,0,false)+textIn('handle','표시 계정','예  @doy',true,0,false)+textIn('role','역할과 관계','어떤 일을 하며 누구와 가까운가요?')+textIn('voice','말투와 대사 예시','짧은 문장으로 답한다. 모르는 일에는 단정하지 않는다.',false,2)+group('작가만 보는 설정',textIn('knows','아는 사실과 알게 된 시점','어디서 직접 봤고, 누구에게 들었나요?',false,3)+textIn('secret','숨기는 내용과 말할 조건','어떤 질문과 증거가 있어야 마음을 열까요?',false,3));
 }
 if(t==='posts'){
  fields+=pick('author','화면에 보이는 계정','people')+textIn('time','표시 시각','예  10월 13일 23:17',false,0,false)+textIn('body','게시글 또는 답글','피드에 보일 문장을 작성하세요.',true,5)+scene()+pick('parent','답글로 연결할 원글','posts',true,false,'새 게시글로 올리기',o.id)+pick('writer','실제 작성자 · 작가용','people',true,false,'표시 계정의 인물과 같음','',o.writer,'공유 계정으로 올린 글은 실제 작성자를 따로 기록할 수 있습니다.');
 }
 if(t==='dms'){
  fields+=pick('person','메시지를 받을 인물','people')+pick('scene','대화 장면','scenes')+
  textIn('question','플레이어 질문','어떤 질문을 보냈나요?',true,2)+textIn('reply','답변 · 비공개','조건을 충족하면 받을 답변입니다.',true,3)+
  group('첨부 조건',`<small>선택한 단서를 모두 붙여야 합니다. 선택하지 않으면 바로 답변합니다.</small>`+checkRows('needs','clues',o.needs)+textIn('fallback','자료가 부족할 때의 답변','어떤 글 보고 물은 건지 같이 보내 줄래?',false,2))+
  textIn('summary','공개해도 되는 한 문장','허용한 내용이 없다면 비워 두세요.',false,2,true,o.summary,'여기에 적은 요약만 공개용으로 쓸 수 있습니다. DM 원문은 옮기지 않습니다.');
 }
 if(t==='scenes'){
  fields+=textIn('title','장면 제목','예  엇갈린 두 시계',true)+choose('kind','장면 유형',{normal:'일반 장면',ending:'결말'},true)+textIn('body','본문과 연출','플레이어가 이 장면에서 보고 듣는 것',false,5);
  if(!prev){
    fields+=group('장면을 흐름도에 연결하기',
      pick('connect','어디에서 들어오나요?','scenes',true,false,'일단 독립 장면으로 두기','',conn)+textIn('connectLabel','들어오는 선택지 문구','예  조사하기',false,0,true,'계속하기')+
      pick('out','어디로 나가나요?','scenes',true,false,'다음 선택지는 나중에 추가','', '')+textIn('outLabel','나가는 선택지 문구','예  피드로 돌아가기',false,0,true,'다음으로'));
    init.push(()=>{let show=()=>{el('connectLabel').parentElement.hidden=!val('connect');el('outLabel').parentElement.hidden=!val('out');el('out').parentElement.hidden=val('kind')==='ending';if(val('kind')==='ending'){el('out').value='';el('outLabel').parentElement.hidden=true}};for(let k of ['connect','out','kind'])el(k).onchange=show;show()})
  }else if(p.start===o.id)fields+='<div class="notice full">이 사건의 시작점입니다. 시작점은 사건 관리에서 바꿀 수 있습니다.</div>';
 }
 if(t==='choices'){
  fields+=textIn('label','선택지 문구','예  도윤에게 시각을 묻기',true)+pick('from','출발 장면','scenes')+pick('to','도착 장면','scenes')+choose('action','행동',actions)+field('order','같은 장면 안의 표시 순서',`<input id="ed_order" required type="number" min="0" max="2147483647" step="1" value="${o.order}">`,false)+`<div id="nearChoices" class="full soft"></div>`;
  init.push(()=>{
   let update=()=>{let from=val('from'),to=val('to'),list=p.choices.filter(c=>c.from===from&&c.id!==o.id).sort((a,b)=>a.order-b.order);
   $('nearChoices').innerHTML='<b>같은 장면의 다른 선택지</b>'+ (list.map(x=>`<p class="smallcopy">${x.order}　${esc(x.label)} → ${esc(byName('scenes',x.to))}</p>`).join('')||'<small>첫 번째 선택지예요.</small>');
   let m=[from,to].map(s=>get(p,'scenes',s)?.module).find(a=>a&&a!=='core');if(m)el('module').value=m;
   if(get(p,'scenes',from)?.kind==='ending')el('action').value='preview_replay';else if(val('action')==='preview_replay')el('action').value='navigate'};
   el('from').onchange=()=>{el('order').value=nextOrder(p,val('from'));update()};el('to').onchange=update;update()
  })
 }
 if(t==='clues'){
  if(isNew&&!p.posts.length)o.sourceType='scenes';
  const fromOrigin=p.clues.find(x=>x.origin===o.origin&&x.id!==o.id);
  fields+=textIn('title','단서 이름','예  카메라 시각 비교',true)+scene()+choose('sourceType','어디서 얻나요?',{posts:'공개 글·답글',dms:'비공개 DM',scenes:'장면에서 발견'})+pick('source','원자료',o.sourceType)+
   textIn('fact','확인할 수 있는 사실','예  카메라가 서버보다 7분 빠르다.',true,2)+textIn('limit','확정할 수 없는 것','이 자료만으로 결론 내리면 안 되는 내용',false,2)+
   sel('originMode','다른 단서와 같은 관찰인가요?',(prev?opt('keep','기존 관찰 유지'+(fromOrigin?' · '+fromOrigin.title:''),'keep'):'')+opt('new','별개의 관찰로 기록',prev?'':'new')+p.clues.filter(x=>x.id!==id).map(x=>opt(x.id+'#ref','같은 관찰 · '+x.title,'')).join(''),true,true,'예를 들어 한 사람의 같은 측정값을 답글과 DM으로 얻었다면 같은 관찰입니다. 두 개의 독립된 증언으로 세지 않습니다.');
  init.push(()=>{
   const hint=()=>{let x=get(p,val('sourceType'),val('source'));if(x){if(x.module!=='core')el('module').value=x.module;if(isNew)el('scene').value=x.scene||x.id}};
   el('sourceType').onchange=()=>{let st=val('sourceType');el('source').innerHTML=options(p,st,'',p[st].length?'원자료 선택':'먼저 '+labels[st]+'을 추가하세요')};el('source').onchange=hint
  });
 }
 if(t==='missions'){
  const prompts=['처음 확인할 곳','한 걸음 더 보여 줄 내용'];
  const hints=Array.from({length:Math.max(2,o.hints.length)},(_,i)=>
   textIn('hint'+(i+1),'힌트 '+(i+1),prompts[i]||'',false,2,true,o.hints[i]||''));
  fields+=textIn('title','미션 제목','예  게시자 확인',true)+choose('kind','진행 분류',{main:'본편',side:'선택 조사'})+pick('scene','진입 장면','scenes')+textIn('question','플레이어에게 보일 질문','확인해야 할 내용은 무엇인가요?',true,2)+
  group('필요한 근거',`<small>칸마다 후보 중 하나를 골라야 합니다. 서로 다른 칸에서 같은 관찰을 중복으로 인정하지 않습니다.</small><div class="stack" id="slotList"></div>${btn('근거 칸 추가',()=>addSlot({label:'',options:[]}),'tone','plus')}`+(!p.clues.length?'<small>단서를 먼저 만든 뒤 근거 칸을 추가하세요.</small>':''))+
  group('판정과 다음 이동',textIn('answer','허용할 정답 · 작가용','조작과 결론을 구체적으로 작성하세요.',true,2)+`<div class="fields">${pick('success','성공하면','scenes')}${pick('retry','다시 시도하면','scenes')}</div><small>미션 판정 후 이동 계획입니다. 장면의 선택지 경로는 별도로 편집합니다.</small>`)+
  group('선행 미션과 단계별 힌트',checkRows('requires','missions',o.requires,o.id)+hints.join(''));
  init.push(()=>o.slots.forEach(s=>addSlot(s)))
 }
 let issued=0;
 function addSlot(s){
  let k='slot'+(++issued),item=document.createElement('div');item.className='soft stack';item.dataset.slot=k;
  item.innerHTML=`<div class="row"><input aria-label="근거 칸 이름" id="ed_${k}_name" placeholder="예  시계 차이" required maxlength="90" value="${esc(s.label)}">${ib('이 근거 칸 제거',()=>item.remove(),'trash')}</div>${checkRows(k,'clues',s.options)}`;$('slotList').append(item)
 }
 fields+=pick('module','함께 켜고 끌 모듈','modules',true,true,'모듈 선택','',o.module,'공통 자료는 기본 진행에 두세요. 다른 장면으로 바꿨다면 이 설정도 확인하세요.');
 if(prev){
  let back=incoming(p,t,id);
  if(back.length)fields+=`<details class="full soft"><summary>이 항목을 사용하는 곳 ${back.length}개</summary><div style="padding-top:8px">${back.map(a=>`<div class="smallcopy">${kindsLabel[a.type]||'사건'} · ${esc(clip(titleOf(a.type,a.obj),48))}  /  ${esc(a.ref.label)}</div>`).join('')}</div></details>`;
  extra=btn('삭제',()=>deleteBox(t,o.id),'danger mini','trash');
 }
 function submit(){
  let x=clone(o);
  for(let k of Object.keys(x))if(el(k)&&typeof o[k]==='string')x[k]=val(k);
  if(t==='people'&&!x.handle.startsWith('@'))x.handle='@'+x.handle;
  if(t==='people'&&!/^@\S+$/u.test(x.handle))throw Error('계정은 띄어쓰기 없이 적어 주세요.');
  if(t==='choices'){
   x.order=el('order').valueAsNumber;
   if(p.choices.some(a=>a.id!==x.id&&a.from===x.from&&a.order===x.order))throw Error('같은 장면에서 이미 쓰는 순서입니다. 다른 숫자를 골라 주세요.')
  }
  if(t==='dms')x.needs=checked('needs');
  if(t==='clues'){
   let mode=val('originMode');if(mode==='new')x.origin='origin_'+slug();else if(mode!=='keep')x.origin=get(p,'clues',mode.split('#')[0]).origin;
  }
  if(t==='missions'){
   // 원고에 없던 빈 입력칸은 저장하지 않는다. 기존 힌트는 순서와 공백을 보존한다.
   x.hints=Array.from({length:Math.max(2,o.hints.length)},(_,i)=>el('hint'+(i+1)).value);
   while(x.hints.length>o.hints.length&&!x.hints.at(-1).trim())x.hints.pop();
   x.requires=checked('requires');x.slots=[...$('slotList').children].map(d=>({label:val(d.dataset.slot+'_name'),options:checked(d.dataset.slot)}));
   if(x.slots.some(s=>!s.label||!s.options.length))throw Error('근거 칸마다 이름과 한 개 이상의 단서를 정해 주세요.')
  }
  let q=clone(p);
  if(prev)q[t][q[t].findIndex(a=>a.id===id)]=x;else q[t].push(x);
  if(t==='scenes'&&isNew){
   let connect=(from,to,label)=>{
    if(!label)throw Error('연결할 선택지의 문구를 입력하세요.');
    let fr=get(q,'scenes',from),dest=get(q,'scenes',to),module=fr.module!=='core'?fr.module:dest.module;
    let action=fr.kind==='ending'?'preview_replay':fr.module!==dest.module?(dest.module==='core'?'exit_side':'enter_side'):'navigate';
    q.choices.push({id:newid('choices'),from,to,label,action,order:nextOrder(q,from),module})
   };
   if(val('connect'))connect(val('connect'),x.id,val('connectLabel'));
   if(val('out')&&x.kind!=='ending')connect(x.id,val('out'),val('outLabel'))
  }
  if(t==='scenes'&&prev&&prev.kind!==x.kind){
   if(x.id===p.start&&x.kind==='ending')throw Error('시작점을 다른 장면으로 옮긴 뒤 결말로 바꿔 주세요.');
   if(q.choices.some(c=>c.from===x.id))throw Error('이 장면에서 나가는 선택지를 먼저 옮기거나 제외한 뒤 유형을 바꿔 주세요.')
  }
  checkShape(q);
  let failures=addedIssues(p,q),strict=failures.filter(y=>!y.route);
  if(strict.length)throw Error(strict[0].msg+' · '+clip(titleOf(strict[0].type,get(q,strict[0].type,strict[0].id)||x),42));
  if(t==='scenes')focused=x.id;
  saveProject(q,labels[t]+(isNew?' 추가':' 수정')+' 완료'+(failures.length?' · 확인할 연결 '+failures.length+'건이 남았어요.':''))
 }
 modal(labels[t]+(isNew?' 추가':' 수정'),`<div class="fields">${fields}</div>`,isNew?'추가하기':'변경 적용',submit,extra);init.forEach(f=>f());
 if(['posts','dms','missions'].includes(t)){
  el('scene').onchange=()=>{let s=get(p,'scenes',val('scene'));if(s&&s.module!=='core')el('module').value=s.module}
 }
}
function deleteBox(t,id){
 let p=current(),x=get(p,t,id),back=incoming(p,t,id).filter(r=>r.type!==t||r.obj.id!==id);
 if(!x)return;
 let content=`<h3>${esc(clip(titleOf(t,x),120))}</h3>`;
 if(back.length)content+=`<div class="notice warn">이 항목을 ${back.length}곳에서 사용합니다. 삭제하려면 대신 연결할 ${labels[t]} 항목을 고르세요.</div><div class="soft" style="max-height:180px;overflow:auto">${back.map(r=>`<p class="smallcopy">${kindsLabel[r.type]||'사건'} · ${esc(clip(titleOf(r.type,r.obj),54))}　/　${esc(r.ref.label)}</p>`).join('')}</div>
 <label class="field"><b>대신 연결할 항목</b><select id="replacement">${options(p,t,'','선택하세요',id)}</select></label>`;
 else content+='<p>이 항목을 직접 참조하는 다른 원고가 없습니다. 작업본에서 제외해도 되돌릴 수 있습니다.</p>';
 content+='<div id="removeImpact"></div><label class="checklabel" id="acceptImpact" hidden><input type="checkbox" id="acceptDraft">경로 문제를 확인했습니다. 미완성 초안으로 유지합니다.</label>';
 let proposal=null;
 function preview(){
  let output=$('removeImpact'),repl=$('replacement')?.value;proposal=null;$('acceptImpact').hidden=true;$('acceptDraft').checked=false;
  if(back.length&&!repl){output.textContent='';return}
  try{
   let q=removeRebind(p,t,id,repl||'');checkShape(q);
   let problems=addedIssues(p,q);let unsafe=problems.some(i=>!i.route);
   if(!unsafe)proposal=q;
   output.innerHTML=problems.length?`<div class="notice warn"><b>${unsafe?'대체할 항목을 다시 고르세요':'경로 문제가 '+problems.length+'건 생깁니다'}</b>${problems.slice(0,7).map(i=>`<p>${esc(i.type==='project'?q.title:clip(byName(i.type,i.id,q),35))} · ${esc(i.msg)}</p>`).join('')}</div>`:'<div class="notice">새로 끊어지는 연결은 없습니다.</div>';
   $('acceptImpact').hidden=unsafe||!problems.length
  }catch(e){output.textContent=e.message}
 }
 modal(labels[t]+' 삭제 검토',content,back.length?'연결 변경 후 삭제':'작업본에서 삭제',()=>{
  if(!proposal)throw Error('대체할 수 있는 항목을 선택하거나 연결된 원고부터 고쳐 주세요.');
  if(!$('acceptImpact').hidden&&!$('acceptDraft').checked)throw Error('경로가 막히는 위치를 먼저 확인하세요.');
  if(t==='scenes'&&focused===id)focused='';
  saveProject(proposal,'작업본에서 삭제했어요. 되돌리기로 복원할 수 있습니다.')
 },'',true);
 if($('replacement'))$('replacement').onchange=preview;preview()
}
