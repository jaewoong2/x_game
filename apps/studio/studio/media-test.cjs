const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const read=name=>fs.readFileSync('studio/'+name,'utf8');
const Media=vm.runInNewContext(read('model.js')+'\n'+read('media.js')+'\nMedia',{TextEncoder,crypto});
const p=JSON.parse(read('seed.json')),entry={p,rev:3};
p.dms[0].reply='PRIVATE_REPLY';
p.dms[0].fallback='PRIVATE_FALLBACK';
p.people[0].secret='PRIVATE_SECRET';
p.people[0].knows='PRIVATE_KNOWS';
p.missions[0].answer='PRIVATE_ANSWER';
p.scenes.find(r=>r.kind==='ending').title='PRIVATE_END';
p.scenes[0].body='PRIVATE_BODY';
p.modules.push({id:'inactive',title:'사용 안 함',enabled:false});
p.posts.push({...p.posts[0],module:'inactive',id:'disabled',body:'PRIVATE_OFF'});
const before=JSON.stringify(entry);
const items=Media.list(entry);
assert.equal(new Set(items.map(i=>i.kind)).size,7);
const visible=items.filter(i=>i.publicText!==null);
assert(!Media.prompt(entry,visible,false).includes('PRIVATE_'));
const dm=items.find(i=>i.script==='PRIVATE_REPLY');
const fallback=items.find(i=>i.script==='PRIVATE_FALLBACK');
assert.throws(()=>Media.prompt(entry,[dm],false));
const scoped=Media.prompt(entry,[dm],true);
assert(scoped.includes('PRIVATE_REPLY'));
assert(!/PRIVATE_(FALLBACK|SECRET|KNOWS|ANSWER|OFF|BODY|END)/.test(scoped));
const changes=[dm,fallback].map(i=>({op:'update',type:'media',id:i.id,
 fields:{brief:'낮은 목소리로 읽어 주세요.',description:'작게 말하는 소리',enabled:true}}));
const payload={format:'deadfeed-edit-1',case_id:p.id,rev:3,changes};
const preview=data=>Media.preview(entry,[dm,fallback],JSON.stringify(data));
for(const data of [{...payload,rev:2},{...payload,case_id:'wrong'},
 {...payload,changes:[...changes,changes[0]]},{...payload,changes:[...changes,{...changes[1],id:visible[0].id}]},
 ...[{file:{}},{script:'다른 대사'},{approved:true},{description:''}].map(extra=>({...payload,
 changes:[changes[0],{...changes[1],fields:{...changes[1].fields,...extra}}]}))]){
 assert.throws(()=>preview(data));
 assert.equal(JSON.stringify(entry),before);
}
const proposal=preview(payload);
assert.equal(JSON.stringify(entry),before);
entry.media=Media.update(entry,proposal);
entry.rev++;
const row=i=>Media.list(entry).find(x=>x.id===i.id);
assert.equal(row(dm).status,'ready');
const job=Media.jobs(entry,[row(dm)]).items[0];
assert.equal(job.script,p.dms[0].reply);
const file=new File(['sample'],job.output+'.wav',{type:'audio/wav'});
assert.equal(Media.matchFiles(entry,Media.list(entry),[file]).get(dm.id),file);
assert.equal(Media.matchFiles(entry,Media.list(entry),[file,file]).size,0);
assert.equal(Media.matchFiles(entry,Media.list(entry),[{name:job.output+'.png'}]).size,0);
(async()=>{
 await assert.rejects(Media.inspect(visible[0],file));
 const info=await Media.inspect(dm,file);
 assert.equal(info.sha256.length,64);
 const ready=row(dm);
 entry.media=Media.update(entry,[{item:ready,fields:ready.fields,file:info}]);
 assert.equal(row(dm).status,'approved');
 assert.equal(row(dm).version,job.version);
 p.dms[0].fallback='첨부를 다시 부탁해.';
 assert.equal(row(dm).status,'approved');
 assert.equal(row(fallback).status,'stale');
 assert.throws(()=>Media.jobs(entry,[row(fallback)]));
 p.dms[0].reply='원문 수정';
 assert.equal(row(dm).status,'stale');
 entry.media=Media.update(entry,[{item:row(dm),fields:ready.fields}]);
 assert.equal(row(dm).file,null);
 assert.equal(row(dm).version,2);
 assert.equal(Media.matchFiles(entry,Media.list(entry),[file]).size,0);
 assert.throws(()=>Media.validate([...entry.media,entry.media[0]]));
 assert.throws(()=>Media.validate([{...entry.media[0],file:{...info,name:'../record.wav'}}]));
 console.log('미디어 검사 통과 · 7종, 공개 범위, 혼합 제안 거절, 대사 변경, 파일 구분과 승인');
})().catch(err=>{console.error(err);process.exitCode=1});
