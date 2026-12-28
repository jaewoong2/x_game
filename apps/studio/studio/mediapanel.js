// 미디어 파일은 작가의 폴더에 둔다. 작업본에는 승인한 파일의 이름과 체크섬만 저장한다.
let mediaFilters={kind:'',scene:'',status:''};
const stagedMedia=new Map();
function renderMedia(content,p){
 const entry=currentEntry(),items=Media.list(entry),scenes=maps(activeProject(p).scenes);
 const selected=new Set();
 const stagedKey=i=>JSON.stringify([p.id,i.id]);
 function candidate(i){
  const draft=stagedMedia.get(stagedKey(i));
  if(i.status!=='ready'||draft?.version!==i.version||draft.source!==i.source||
   draft.fields!==JSON.stringify(i.fields))return null;
  return draft.file;
 }
 function stageFiles(files){
  const matches=Media.matchFiles(entry,items,files);
  for(const item of items){
   const file=matches.get(item.id);
   if(file)stagedMedia.set(stagedKey(item),{file,version:item.version,source:item.source,fields:JSON.stringify(item.fields)});
  }
  draw();
  toast(files.length+'개 중 '+matches.size+'개를 찾았어요. 파일 검토에서 확인해 주세요.');
 }
 const title=item=>item.label+' / '+item.title;
 const summary=items.reduce((counts,i)=>{counts[i.status]=(counts[i.status]||0)+1;return counts},{});
 if(!scenes.has(mediaFilters.scene))mediaFilters.scene='';
 function commit(changes){
  if(currentEntry()!==entry||tab!=='media')throw Error('작업본이 바뀌었어요. 미디어 목록을 다시 열어 주세요.');
  const next=clone(workspace),row=next.cases.find(x=>x.p.id===p.id);
  row.media=Media.update(entry,changes);
  row.rev++;
  for(const {item} of changes)stagedMedia.delete(stagedKey(item));
  changeWork(next,changes.length+'건을 저장했어요. 파일은 원래 폴더에 보관해 주세요.','media');
 }
 function editBrief(item){
  const f=item.fields;
  modal(title(item),'<div class="notice">'+esc(item.context)+(item.script?'<p>녹음할 대사와 자막</p><p class="mediaText">'+esc(item.script)+'</p>':'')+'</div>'+
   (item.status==='stale'?'<p class="notice warn">원문이 바뀌었어요. 새 원문과 제작 지시를 대조해 주세요.</p>':'')+
   '<label class="checklabel"><input type="checkbox" id="useMedia" '+(f.enabled?'checked':'')+'>이 자료를 제작해요</label>'+
   '<div class="field"><label for="mediaBrief">제작 지시</label><textarea id="mediaBrief" rows="4" maxlength="2000">'+esc(f.brief)+'</textarea></div>'+
   '<div class="field"><label for="mediaAlt">대체 설명</label><textarea id="mediaAlt" rows="3" maxlength="2000">'+esc(f.description)+'</textarea></div>'+
   (item.file?'<p class="notice warn">기존 파일은 '+esc(item.file.name)+'입니다. 원문이나 지시가 달라지면 다시 승인해야 해요.</p>':''),'지시 저장',
   ()=>commit([{item,fields:{enabled:$('useMedia').checked,brief:$('mediaBrief').value.trim(),description:$('mediaAlt').value.trim()}}]));
 }
 function reviewFile(item){
  let reviewed=null,url='';
  const tag=item.medium==='image'?'img':item.medium;
  const accept=Media.formats[item.medium].map(x=>'.'+x).join(',');
  modal(title(item),'<div class="notice">'+esc(item.fields.brief)+'<p>대체 설명 / '+esc(item.fields.description)+'</p></div>'+
   (item.script?'<p class="mediaText">'+esc(item.script)+'</p>':'')+
   (item.file?'<p>승인한 파일 / '+esc(item.file.name)+'</p>':'')+
   '<div class="field"><label for="mediaFile">파일 선택 (최대 64 MiB)</label><input id="mediaFile" type="file" accept="'+accept+'"></div>'+
   '<div id="mediaPreview"></div><p role="status" id="mediaCheck"></p>'+
   '<label class="checklabel"><input id="mediaOK" type="checkbox" required>원문과 대체 설명을 대조했고 사용할 권리를 확인했어요.</label>',
   item.file?'파일 교체 승인':'파일 승인',()=>{
    if(!reviewed||!$('mediaOK').checked)throw Error('파일을 열어 확인한 뒤 승인해 주세요.');
    commit([{item,fields:item.fields,file:reviewed}]);
   });
  const input=$('mediaFile'),box=$('mediaPreview'),status=$('mediaCheck');
  const release=()=>{if(url)URL.revokeObjectURL(url);url=''};
  $('modal').addEventListener('close',release,{once:true});
  let pending;
  async function load(file){
   reviewed=null;release();box.replaceChildren();$('mediaOK').checked=false;
   pending=file;
   const fresh=()=>currentEntry()===entry && $('mediaFile')===input && pending===file && $('modal').open;
   if(!file){status.textContent='';return}
   status.textContent='파일을 확인하고 있어요…';
   try{
    const info=await Media.inspect(item,file);
    if(!fresh())return;
    const player=document.createElement(tag);
    if(tag==='img')player.alt=item.fields.description;
    else {player.controls=true;player.preload='auto'}
    const live=()=>fresh()&&box.firstChild===player;
    player.addEventListener(tag==='img'?'load':'loadeddata',()=>{
     if(!live())return;
     reviewed=info;
     status.textContent=!item.file?file.name+' 파일을 확인해 주세요.':item.file.sha256===info.sha256?'승인한 파일과 내용이 같아요.':'승인한 파일과 내용이 달라요. 교체할지 확인해 주세요.';
    });
    player.onerror=()=>{if(live()){reviewed=null;status.textContent='파일을 열 수 없어요. 다른 파일을 선택해 주세요.'}};
    box.append(player);
    url=URL.createObjectURL(file);player.src=url;
   }catch(e){if(fresh())status.textContent=e.message}
  }
  input.onchange=()=>load(input.files[0]);
  const staged=candidate(item);
  if(staged)load(staged);
 }
 function selection(){
  const rows=items.filter(i=>selected.has(i.id));
  if(!rows.length)throw Error('목록에서 미디어를 먼저 선택해 주세요.');
  return rows;
 }
 function ask(){
  const chosen=selection();
  if(chosen.length>40)throw Error('한 번에 40건까지 제안받을 수 있어요.');
  const restricted=chosen.filter(i=>i.publicText===null).length;
  modal('AI에 제작 지시 요청하기',
   '<p>기본 요청에는 프로필, 공개 글과 일반 장면 제목만 넣어요. 선택한 '+chosen.length+'건 중 DM과 결말에 속한 '+restricted+'건은 제외해요. 외부로 직접 보내기 전에 내용을 읽어 주세요.</p>'+
   '<label class="checklabel"><input id="mediaPrivate" type="checkbox">선택한 자료의 비공개 대사와 장면 본문도 포함</label>'+
   '<div class="field"><label for="mediaPrompt">AI에 전달할 요청문</label><textarea id="mediaPrompt" rows="7" readonly></textarea></div>'+
   '<div class="field"><label for="mediaReply">AI가 제안한 제작 지시</label><textarea id="mediaReply" rows="6" autocomplete="off" spellcheck="false"></textarea></div>',
   '제안 검토',()=>{
    if(!scope.length)throw Error('공개할 자료를 선택하거나 비공개 자료를 포함해 주세요.');
   const changes=Media.preview(entry,scope,$('mediaReply').value);
    const diff=changes.map(({item,fields})=>'<article class="box stack"><h3>'+esc(title(item))+'</h3>'+
     '<p>기존 / '+esc(item.fields.enabled?item.fields.brief+' '+item.fields.description:'사용 안 함')+'</p>'+
     '<p>제안 / '+esc(fields.enabled?fields.brief+' '+fields.description:'사용 안 함')+'</p>'+
     (item.script?'<p class="mediaText">'+esc(item.script)+'</p>':'')+'</article>').join('');
    modal('제작 지시 '+changes.length+'건 검토', '<p class="notice warn">지시를 변경한 자료는 새 파일을 승인할 때까지 제작 대기로 돌아가요.</p>'+diff,
     '제작 지시 적용',()=>commit(changes));
   });
  let scope=[];
  const sync=()=>{
   const priv=$('mediaPrivate').checked;
   scope=chosen.filter(i=>priv||i.publicText!==null);
   $('mediaReply').value='';
   $('mediaPrompt').value=scope.length?Media.prompt(entry,scope,priv):'공개할 자료가 없어요. 비공개 자료를 포함할지 확인해 주세요.';
  };
  $('mediaPrivate').onchange=sync;sync();
 }
 function exportJobs(){
  const chosen=selection(),data=Media.jobs(entry,chosen);
  modal('제작 목록 내보내기','<p class="notice warn">선택한 '+chosen.length+'건의 원문과 제작 지시, 승인한 파일 정보가 들어가요. DM과 결말이 포함될 수 있어요. 비공개 폴더에 보관해 주세요.</p><p>완성한 파일은 output에 확장자를 붙여 저장하세요. ‘여러 파일 연결’에서 제작 대기 중인 항목과 맞춰 볼 수 있어요.</p>'+
   '<label for="jobPreview">저장할 내용</label><textarea readonly id="jobPreview" rows="10"></textarea>',
   '목록 저장',()=>{
    projDownload(p.id+'-media-r'+entry.rev+'.json',new Blob([JSON.stringify(data,null,2)],{type:'application/json'}));
    closeBox();
   });
  $('jobPreview').value=JSON.stringify(data,null,2);
 }
 function filter(id,key,label,options){
  return '<div class="field"><label for="'+id+'">'+label+'</label><select id="'+id+'">'+opt('','전체',mediaFilters[key])+
   options.map(([v,name])=>opt(v,name,mediaFilters[key])).join('')+'</select></div>';
 }
 content.innerHTML=heading('미디어 제작','작가가 제작 지시를 정하고 완성한 파일을 직접 확인해요. 작업본에는 파일 이름과 검토 기록을 저장해요.',
  btn('여러 파일 연결',()=>$('mediaBatch').click(),'','load')+
  '<input type="file" multiple hidden id="mediaBatch" aria-label="제작 목록에 맞는 파일 선택">'+btn('제작 목록 내보내기',exportJobs,'','save')+btn('AI에 요청하기',ask,'main','ai'))+
  '<section class="box stack"><div class="wraprow">'+Object.entries(Media.states).map(([k,v])=>pill(v+' '+(summary[k]||0),k==='stale'?'warn':k==='approved'?'ok':'')).join('')+'</div>'+
  '<div class="mediaFilters">'+filter('mediaKind','kind','종류',Object.entries(Media.kinds).map(([k,v])=>[k,v[0]]))+
  filter('mediaScene','scene','장면',[...scenes].map(([id,row])=>[id,row.title]))+
  filter('mediaStatus','status','상태',Object.entries({...Media.states,arrived:'파일 도착'}))+'</div>'+
  '<div class="apart"><label class="checklabel"><input type="checkbox" id="mediaAll">현재 목록에서 앞의 40건 선택</label><span id="mediaCount" role="status"></span></div></section>'+
  '<section class="box listbox" id="mediaRows" aria-label="미디어 목록"></section>';
 $('mediaBatch').onchange=()=>{
  const input=$('mediaBatch');
  if(input.files.length)stageFiles(input.files);
  input.value='';
 };
 let visible;
 const count=()=>{$('mediaCount').textContent=visible.length+'건 중 '+selected.size+'건 선택'};
 function draw(){
  selected.clear();$('mediaAll').checked=false;
  visible=items.filter(i=>Object.entries(mediaFilters).every(([k,v])=>!v||(k==='status'&&v==='arrived'?!!candidate(i):i[k]===v)));
  $('mediaRows').innerHTML=visible.map(i=>{
   const canReview=['ready','approved'].includes(i.status);
   return '<article class="listrow"><label class="checklabel grow"><input type="checkbox" name="media" value="'+esc(i.id)+'"><span><b>'+esc(title(i))+'</b><small>'+
    esc(clip(i.script||i.context||i.id,75))+'</small>'+(i.file?'<small>'+esc(i.file.name)+'</small>':'')+'</span></label>'+
    pill(candidate(i)?'파일 도착':Media.states[i.status],i.status==='stale'?'warn':i.status==='approved'?'ok':'')+
    '<div class="actionsbar">'+btn('제작 지시',()=>editBrief(i),'mini')+
    (canReview?btn('파일 검토',()=>reviewFile(i),'mini tone'):'')+'</div></article>';
  }).join('')||'<p class="notice">조건에 맞는 자료가 없어요. 다른 종류나 장면을 골라 주세요.</p>';
  count();
 }
 for(const [id,k] of [['mediaKind','kind'],['mediaScene','scene'],['mediaStatus','status']]){
  $(id).onchange=()=>{mediaFilters[k]=$(id).value;draw()};
 }
 $('mediaAll').onchange=()=>{
  selected.clear();
  $('mediaRows').querySelectorAll('input').forEach((input,n)=>{
   input.checked=$('mediaAll').checked&&n<40;
   if(input.checked)selected.add(input.value);
  });
  count();
 };
 $('mediaRows').onchange=e=>{
  const input=e.target;
  if(input.checked)selected.add(input.value);else selected.delete(input.value);
  $('mediaAll').checked=false;count();
 };
 draw();
}
