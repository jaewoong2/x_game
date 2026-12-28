
'use strict';
const labels={scenes:'장면',choices:'선택지',people:'인물',posts:'게시글',dms:'DM',clues:'단서',missions:'미션'};
const pageNames={...labels,flow:'전체 흐름도',project:'사건 관리',audit:'연결 검사',ai:'AI 초안',media:'미디어 제작',help:'사용 안내'};
const kinds=Object.keys(labels), kindsAll=[...kinds,'modules'];
const kindsLabel={...labels,modules:'모듈'};
const actions={ask:'질문·사과',check_comparison:'대조 확인',confirm_conclusion:'결론 확정',enter_side:'선택 조사 진입',exit_side:'선택 조사 복귀',navigate:'이동',open_comparison:'대조 열기',open_record:'기록 열기',preview_replay:'결말 후 다시 보기',revise:'재시도',send_request:'요청 보내기',submit_summary:'요약 제출'};
const clone=o=>JSON.parse(JSON.stringify(o)),validId=s=>typeof s==='string'&&/^[a-z][a-z0-9_-]{0,63}$/.test(s)&&!['constructor','prototype','__proto__'].includes(s),maps=(arr)=>new Map(arr.map(x=>[x.id,x])),unique=a=>[...new Set(a)];
const slug=()=>{let b=new Uint32Array(2);crypto.getRandomValues(b);return [...b].map(x=>x.toString(36)).join('')};
const newid=t=>({scenes:'sc',choices:'ch',people:'p',posts:'post',dms:'dm',clues:'src',missions:'m',modules:'mod',project:'case'}[t]||'id')+'_'+slug();
function defaults(t){
 let z={
  scenes:{title:'',body:'',kind:'normal'},
  choices:{from:'',to:'',label:'',action:'navigate',order:10},
  people:{name:'',handle:'',role:'',voice:'',knows:'',secret:''},
  posts:{author:'',writer:'',scene:'',parent:'',time:'',body:''},
  dms:{person:'',scene:'',question:'',reply:'',needs:[],fallback:'',summary:''},
  clues:{title:'',scene:'',sourceType:'posts',source:'',origin:'',fact:'',limit:''},
  missions:{title:'',scene:'',kind:'main',question:'',slots:[],answer:'',hints:['',''],success:'',retry:'',requires:[]}
 };return t==='modules'?{id:'',title:'',enabled:true}:{id:'',module:'core',...z[t]}
}
function starter(title='새 사건',caseID=newid('project')){
 const a=(t,o)=>Object.assign(defaults(t),o);
 return {id:caseID,title,description:'',start:'sc_start',modules:[{id:'core',title:'기본 진행',enabled:true},{id:'extra',title:'선택 조사',enabled:true}],
 scenes:[a('scenes',{id:'sc_start',title:'첫 게시물'}),a('scenes',{id:'sc_extra',title:'선택 조사',module:'extra'}),a('scenes',{id:'sc_end',title:'마침',kind:'ending'})],
 choices:[a('choices',{id:'ch_next',from:'sc_start',to:'sc_end',label:'다음으로'}),a('choices',{id:'ch_side',from:'sc_start',to:'sc_extra',label:'선택 조사 시작',order:20,module:'extra',action:'enter_side'}),a('choices',{id:'ch_back',from:'sc_extra',to:'sc_start',label:'본문으로 돌아가기',module:'extra',action:'exit_side'})],
 people:[],posts:[],dms:[],clues:[],missions:[]}
}
function get(p,t,id){return p[t]?.find(x=>x.id===id)}
function titleOf(t,o){if(!o)return '연결 없음';return (o.name||o.title||o.label||o.question||o.body||'이름 없음').replace(/\s+/g,' ').trim().slice(0,90)}
function nextOrder(p,from){return Math.max(0,...p.choices.filter(x=>x.from===from).map(x=>x.order))+10}
function activeProject(p){let allow=new Set(p.modules.filter(m=>m.enabled).map(m=>m.id)),z={...p};for(let t of kinds)z[t]=p[t].filter(o=>allow.has(o.module));let available=maps(z.clues);z.missions=z.missions.map(m=>({...m,slots:m.slots.map(s=>({...s,options:s.options.filter(x=>available.has(x))}))}));return z}
// 사건 원고, 작업본과 AI 변경안에서 중복 키가 덮어써지지 않도록 같은 검사를 사용한다.
function parseStudioJSON(data,invalid){
 const fail=msg=>{throw Error(msg)},reserved=new Set(['__proto__','prototype','constructor']);
 let result;
 try{result=JSON.parse(data)}catch(e){fail(invalid)}
 // 이미 JSON 구문을 확인했으므로 토큰 단위로 중복·유해 키만 검사한다.
 const stack=[];
 for(const token of data.matchAll(/"(?:\\.|[^"\\])*"\s*:?|[{}\[\]]/g)){
  const v=token[0];
  if(v==='{'||v==='['){stack.push(new Set());if(stack.length>12)fail('중첩된 항목이 너무 많아요.')}
  else if(v==='}'||v===']')stack.pop();
  else if(v.endsWith(':')){
   const key=JSON.parse(v.slice(0,-1)),seen=stack[stack.length-1];
   if(reserved.has(key))fail('지원하지 않는 예약 키가 포함돼 있어요.');
   if(seen.has(key))fail('같은 필드를 두 번 적은 곳이 있어요. 한 값만 남겨 주세요.');
   seen.add(key);
  }
 }
 return result;
}
if(typeof module==='object'&&module.exports)module.exports={parseStudioJSON};
function checkShape(p){
 const fail=m=>{throw new Error(m)},str=x=>typeof x==='string'&&x.length<=30000&&!/[\u0000\uD800-\uDFFF]/u.test(x),arr=a=>Array.isArray(a)&&a.length<=3000;
 if(!p||!validId(p.id)||!str(p.title)||!p.title.trim()||!str(p.description)||!validId(p.start))fail('사건 이름 또는 시작 정보가 올바르지 않아요.');
 for(let k of Object.keys(p))if(!['id','title','description','start',...kindsAll].includes(k))fail('지원하지 않는 사건 속성입니다.');
 for(let t of kindsAll){
  if(!arr(p[t]))fail(kindsLabel[t]+' 목록 형식이 맞지 않아요.');
  let ids=new Set(),d=defaults(t);
  for(let o of p[t]){
   if(!o||!validId(o.id)||ids.has(o.id))fail(kindsLabel[t]+'의 식별자가 잘못됐거나 중복돼요.');
   ids.add(o.id);
   if(t==='posts'&&!Object.hasOwn(o,'writer'))o.writer='';
   for(let k of Object.keys(o))if(!Object.hasOwn(d,k))fail(kindsLabel[t]+'에 지원하지 않는 항목이 있어요.');
   for(let [k,v] of Object.entries(d)){
    const a=o[k]; if(k==='slots'){
      if(!arr(a)||a.some(s=>!s||!str(s.label)||!arr(s.options)||s.options.some(id=>!validId(id))||Object.keys(s).some(k=>!['label','options'].includes(k))))fail('근거 칸이 올바르지 않아요.');
    }else if(Array.isArray(v)){if(!arr(a)||a.some(x=>k==='hints'?!str(x):!validId(x)))fail(k+' 목록을 확인하세요.')}
    else if(typeof v==='string'?!str(a):typeof v==='number'?(!Number.isSafeInteger(a)||a<0||a>2147483647):typeof a!=='boolean')fail(kindsLabel[t]+' 항목 형식 오류 · '+k)
   }
   if(t!=='modules'&&!validId(o.module))fail('모듈 식별자가 없어요.');
   if(t==='choices'&&!Object.hasOwn(actions,o.action))fail('처리할 수 없는 행동이에요.');
   if(t==='scenes'&&!['normal','ending'].includes(o.kind)||t==='missions'&&!['side','main'].includes(o.kind)||t==='clues'&&!['posts','scenes','dms'].includes(o.sourceType))fail('유형을 확인하세요.');
   for(let f of ['from','to','scene','author','writer','parent','person','source','success','retry','origin'])if(o[f]&&!validId(o[f]))fail('연결에 잘못된 이름이 있어요 · '+f)
  }
 }
 if(!get(p,'modules','core')?.enabled||!p.scenes.length)fail('기본 진행과 한 개 이상의 장면이 필요해요.');
 return true
}
// Each relation is declared once. The editor, impact view, replacement, and checker share these links.
function refs(t,o){
 let out=[],one=(to,key,label,optional=false)=>{if(o[key]||!optional)out.push({to,key,id:o[key],label})},many=(to,key,label)=>{for(let id of o[key])out.push({to,key,id,label,many:true})};
 if(t!=='modules')one('modules','module','소유 모듈');
 if(t==='choices'){one('scenes','from','출발');one('scenes','to','도착')}
 if(['posts','dms','clues','missions'].includes(t))one('scenes','scene','연결 장면');
 if(t==='posts'){one('people','author','표시 계정');one('people','writer','실제 작성자',true);one('posts','parent','부모 글',true)}
 if(t==='dms'){one('people','person','대화 상대');many('clues','needs','필요 첨부')}
 if(t==='clues')one(o.sourceType,'source','자료 출처');
 if(t==='missions'){
  one('scenes','success','성공');one('scenes','retry','재시도');many('missions','requires','선행 미션');
  o.slots.forEach((s,i)=>s.options.forEach(id=>out.push({to:'clues',key:'slots',id,label:s.label||'근거',slot:i})))
 }
 return out
}
function incoming(p,t,id){
 let out=[];
 for(let typ of kinds)for(let row of p[typ])for(let ref of refs(typ,row))if(ref.to===t&&ref.id===id)out.push({type:typ,obj:row,ref});
 if(t==='scenes'&&p.start===id)out.unshift({type:'project',obj:p,ref:{key:'start',label:'시작 장면'}});
 return out
}
function removeRebind(p,t,id,other=''){
 let q=clone(p),back=incoming(q,t,id).filter(x=>x.type!==t||x.obj.id!==id);
 if(other===id||other&&!get(q,t,other))throw Error('바꿔 연결할 항목을 확인하세요.');
 if(back.length&&!other)throw Error('먼저 기존 연결을 옮겨야 해요.');
 for(let {obj,ref:r} of back){
  if(r.key==='slots'){let v=obj.slots[r.slot];v.options=unique(v.options.map(s=>s===id?other:s))}
  else if(r.many)obj[r.key]=unique(obj[r.key].map(s=>s===id?other:s))
  else obj[r.key]=other;
 }
 q[t]=q[t].filter(x=>x.id!==id);return q
}
function walk(initial,edges,rev=false){
 let out=new Set(initial),q=[...out],g=new Map();
 for(let e of edges){let x=rev?e.to:e.from,y=rev?e.from:e.to;if(!g.has(x))g.set(x,[]);g.get(x).push(y)}
 for(let i=0;i<q.length;i++)for(let y of g.get(q[i])||[])if(!out.has(y)){out.add(y);q.push(y)}
 return out
}
function audit(p){
 let a=activeProject(p),issues=[],used=new Set(),idx={},live={},req={scenes:['title'],choices:['label'],people:['name'],posts:['body'],dms:['question','reply'],clues:['title','fact','origin'],missions:['title','question','answer'],modules:['title']};
 for(let t of kindsAll){idx[t]=maps(p[t]);live[t]=maps(a[t])}
 function warn(t,o,msg,level='error',route=false){let id=o?.id||'',k=[t,id,msg].join('|');if(!used.has(k)){issues.push({type:t,id,msg,level,key:k,route});used.add(k)}}
 // 직접 편집에서는 경로가 미완성인 초안을 허용한다. 판정을 경고 문구와 분리한다.
 const routeIssue=(t,o,msg)=>warn(t,o,msg,'error',true);
 let start=idx.scenes.get(p.start);
 if(!start||start.module!=='core'||start.kind!=='normal')warn('project',p,'시작 장면을 기본 진행에서 선택하세요.');
 let ord=new Set();
 for(let t of kindsAll)for(let o of p[t]){
  if(req[t].some(k=>!o[k].trim()))warn(t,o,'필수 내용을 채워 주세요.');
  for(let r of refs(t,o)){
   let d=idx[r.to]?.get(r.id);
   if(!d){warn(t,o,r.label+' 연결이 없어요. '+(r.id||''));continue}
   if(r.to!=='modules'&&d.module!=='core'&&d.module!==o.module&&r.key!=='slots')warn(t,o,r.label+'에 다른 선택 모듈을 사용했어요. 모듈을 끄면 연결이 끊깁니다.');
  }
  if(t==='people'&&(!o.handle.startsWith('@')||/\s/.test(o.handle)||o.handle.length<2))warn(t,o,'표시 계정은 @와 이름을 붙여 적어 주세요.');
  if(t==='choices'){
   let k=o.from+'/'+o.order;if(ord.has(k))warn(t,o,'같은 장면의 표시 순서가 겹쳐요.');ord.add(k);
   if((idx.scenes.get(o.from)?.kind==='ending')!==(o.action==='preview_replay'))warn(t,o,'결말에서 출발하는 버튼은 결말 후 다시 보기를 사용하세요.')
  }
  if(t==='missions'){
   if(o.slots.length===0)warn(t,o,'근거 없이 판단하는 미션이에요. 의도한 구성인지 확인하세요.','note');
   for(let s of o.slots){
    if(!s.label.trim()||!s.options.length)warn(t,o,'비어 있는 근거 칸이 있어요.');
    if(!s.options.some(id=>['core',o.module].includes(idx.clues.get(id)?.module)))warn(t,o,'‘'+s.label+'’에 항상 사용 가능한 후보가 없어요.');
   }
   // 다른 선택 모듈을 모두 끈 뒤에도 이 미션의 각 칸에 서로 다른 관찰을 배정할 수 있어야 한다.
   const matched=new Map();
   function match(i,visited){
    for(let cid of o.slots[i].options){
     const clue=idx.clues.get(cid);
     if(!clue?.origin||!['core',o.module].includes(clue.module)||visited.has(clue.origin))continue;
     visited.add(clue.origin);
     if(!matched.has(clue.origin)||match(matched.get(clue.origin),visited)){matched.set(clue.origin,i);return true}
    }
    return false
   }
   if(o.slots.some((s,i)=>!match(i,new Set())))warn(t,o,'기본 진행과 이 미션의 모듈만으로 모든 칸을 서로 독립된 관찰로 채울 수 없어요. 같은 관찰에서 나온 자료는 한 번만 세요.')
  }
  if(t==='dms'&&o.needs.length&&!o.fallback)warn(t,o,'첨부가 빠졌을 때의 안내를 권장해요.','note');
  if(t==='clues'&&o.sourceType==='dms'&&!idx.dms.get(o.source)?.summary)warn(t,o,'DM 원문은 비공개예요. 공개 가능한 요약이 없어요.','note');
 }
 function cycles(t,dep,msg){
  let done=new Set(),path=new Set();
  function visit(id){if(path.has(id)){warn(t,idx[t].get(id),msg);return}let x=idx[t].get(id);if(!x||done.has(id))return;path.add(id);for(let y of dep(x))visit(y);path.delete(id);done.add(id)}
  for(let o of p[t])visit(o.id)
 }
 cycles('posts',o=>[o.parent].filter(Boolean),'답글이 자기 자신을 가리키거나 순환해요.');
 cycles('missions',o=>o.requires,'선행 미션이 순환해요.');
 cycles('clues',o=>o.sourceType==='dms'?(idx.dms.get(o.source)?.needs||[]):[],'필요한 단서를 그 DM에서만 받는 순환이 있어요.');
 let edges=a.choices.filter(c=>live.scenes.get(c.from)?.kind==='normal'&&live.scenes.has(c.to)),ends=a.scenes.filter(s=>s.kind==='ending').map(s=>s.id);
 let reached=walk([p.start],edges),exit=walk(ends,edges,true);
 const coreEdges=edges.filter(c=>c.module==='core'),coreEnds=ends.filter(id=>live.scenes.get(id).module==='core');
 const basic=walk([p.start],coreEdges),basicExit=walk(coreEnds,coreEdges,true);
 if(!coreEnds.length)routeIssue('project',p,'기본 진행에 결말이 없어요.');
 for(let o of a.scenes){
  if(!reached.has(o.id))routeIssue('scenes',o,'시작점에서 도달할 수 없어요.');
  else if(!exit.has(o.id))routeIssue('scenes',o,'진입 후 결말로 나갈 수 없어요.');
  else if(o.module==='core'&&!basic.has(o.id))routeIssue('scenes',o,'선택 조사를 건너뛰면 이 장면에 도달하지 못해요.');
  else if(o.module==='core'&&!basicExit.has(o.id))routeIssue('scenes',o,'선택 조사를 건너뛰면 이 장면에서 결말로 나갈 수 없어요.');
 }
 return {issues,errors:issues.filter(x=>x.level==='error'),ends:ends.length,hits:ends.filter(id=>reached.has(id)).length,active:a,dead:a.scenes.filter(x=>reached.has(x.id)&&!exit.has(x.id)).length}
}
function addedIssues(p,q){let old=new Set(audit(p).errors.map(i=>i.key));return audit(q).errors.filter(i=>!old.has(i.key))}
