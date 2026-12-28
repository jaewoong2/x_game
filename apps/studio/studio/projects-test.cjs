const fs=require('fs'),vm=require('vm'),assert=require('assert').strict;
const obj={},items=new Map();
const element=id=>obj[id]||(obj[id]={classList:{remove(){}},focus(){},querySelector(){return {}},open:false,showModal(){this.open=true},close(){this.open=false},click(){},append(){},remove(){},value:'',textContent:''});
const ctx=vm.createContext({
 crypto:require('crypto').webcrypto,
 window:{FlowMap:{destroy(){},mount(){}}},document:{getElementById:element,querySelector:element,addEventListener(){},createElement:element,body:element('document')},Blob,URL:{createObjectURL(b){ctx.blob=b;return 'url'},revokeObjectURL(){}},atob,btoa,TextDecoder,TextEncoder,console,
 DRAFT64:'',DEMO64:fs.readFileSync('studio/seed.json').toString('base64'),
 SHELL64:Buffer.from('<!doctype html>\n<script>const SHELL64="__SHELL64__";\nconst DRAFT64="__DRAFT64__";\n</script>').toString('base64'),
 localStorage:{setItem(k,v){items.set(k,v)},getItem(k){return items.get(k)}},setTimeout(){},clearTimeout(){},
 oldFile:fs.readFileSync('legacy/DEADFEED-Editor.html','utf8')
});
const run=code=>vm.runInContext(code,ctx);
run(['model.js','storage.js','app.js','projects.js'].map(f=>fs.readFileSync('studio/'+f,'utf8')).join('\n'));
function submit(o={}){
 for(let [k,v] of Object.entries(o))element(k).value=v;
 element('error').textContent='';
 element('editform').onsubmit({preventDefault(){}});
 assert.equal(element('error').textContent,'');
}
(async()=>{
 run("tab='project';render()");
 assert(element('bodyArea').innerHTML.includes('사라진 DJ'));
 run("projChangeFocus('case01','hide')");
 assert.equal(run('workspace.cases[0].hidden'),true);assert(element('bodyArea').innerHTML.includes('모든 사건'));
 run("projChangeFocus('case01','restore');projDetails('new')");
 submit({projTitle:'새 사건 </script><script>throw 1</script>',projDesc:'초안'});
 assert.equal(run('current().scenes.length'),3);assert(!element('bodyArea').innerHTML.includes('</script>'));
 run("projDetails('copy',current())");submit({projTitle:'복제',projDesc:'그대로',projEntry:'sc_start'});
 assert.equal(run('current().description'),'그대로');
 run("projDetails('edit',current())");submit({projTitle:'수정본',projDesc:'수정',projEntry:'sc_start'});
 assert.equal(run('current().title'),'수정본');
 run("projModule(current())");submit({projModuleName:'은밀한 편집'});
 assert.equal(run('current().modules.length'),3);
 run("projModule(current(),current().modules[2])");submit({projModuleName:'아주 은밀한 편집'});
 assert.equal(run('current().modules[2].title'),'아주 은밀한 편집');
 run("projToggle(current(),current().modules[1])");
 assert.equal(run("report.active.scenes.length"),2);
 const act=(host,name)=>{
 let line=element(host).innerHTML.split('<button ').find(s=>s.split('</button>')[0].includes(name));
 assert(line,name);const id=line.match(/data-run="(\w+)"/)[1];return run('cb.get("'+id+'")()')
 };
 act('bodyArea','빈 모듈 제거');submit();assert.equal(run('current().modules.length'),2);
 run("fileBox()");assert(element('modal').innerHTML.includes('검사용 ZIP'));
 act('modal','검사용 ZIP');assert.equal(ctx.blob.type,'application/zip');
 run('fileBox()');act('modal','원고 파일');ctx.text=await ctx.blob.text();
 run('projImportReview(projReadFile(text),"불러온 사건")');submit();assert.equal(run('workspace.cases.length'),4);
 run('projChangeFocus("case01","hide");saveCopy()');
 ctx.text=await ctx.blob.text();
 assert.equal(run('JSON.stringify(projReadFile(text).cases)'),run('JSON.stringify(workspace.cases)'));
 run('projMerge(projReadFile(text),"저장본")');assert.equal(run('workspace.cases.length'),8);
 assert.equal(run('workspace.cases.filter(o=>o.hidden).length'),2);
 run('projMerge(projReadFile(oldFile),"이전 버전")');assert.equal(run('workspace.cases.length'),10);
 run('fileBox()');act('modal','사본 가져오기');submit();assert.equal(run('workspace.cases.length'),20);
 run('historyMove(true)');assert.equal(run('workspace.cases.length'),10);
 assert.throws(()=>run('projReadFile("{}")'));
 const seed=JSON.parse(fs.readFileSync('studio/seed.json','utf8'));
 ctx.text=JSON.stringify(seed).replace('"id":','"i\\u0064":"duplicate","id":');
 assert.throws(()=>run('projReadFile(text)'),/같은 필드/);
 for(const value of ['\u0000','\ud800']){
  ctx.text=JSON.stringify({...seed,description:value});
  assert.throws(()=>run('projReadFile(text)'),/시작 정보/);
 }
 ctx.text=JSON.stringify({...seed,description:'괄호 { }와 "키": 값 🧭'});
 assert.equal(run('projReadFile(text).cases[0].p.description'),'괄호 { }와 "키": 값 🧭');
 assert.throws(()=>run('projReadFile("<!doctype html><script>throw 1</script>")'));
 assert.throws(()=>run('projReadFile("<!doctype html><script>const DRAFT64=\\"YQ==\\";</script>")'));
 console.log('project smoke pass');
})().catch(e=>{console.error(e);process.exitCode=1})
