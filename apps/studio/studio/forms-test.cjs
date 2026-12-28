const vm=require('node:vm'),assert=require('node:assert/strict'),fs=require('node:fs')
const doc={};let boxes=[],temp=[],checks=0;
const decode=s=>s.replace(/&lt;|&gt;|&amp;|&quot;|&#39;/g,m=>({'&lt;':'<','&gt;':'>','&amp;':'&','&quot;':'"','&#39;':"'"})[m])
class Element{
  constructor(k){this.k=k;this.dataset={};this.classList={remove(){}};this.parentElement={};this.children=[];this.value='';this.textContent='';this.checked=false;this.html='';this.open=false}
  get valueAsNumber(){return +this.value}
  get innerHTML(){return this.html}
  set innerHTML(s){
    this.html=s
    if(this.k==='modal'){temp.forEach(k=>delete doc[k]);temp=[];boxes=[]}
    if(this.k==='modal'||this.k==='dynamic')parse(s);
    else if(this.k==='ed_source')this.value=selected(s)
  }
  querySelector(){return {}}
  querySelectorAll(s){
    let k=s.match(/name="([^"]+)"/)[1];
    return boxes.filter(b=>b.name===k&&b.checked)
  }
  showModal(){this.open=true}close(){this.open=false}
  append(e){this.children.push(e);e.parentElement=this}
  remove(){this.parentElement.children=this.parentElement.children.filter(k=>k!==this);boxes=boxes.filter(b=>b.name!=='pick_'+this.dataset.slot)}
}
const add=(id,modal=true)=>{if(modal)temp.push(id);return doc[id]=new Element(id)}
for(const k of ['rail','topbar','toast','bodyArea','diagram','modal','document'])add(k,false)
function selected(s){
 let all=[...s.matchAll(/<option value="([^"]+|)"([^>]*)>/g)];
 return decode((all.find(x=>x[2].includes('selected'))||all[0]||['',''])[1])
}
function parse(s){
  for(let m of s.matchAll(/<(input|div|form|label|h2|textarea|select)([^>]*\bid="([^"]+)")([^>]*)>/g)){
   const el=add(m[3]);const tag=m[0];el.hidden=tag.includes(' hidden');
   if(m[1]==='input'){el.value=decode(tag.match(/\bvalue="([^"]*)"/)?.[1]||'');el.checked=tag.includes(' checked')}
   if(['textarea','select'].includes(m[1])){const body=s.slice(m.index+m[0].length).split('</'+m[1]+'>')[0];el.value=m[1]==='textarea'?decode(body):selected(body)}
  }
  for(let m of s.matchAll(/<input type="checkbox" name="([^"]+)" value="([^"]+)"([^>]*)>/g))boxes.push({name:m[1],value:m[2],checked:m[3].includes('checked')})
}
const ctx=vm.createContext({DEMO64:fs.readFileSync('studio/seed.json').toString('base64'),DRAFT64:'',crypto,atob,btoa,TextEncoder,TextDecoder,setTimeout(){},clearTimeout(){},localStorage:{setItem(){}},document:{getElementById:k=>doc[k]||null,addEventListener(){},body:doc.document,createElement:k=>new Element('dynamic')},window:{FlowMap:{destroy(){},mount(){}},scrollTo(){}},saveCopy(){},fileBox(){},renderAudit(){}})
const run=s=>vm.runInContext(s,ctx),json=e=>JSON.parse(run('JSON.stringify('+e+')')),cur=()=>json('current()'),rev=()=>run('currentEntry().rev')
for(let f of ['model','app','forms'])run(fs.readFileSync('studio/'+f+'.js','utf8'));
const call=(fn,...args)=>run(fn+'(...'+JSON.stringify(args)+')')
const start=(t,id='',seed={})=>call('edit',t,id,seed)
function fill(fields){
 for(let [name,a] of Object.entries(fields)){
  if(Array.isArray(a)){
   let b=boxes.filter(b=>b.name==='pick_'+name)
   for(let x of b)x.checked=a.includes(x.value);
   assert.deepEqual(b.filter(y=>y.checked).map(y=>y.value).sort(),[...a].sort(),name)
  }else{
   const el=doc['ed_'+name];assert(el,'missing '+name)
   el.value=String(a);el.onchange?.()
  }
 }
}
function send(expect=null){
 const before=rev()
 doc.error.textContent='';doc.editform.onsubmit({preventDefault(){}})
 if(expect){assert.match(doc.error.textContent,expect);assert.equal(rev(),before)}
 else {assert.equal(doc.error.textContent,'');assert.equal(rev(),before+1);assert(!doc.modal.open)}
 checks++
}
function click(text){
 const btn=[...doc.modal.innerHTML.matchAll(/<button [^>]*data-run="(c\d+)"[^>]*>([\s\S]*?)<\/button>/g)].find(m=>m[2].includes(text))
 assert(btn,'missing '+text);run('cb.get("'+btn[1]+'")()')
}
function create(t,fields,seed={}){
 const n=cur()[t].length;start(t,'',seed);fill(fields);send();const p=cur();assert.equal(p[t].length,n+1);return p[t].at(-1).id
}
function change(t,id,fields,err=null){start(t,id);fill(fields);send(err);if(!err)assert(cur()[t].some(x=>x.id===id))}
function remove(t,id,repl='',error=null,accept=false){
 call('deleteBox',t,id);if(repl){assert(doc.replacement);doc.replacement.value=repl;doc.replacement.onchange()}
 if(accept)doc.acceptDraft.checked=true
 send(error);assert.equal(cur()[t].some(x=>x.id===id),!!error)
}
function row(t,id){return cur()[t].find(x=>x.id===id)}
function addSlot(index,label,options){click('근거 칸 추가');fill({['slot'+index+'_name']:label,['slot'+index]:options})}
run('render()')
const orig=cur()
for(let t of ['people','posts','dms','clues','missions','scenes','choices']){
 let n=0;
 for(let o of orig[t]){
  start(t,o.id);send();
  const copy=row(t,o.id)
  for(const k of ['needs','requires'])if(copy[k]){copy[k].sort();o[k].sort()}
  if(o.slots){for(let x of [...o.slots,...copy.slots])x.options.sort()}
  assert.deepEqual(copy,o,t+' '+o.id);n++
 }
 console.log('roundtrip',t,n)
}
run("focused=''")
const person=create('people',{name:'유다영',handle:'day_1',voice:'사람을 잘 모른다.',knows:'4시 역에서 봄',secret:'모른다.'})
assert.equal(row('people',person).handle,'@day_1')
change('people',person,{handle:'bad value'},/계정/)
change('people',person,{name:'다영 <사장>'});assert.equal(row('people',person).name,'다영 <사장>')
const note=create('posts',{author:person,writer:'doy',scene:'sc_start',body:'“4시” & <메모>\n테스트',time:'16:00'})
change('posts',note,{time:'16:12',parent:'crew'});assert.equal(row('posts',note).body,'“4시” & <메모>\n테스트')
change('posts','crew',{parent:note},/순환/)
const dm=create('dms',{person,scene:'sc_profile',question:'누가 왔죠?',reply:'모르겠어요',summary:'손님이 옴',needs:['last'],fallback:'글을 보여 주세요'})
change('dms',dm,{reply:'한 명이 왔어요'});assert.deepEqual(row('dms',dm).needs,['last'])
const clue=create('clues',{title:'시각',fact:'4시',sourceType:'dms',source:dm,originMode:'last#ref'})
assert.equal(row('clues',clue).origin,row('clues','last').origin)
change('dms',dm,{needs:[clue]},/순환/)
start('missions');fill({title:'손님 확인',question:'도착 시각은?',answer:'4시',scene:'sc_start',success:'sc_feed',retry:'sc_start',hint1:'사진 확인',hint2:'문자 확인',requires:['m_photo']});addSlot(1,'시각',[clue]);addSlot(2,'사진',['last']);send(/독립/)
change('clues',clue,{originMode:'new',title:'4시 목격'});assert.notEqual(row('clues',clue).origin,row('clues','last').origin)
start('missions');fill({title:'손님 확인',question:'도착 시각은?',answer:'4시',scene:'sc_start',success:'sc_feed',retry:'sc_start',hint1:'사진 확인',hint2:'문자 확인',requires:['m_photo']});addSlot(1,'시각',[clue]);addSlot(2,'사진',['last']);send();
const mission=cur().missions.at(-1).id
change('missions',mission,{hint1:'사진 시각 확인',slot2:['last','show']});assert.equal(row('missions',mission).slots[1].options.length,2)
change('missions','m_photo',{requires:[mission]},/순환/)
change("missions",mission,{slot2:["last"]})
change('clues',clue,{originMode:'last#ref'},/독립/)
const newScene=create('scenes',{title:'확인',body:'표시',out:'sc_feed',connectLabel:'확인하러 가자',outLabel:'피드로'},{connect:'sc_start'})
assert.equal(cur().choices.length,66)
change('scenes',newScene,{title:'재확인'})
change('scenes','sc_start',{kind:'ending'},/시작점/)
const newChoice=create('choices',{label:'다시 보기'},{from:'sc_profile',to:newScene})
change('choices',newChoice,{order:10},/순서/)
change('choices',newChoice,{label:'직접 확인하기'});assert.equal(row('choices',newChoice).to,newScene)
remove('choices',newChoice)
remove('people',person,'',/대체할/);remove('people',person,'na');assert.equal(row('posts',note).author,'na');assert.equal(row('dms',dm).person,'na')
remove('posts',note)
remove('clues',clue,'last',/대체할/);remove('clues',clue,'film')
assert.equal(row('missions',mission).slots[0].options[0],'film')
remove('missions',mission)
remove('dms',dm)
const arrows=cur().choices.filter(a=>a.from===newScene||a.to===newScene)
remove('scenes',newScene,'sc_start',/대체할/)
remove('scenes',newScene,'sc_feed',/대체할/)
for(let c of arrows)remove('choices',c.id,'',null,true)
remove('scenes',newScene)
remove('choices','s15_retry_frame','',/경로가/)
remove('choices','s15_retry_frame','',null,true);assert(run('audit(current()).dead')>0)
run('historyMove(true)');assert.equal(run('audit(current()).dead'),0)
// 다른 선택 모듈의 단서가 있을 때만 두 근거를 독립적으로 고를 수 있는 경우.
change('missions','m_photo',{slot1:['lights-r1','src_clock_dm'],slot2:['src_light_public']},/독립/)
const dormant=structuredClone(orig)
dormant.modules.find(x=>x.id==='m_queue').enabled=false
const optional=dormant.missions.find(x=>x.id==='m_queue')
optional.slots[0].options=['lights-r1','src_clock_dm']
optional.slots[1].options=['src_light_public']
assert(call('audit',dormant).errors.some(x=>x.id===optional.id&&x.msg.includes('독립')))
optional.slots[0].options.push('last')
assert.equal(call('audit',dormant).errors.length,0)
// 활성 상태에서는 정상으로 보여도 기본 진행만 남기면 막히는 진입/탈출을 따로 검사한다.
for(const optionalEdge of ['enter','leave']){
 const graph=call('starter','분기 검사','branch_test')
 graph.scenes.push({...graph.scenes[0],id:'middle'})
 const edge=(id,from,to)=>({...graph.choices[0],id,from,to,order:30,module:id===optionalEdge?'extra':'core'})
 graph.choices.push(edge('enter','sc_start','middle'),edge('leave','middle','sc_end'))
 const report=call('audit',graph)
 assert.equal(report.hits,report.ends);assert.equal(report.dead,0)
 assert(report.errors.some(x=>x.route&&x.id==='middle'&&x.msg.includes('선택 조사')))
 graph.choices.find(x=>x.id===optionalEdge).module='core'
 assert.equal(call('audit',graph).errors.length,0)
}
// 외부에서 가져온 원고의 힌트 수는 편집기 기본값(2개)과 다를 수 있다.
for(const hints of [[],['하나'],['하나','둘','셋']]){
 const id=orig.missions[0].id
 run('current().missions[0].hints='+JSON.stringify(hints))
 change('missions',id,{title:'제목만 변경'})
 assert.deepEqual(row('missions',id).hints,hints)
 if(!hints.length){
  change('missions',id,{hint2:'두 번째만 작성'})
  assert.deepEqual(row('missions',id).hints,['','두 번째만 작성'])
 }
}
change('missions',orig.missions[0].id,{hint3:'수정한 세 번째 힌트'})
assert.deepEqual(cur().missions[0].hints,['하나','둘','수정한 세 번째 힌트'])
console.log('All tests passed',checks)
