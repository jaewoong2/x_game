const {readFileSync}=require('fs'),assert=require('assert/strict'),vm=require('vm');
class Node{
 constructor(key,parent=null){this.id=key;this.children={};this.clientWidth=1100;this.clientHeight=620;this.offsetWidth=295;this.offsetHeight=172;this.parentNode=parent;this.style={};this.listeners={};this.hidden=['.fm-panel','.fm-hint','.fm-results','.fm-edge-tip'].includes(key);this.dataset={};this.classList={toggle(){},add(){},remove(){}};this.checked=true;this.value=key==='.fm-filter'?'all':''}
 setAttribute(k,v){this[k]=v}appendChild(e){}append(){} remove(){}click(){}querySelector(s){return this.children[s]??=new Node(s,this)}
 get firstElementChild(){return this.querySelector('first')}
 addEventListener(k,fn){this.listeners[k]=fn}
 removeEventListener(k){delete this.listeners[k]}
 closest(s){if(s==='button')return this;return null}
 showModal(){this.open=true}close(){this.open=false}
}
function launch(html){
 const root=new Node('body'),keys={};assert.equal(html.split('<script>').length,2);assert.equal(html.split('</script>').length,2);
 const ctx={URL:{createObjectURL(blob){ctx.blob=blob;return 'local-copy'},revokeObjectURL(){}},Blob,atob,btoa,AbortController,setTimeout(){},clearTimeout(){},TextDecoder,TextEncoder,crypto,console,localStorage:{getItem(){return null},setItem(){}},window:{addEventListener(){},scrollTo(){}},document:{getElementById:k=>keys[k]??=new Node(k),querySelector:s=>root.querySelector(s),createElement:tag=>new Node(tag),body:root,addEventListener(){}}};
 const state=vm.createContext(ctx),run=code=>vm.runInContext(code,state);run(html.split('<script>')[1].split('</script>')[0]);
 assert.equal(run('report.errors.length'),0);
 const surface=keys.diagram.firstElementChild.querySelector('.fm-world');
 assert.equal(surface.innerHTML.match(/data-node=/g).length,36);
 return {run,ctx,keys}
}
(async()=>{
 let html=readFileSync('studio/public/index.html','utf8'),before;
 for(let i=0;i<4;i++){
  let {run,ctx,keys}=launch(html);
  if(before)assert.equal(run('JSON.stringify(workspace)'),before);
  for(let t of ['scenes','choices','people','posts','dms','clues','missions','help','project','audit','ai','media','flow']){run('go("'+t+'")');assert(keys.bodyArea.innerHTML.length>100)}
  if(!i)run(`const item=Media.list(currentEntry())[0];
    currentEntry().media=Media.update(currentEntry(),[{item,fields:{...item.fields,description:'사진 설명'}}]);`);
  assert.equal(run('Media.list(currentEntry())[0].status'),'ready');
  assert(!run('JSON.stringify(current()).includes("사진 설명")'));
  run('openFlow("sc_frame_choice")');assert(!keys.diagram.firstElementChild.querySelector('.fm-panel').hidden);
  run('let q=clone(current());q.title="사례 '+i+'";q.people[0].secret="저장한 비밀 </script> <script>한글🧭"+q.title;saveProject(q,"검사","flow");saveCopy()');
  html=await ctx.blob.text(); before=run('JSON.stringify(workspace)');
  ctx.reloaded=html;assert.deepEqual(JSON.parse(run('JSON.stringify(projReadFile(reloaded))')),JSON.parse(before));
  assert(!html.includes('저장한 비밀'));console.log('Roundtrip',i+1, html.length);
 }
 let final=launch(html);
 assert.equal(final.run('JSON.stringify(workspace)'),before);
 console.log('Full packaged script loaded, 4 save/resume cycles OK.')
})().catch(e=>{console.error(String(e.stack).split('\n').map(l=>l.slice(0,240)).join('\n'));process.exit(1)})
