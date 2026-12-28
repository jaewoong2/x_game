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
for(let f of ['model','app','ai','aipanel'])run(fs.readFileSync('studio/'+f+'.js','utf8'));
function click(el,text){let btn=[...id(el).innerHTML.matchAll(/<button [^>]*data-run="(c\d+)"[^>]*>([\s\S]*?)<\/button>/g)].find(m=>m[2].includes(text));assert(btn,el+text);return run('cb.get("'+btn[1]+'")()')}
const prev=()=>id('previewResult').innerHTML;
const commit=()=>id('editform').onsubmit({preventDefault(){}});
run('go("ai")');
assert.equal(id('aiType').value,'all');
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
console.log('AI panel mock-DOM tests passed');
