const fs=require("fs"),vm=require("vm"),assert=require("node:assert/strict");
let js=fs.readFileSync("studio/map.js","utf-8");
const scope=vm.createContext({window:{}});
vm.runInContext(js.replace("window.FlowMap={","window.testing={prepare,layout};window.FlowMap={"),scope)
const {prepare,layout}=scope.window.testing;
const p=require('./map-test.json')
function check(obj,ratio,log=false){
 const m=prepare(obj), {width,height}=layout(m,ratio)
 const map=new Set()
 for(const n of m.list){
   const cell=n.cell.row+' '+n.cell.col;assert(!map.has(cell));map.add(cell);
   assert(n.x>=75&&n.x+75<=width&&n.y>=28&&n.y+28<=height)
 }
 for(const edge of m.edges){
   assert(!/NaN|undefined|Infinity/.test(edge.path))
   assert(edge.path.startsWith('M')&&edge.path.includes('L'))
 }
 if(log){
  console.log('x',ratio,width,height,m.edges.length,m.list.length,'issues:',m.list.filter(u=>u.issue).length)
  for(let i=0;i<15;i++){let r=m.list.filter(n=>n.cell.row===i).sort((a,b)=>a.cell.col-b.cell.col);if(r.length)console.log(r.map(n=>n.no).join('|'))}
 }
 return m
}
console.time('test')
for(const ratio of [.5,1.18,1.6,2.2]){
 const c=check(p,ratio,true);
 assert(!c.list.some(n=>n.issue));
 assert.equal(c.edges.reduce((sum,e)=>sum+e.links.length,0),64)
 for(const id of ['s15_retry_frame','s02_side','s24_preserve']){
   const bad=check({...p,choices:p.choices.filter(c=>c.id!==id)},ratio)
   assert(bad.list.filter(n=>n.issue).length)
 }
}
for(let n=1;n<=60;n+=3){
 const scenes=Array.from({length:n},(_,i)=>({id:'s'+i,title:'A'+i,kind:i===n-1?'ending':'normal',module:'core'}));
 const choices=scenes.flatMap((s,i)=>[s.id,scenes[(i+1)%n].id,scenes[(i*9+4)%n].id].map((x,j)=>({id:'c'+i+'_'+j,from:s.id,to:x,label:x,order:j})))
 const g=check({start:'s0',scenes,choices},1.55);assert(!g.list.some(n=>n.issue))
}
console.timeEnd('test')
