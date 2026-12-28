const fs=require('fs'),assert=require('assert/strict');global.window={};require('./ai.js');
const {preview,prompt,example}=window.AuthorAI;
const core={module:'core'};
const p={id:'case01',title:'사건',start:'start',modules:[{id:'core',enabled:true},{id:'off',enabled:false}],
 scenes:[{...core,id:'start',title:'시작',body:'SENSITIVE_BODY',kind:'normal'},{...core,id:'end',title:'SENSITIVE_END',body:'SENSITIVE_END_BODY',kind:'ending'},{module:'off',id:'hidden',title:'SENSITIVE_HIDDEN',body:'',kind:'normal'}],
 choices:[{...core,id:'open',label:'보기',from:'start',to:'end',order:10,action:'navigate'}],
 people:[{...core,id:'friend',name:'친구',role:'학생',voice:'소곤소곤',handle:'@SENSITIVE_HANDLE',knows:'SENSITIVE_KNOWS',secret:'SENSITIVE_SECRET'}],
 posts:[{...core,id:'p',scene:'start',author:'friend',writer:'private_author',parent:'',body:'읽을 수 있는 글',time:'월요일'}],
 dms:[{...core,id:'a',scene:'start',person:'friend',question:'SENSITIVE_Q',reply:'SENSITIVE_REPLY',fallback:'SENSITIVE_FALLBACK',summary:'SENSITIVE_SUMMARY',needs:[]}],
 clues:[{...core,id:'thread',scene:'start',origin:'originone',sourceType:'dms',source:'a',title:'SENSITIVE_THREAD',fact:'SENSITIVE_FACT',limit:'SENSITIVE_LIMIT'}],
 missions:[{...core,id:'m',kind:'main',scene:'start',success:'end',retry:'start',slots:[{label:'SENSITIVE_SLOT',options:['thread']}],answer:'SENSITIVE_ANSWER',question:'누구?',title:'찾기',hints:['SENSITIVE_HINT','X'],requires:[]}]
};
const init=JSON.stringify(p),base={format:'deadfeed-edit-1',case_id:p.id,rev:8};
const cfg={type:'all',id:'',task:'피드 글 교정',private:false,rev:8};let n=0;
function test(v,s){n++;assert.ok(v,s)}
function ok(a,c=cfg){let x=preview(p,typeof a==='string'?a:JSON.stringify({...base,changes:a}),c);test(!x.errors.length&&x.changes.length&&x.next,x.errors.join('\n'));test(init===JSON.stringify(p));return x}
function bad(a,c=cfg){let x=preview(p,Array.isArray(a)?JSON.stringify({...base,changes:a}):a,c);test(!x.next&&!x.changes.length&&x.errors.length===1,JSON.stringify(a).slice(0,200));test(init===JSON.stringify(p))}
const types=['people','scenes','choices','posts','dms','clues','missions'];
for(let type of types)for(let id of ['',...p[type].filter(r=>r.module==='core').map(x=>x.id)])for(let allow of [false,true]){
 let c={...cfg,type,id,private:allow};
 if(!allow){
  test(!/(SENSITIVE_|private_author|writer":)/.test(prompt(p,c)),type+' '+id);
  test(!/(SENSITIVE_|private_author|writer":)/.test(example(p,c)),type+' '+id);
 }
 ok(example(p,c),c);
}
test(!prompt(p,cfg).includes('SENSITIVE_'));
test(!prompt(p,{...cfg,private:true}).includes('SENSITIVE_HIDDEN'));
for(const k of ['SENSITIVE_BODY','SENSITIVE_END','SENSITIVE_REPLY','SENSITIVE_ANSWER','private_author'])test(prompt(p,{...cfg,private:true}).includes(k));
const raw=example(p,cfg);
const accepted=ok('```json\n'+raw+'\n```');test(accepted.changes.length===3);test(accepted.next.posts.at(-1).writer==='');test(accepted.next.clues.at(-1).source===accepted.next.posts.at(-1).id);
const upd={op:'update',type:'posts',id:'p',fields:{body:'업데이트'}};
test(ok([upd]).next.posts[0].writer==='private_author');
const add={op:'add',type:'choices',id:'new_action',fields:{from:'start',to:'end',label:'확인하기'}};
test(ok([add]).next.choices.at(-1).order===20);
ok([{op:'remove',type:'choices',id:'open'}]);
for(const a of [null,{},'',23,raw+'oops',raw.replace('case01','case02'),raw.replace('8,','9,'),raw.replace('"rev":','"rev":8,"rev":'),raw.replace('"rev":','"r\\u0065v":8,"rev":'),raw.replace('"rev":','"__proto__":{},"rev":'),raw.replace('"rev":','"constructor":{},"rev":'),raw.replace('"rev":','"extra":true,"rev":'),'"'.repeat(300000)])bad(a);
for(const arr of [[],[upd,upd],Array(41).fill(add),[{...upd,type:'__proto__'}],[{...upd,id:'없음'}],[{...upd,fields:{body:'A'.repeat(9000)}}],[{...upd,id:'x'}],[{...upd,fields:{id:'x'}}],[{...upd,fields:{module:'core'}}],[{...upd,fields:{writer:'friend'}}],[{...upd,fields:{extra:true}}],[null],['x'],[{...add,fields:{...add.fields,order:-1}}],[{...add,fields:{...add.fields,action:'erase'}}],[{...add,fields:{...add.fields,module:'off'}}],[{...add,id:'open'}],[{...add,fields:{}}],[{...add,op:'remove'}],[{op:'remove',type:'posts',id:'p'}],[{op:'remove',type:'scenes',id:'start'}],[{op:'remove',type:'scenes',id:'hidden'}],[{...upd,type:'people',id:'friend',fields:{secret:'x'}}],[{...upd,type:'missions',id:'m',fields:{answer:'x'}}],[{...upd,type:'dms',id:'a',fields:{reply:'x'}}],[{...upd,type:'clues',id:'thread',fields:{limit:'x'}}]])bad(arr);
const full={...cfg,private:true};
for(const [type,id] of [['scenes','end'],['clues','thread']]){
 const edit={op:'update',type,id,fields:{title:'새 제목'}};
 bad([edit]);ok([edit],full);
}
for(const type of ['dms','clues']){
 const copy=structuredClone(p);
 copy[type][0].id='private_evidence_marker';
 test(!prompt(copy,{...cfg,type,id:copy[type][0].id}).includes('private_evidence_marker'));
}
const optional=structuredClone(p);
optional.clues.push({...optional.clues[0],id:'hidden_option_marker',module:'off'});
optional.missions[0].slots[0].options.push('hidden_option_marker');
test(!prompt(optional,full).includes('hidden_option_marker'));
const replaceSlots={...upd,type:'missions',id:'m',fields:{slots:p.missions[0].slots}};
const result=preview(optional,JSON.stringify({...base,changes:[replaceSlots]}),full);
test(!result.next&&result.errors[0].includes('꺼진 모듈'));
bad([{...upd,fields:{body:'\ud800'}}]);ok([{...upd,fields:{body:'🧭'}}]);
ok([{...upd,type:'people',id:'friend',fields:{secret:'고백'}}],full);
ok([{...upd,type:'missions',id:'m',fields:{slots:[{label:'첫 근거',options:['thread']}]}}],full);
for(const slots of [[{label:'',options:['x']}],[{label:'ok',options:['x','x']}],[{label:'ok',options:[]}],[{label:'ok',options:['x'],fake:'x'}],{}])bad([{...upd,type:'missions',id:'m',fields:{slots}}],full);
if(fs.existsSync('studio/seed.json')){
 const real=JSON.parse(fs.readFileSync('studio/seed.json','utf8'));let outputs=0;
 for(let type of types)for(let row of real[type])for(let allow of [false,true]){
  const c={...cfg,type,id:row.id,private:allow},a=preview(real,example(real,c),c);
  test(!a.errors.length,JSON.stringify(a.errors));outputs++;
 }
 console.log('Seed previews',outputs);
}
console.log('PASS',n,'assertions')
if(fs.existsSync('studio/model.js')&&fs.existsSync('studio/seed.json')){
 const model=require('vm').runInNewContext(fs.readFileSync('studio/model.js','utf8')+'\n;({starter,checkShape,audit})',{});
 const projects=[JSON.parse(fs.readFileSync('studio/seed.json','utf8')),model.starter('시작','new_story')];
 let n=0;
 for(let p of projects)for(let type of [...types,'all'])for(let r of [null,...p[type]||[]])for(let allow of [false,true]){
 const c={...cfg,type,private:allow,id:r?r.id:''};const a=preview(p,example(p,c),c);
 model.checkShape(a.next);assert.deepEqual(model.audit(a.next).errors.length,0,type+' '+c.id);n++;
 }
 console.log('integration cases passed',n);
}
