const assert=require('node:assert/strict'),fs=require('fs'),vm=require('vm');
const doc={};
function id(k){return doc[k]||=new E(k)}
class E{
 constructor(k){this.k=k;this.value='';this.checked=false;this.html='';}
 get innerHTML(){return this.html}
 set innerHTML(s){
  this.html=s;
  for(let m of s.matchAll(/<(select|textarea|div|input|details|small|form) id="([^"]+)"[^>]*>/g))doc[m[2]]=new E(m[2]);
  for(let m of s.matchAll(/<select id="([^"]+)">([\s\S]*?)<\/select>/g))id(m[1]).innerHTML=m[2];
  if(this.k==='aiType'||this.k==='aiItem')this.value=(s.match(/<option value="([^"]+)" selected/)||['',''])[1]
 }
 querySelector(){return {}}
 focus(){}select(){}showModal(){this.open=true}close(){this.open=false}
}
const env=vm.createContext({DEMO64:fs.readFileSync('studio/seed.json').toString('base64'),DRAFT64:'',crypto,atob,btoa,TextEncoder,TextDecoder,setTimeout(){},clearTimeout(){},localStorage:{setItem(){}},document:{getElementById:id,addEventListener(){},body:{classList:{remove(){}}}},window:{FlowMap:{destroy(){}},scrollTo(){}},saveCopy(){},fileBox(){},renderAudit(){},navigator:{}});
const run=s=>vm.runInContext(s,env);
for(let f of ['model','app','episode','ai','aipanel','media','mediapanel'])run(fs.readFileSync('studio/'+f+'.js','utf8'));
function click(el,text){let btn=[...id(el).innerHTML.matchAll(/<button [^>]*data-run="(c\d+)"[^>]*>([\s\S]*?)<\/button>/g)].find(m=>m[2].includes(text));assert(btn,el+text);return run('cb.get("'+btn[1]+'")()')}
const prev=()=>id('previewResult').innerHTML;
const commit=()=>id('editform').onsubmit({preventDefault(){}});
run('go("media")');
const mediaBefore=run('JSON.stringify(workspace)');
const selectedMedia=run('Media.list(currentEntry()).find(r=>r.kind==="voice")');
id('mediaRows').onchange({target:{checked:true,value:selectedMedia.id}});
click('bodyArea','AI에 요청하기');
assert(!id('mediaPrompt').value.includes(selectedMedia.script));
id('mediaPrivate').checked=true;id('mediaPrivate').onchange();
assert(id('mediaPrompt').value.includes(JSON.stringify(selectedMedia.script)));
const makeBrief=()=>JSON.stringify({format:'deadfeed-edit-1',case_id:'case01',rev:1,changes:[
 {op:'update',type:'media',id:selectedMedia.id,fields:{enabled:true,brief:'조용히 읽어 주세요.',description:'조용한 답장'}}]});
