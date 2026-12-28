const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
let ctx=vm.createContext({AbortController,setTimeout,clearTimeout,window:{addEventListener(){}},ResizeObserver:class {observe(){} disconnect(){}}});
vm.runInContext(fs.readFileSync('studio/map.js','utf8'),ctx);
const m=ctx.window.FlowMap,p=require('./seed.json');
class El {
 constructor(id,parent=null){
  this.id=id;this.children={};this.clientWidth=950;this.clientHeight=550;this.offsetHeight=205;this.offsetWidth=292;this.parentNode=parent;this.style={};this.listeners={};this.hidden=['.fm-panel','.fm-hint','.fm-results','.fm-edge-tip'].includes(id);this.dataset={};this.classList={toggle(){},add(){},remove(){}};this.checked=true;this.value=id==='.fm-filter'?'all':''
 }
 setAttribute(k,v){this[k]=v}appendChild(e){}querySelector(s){return this.children[s]??=new El(s,this)}
 get firstElementChild(){return this.querySelector('first')}
 addEventListener(k,fn){this.listeners[k]=fn}
 removeEventListener(k){delete this.listeners[k]}
 closest(s){if(s==='button')return this;return null}
}
const el=new El('main'),calls=[],opt={};
for(const k of ['select','editScene','addScene','editChoice','addChoice','openLinked'])opt[k]=(...xs)=>calls.push([k,...xs]);
m.mount(el,p,opt)
const root=el.firstElementChild,view=root.querySelector('.fm-view'),world=root.querySelector('.fm-world'),panel=root.querySelector('.fm-panel');
const pick=dataset=>{let b=new El('b');b.dataset=dataset;root.listeners.click({target:b})};
assert.equal(world.innerHTML.match(/data-node=/g).length,36)
assert.equal(world.innerHTML.match(/data-edge=/g).length,61)
for(const [i,node] of p.scenes.entries()){
 pick({node:String(i)});assert(panel.innerHTML.includes(node.title));assert(!panel.hidden);
 const j=p.missions.findIndex(o=>o.scene===node.id)
 if(j>=0){assert(panel.innerHTML.includes(p.missions[j].title));assert(panel.innerHTML.includes('성공 · '));}
 pick({cmd:'edit'});assert.deepEqual(calls.at(-1),['editScene',node.id]);
 pick({cmd:'add'});assert.deepEqual(calls.at(-1),['addChoice',node.id]);
 pick({cmd:'link'});pick({node:'0'});assert.deepEqual(calls.at(-1),['addChoice',node.id,p.start]);
 pick({cmd:'close'});assert(panel.hidden);
}
pick({cmd:'plus'});pick({cmd:'actual'});pick({cmd:'fit'});
pick({node:'1'});pick({linked:'0'});assert.deepEqual(calls.at(-1),['openLinked','posts','crew']);
pick({edit:'s02_side'});assert.deepEqual(calls.at(-1),['editChoice','s02_side']);
root.querySelector('input').value='질문';root.querySelector('input').listeners.input();
m.destroy()
console.log('PASS 36 scenes, mission outcome texts, opening related posts, direct connection across map')