id('mediaReply').value=makeBrief();
id('mediaPrivate').checked=false;id('mediaPrivate').onchange();
assert.equal(id('mediaReply').value,'');
id('mediaPrivate').checked=true;id('mediaPrivate').onchange();
id('mediaReply').value=makeBrief();commit();
assert.equal(run('JSON.stringify(workspace)'),mediaBefore);
assert(id('modal').innerHTML.includes('제작 지시 적용'));
commit();
assert.equal(run('currentEntry().rev'),2);
assert.equal(run('currentEntry().media.length'),1);
assert.equal(run('JSON.stringify(current())'),JSON.stringify(JSON.parse(mediaBefore).cases[0].p));
run('workspace=JSON.parse('+JSON.stringify(mediaBefore)+');undoList=[];redoList=[]');
run('go("ai")');
assert.equal(id('aiType').value,'all');
id('aiType').value='episode';id('aiType').onchange();
assert(id('aiInstruction').value.includes('deadfeed-episode-1'));
assert(id('aiPrivate').disabled);
const beforeEpisode=run('JSON.stringify(workspace)');
click('bodyArea','예제로 체험');
assert(prev().includes('자정의 종소리')&&prev().includes('변경안 적용'));
assert.equal(beforeEpisode,run('JSON.stringify(workspace)'));
run('go("ai")');
const sample=name=>JSON.parse(fs.readFileSync('examples/AI-'+name+'.json','utf8'));
const checkProposal=data=>{id('aiReply').value=JSON.stringify(data);click('bodyArea','변경안 검토')};
const original=run('JSON.stringify(workspace)'),good=sample('proposal'),blocked=sample('blocked');
const mixed={...good,changes:[...good.changes,...blocked.changes]};
for(const data of [blocked,mixed,mixed,{...good,rev:0}]){
 checkProposal(data);
 assert(!prev().includes('변경안 적용'));
 assert(prev().includes(data.rev?'결말로 나갈 수 없어요':'작업본이 달라졌어요'));
 assert.equal(run('JSON.stringify(workspace)'),original);
}
checkProposal(good);assert(prev().includes('변경안 적용'));
assert.equal(run('JSON.stringify(workspace)'),original);
click('previewResult','변경안 적용');
run('currentEntry().rev++');commit();
assert(id('error').textContent.includes('달라졌어요'));
assert(!run('get(current(),"people","writer_moon")'));
run('currentEntry().rev--;go("ai")');
click('bodyArea','예제로 체험');
assert(prev().includes('서점 입구의 파란 우산'));
assert(prev().includes('추가 3'));
assert(!prev().includes('초안에 저장'));
const raw=id('aiReply').value;
click('previewResult','변경안 적용');commit();
assert.equal(run('tab'),'audit');assert.equal(run('currentEntry().rev'),2);
assert(run('!!get(current(),"people","writer_moon")'));
run('historyMove(true);go("ai")');
assert(!run('get(current(),"people","writer_moon")'));
id('aiReply').value=raw;click('bodyArea','변경안 검토');assert(prev().includes('작업본이 달라졌어요'));
let change={format:'deadfeed-edit-1',rev:3,case_id:'case01',changes:[{op:'remove',type:'choices',id:'s15_retry_frame'}]};
id('aiReply').value=JSON.stringify(change);click('bodyArea','변경안 검토');
assert(prev().includes('결말로 나갈 수 없어요'));assert(!prev().includes('변경안 적용'));assert(id('aiFix').value.includes('직전 답변'));
id('aiReply').value='<<<xxx';click('bodyArea','변경안 검토');assert(prev().includes('변경안 형식'));
run('aiOpen("posts",current().posts[0].id)');
assert.equal(id('aiType').value,'posts');assert(id('aiItem').value);
click('bodyArea','예제로 체험');assert(prev().includes('<ins>'));assert(prev().includes('<del>'));assert(prev().includes('덧붙임'));
id('aiPrivate').checked=true;id('aiPrivate').onchange();assert(!prev());assert(id('aiInstruction').value.includes('writer'));
id('aiPrivate').checked=false;id('aiPrivate').onchange();assert(!id('aiInstruction').value.includes('"writer"'));
click('bodyArea','예제로 체험');click('previewResult','변경안 적용');id('aiTask').value='이사';commit();
assert.equal(run('currentEntry().rev'),3);assert(id('error').textContent.includes('달라졌어요'));
for(let t of ['all','scenes','choices','dms','posts','people','missions','clues']){
 run('aiOpen("'+t+'","")');click('bodyArea','예제로 체험');assert(prev().includes('변경안 적용'),t);
 id('aiReply').oninput();assert(!prev());
}
// 꺼진 모듈의 참조 오류는 편집기에서만 구체적으로 보여 준다.
run(`current().modules.push({id:'off',title:'꺼짐',enabled:false});
 current().clues.push({...current().clues[0],id:'hidden_marker',module:'off',sourceType:'posts',
 source:current().posts.find(x=>!x.writer&&x.module==='core').id});go('ai')`);
for(const allow of [false,true]){
 id('aiPrivate').checked=allow;id('aiPrivate').onchange();
 checkProposal({...change,changes:[{op:'remove',type:'posts',id:run('current().clues.at(-1).source')}]});
 assert(prev().includes('hidden_marker'));assert(!prev().includes('변경안 적용'));
 for(const field of ['aiInstruction','aiFix'])assert(!id(field).value.includes('hidden_marker'));
}
// 비공개 체험 예시를 연 뒤 범위를 좁히면 답변과 검토 결과도 폐기한다.
run('aiOpen("clues",current().clues.find(c=>c.sourceType==="dms").id)');
id('aiPrivate').checked=true;id('aiPrivate').onchange();click('bodyArea','예제로 체험');
assert(id('aiReply').value);id('aiPrivate').checked=false;id('aiPrivate').onchange();
assert(!prev());assert.equal(id('aiReply').value,'');
// 파일 A가 늦게 도착해도 이후 선택한 파일 B의 검토 결과를 덮어쓸 수 없다.
(async()=>{
 run('go("ai")');
 const picker=id('aiFromFile');let finish;
 picker.files=[{text:()=>new Promise(resolve=>{finish=resolve})}];
 const delayed=picker.onchange();
 picker.files=[{text:async()=>JSON.stringify({...good,rev:3})}];
 await picker.onchange();assert(prev().includes('변경안 적용'));
 finish(JSON.stringify(change));await delayed;
 assert.equal(id('aiReply').value,JSON.stringify({...good,rev:3}));
 assert(prev().includes('변경안 적용'));assert(!run('$("modal").open'));
 console.log('AI panel mock-DOM tests passed');
})().catch(e=>{console.error(e);process.exitCode=1});
