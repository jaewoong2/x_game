;(()=>{
 'use strict';
 // Only casepack-1 navigation data goes into this ZIP. No access to the DOM.
 const enc=new TextEncoder(), maxBytes=16*1024*1024;
 function ok(condition,message){if(!condition)throw Error(message)}
 const good=s=>typeof s==='string'&&s.length<=30000&&s.trim().length>0&&!s.includes('\0');
 const key=s=>typeof s==='string'&&/^[a-z][a-z0-9_-]{0,63}$/.test(s)&&!['prototype','constructor'].includes(s);
 const isArray=v=>Array.isArray(v)&&v.length<=3000;
 const actions=new Set('ask check_comparison confirm_conclusion enter_side exit_side navigate open_comparison open_record preview_replay revise send_request submit_summary'.split(' '));
 function index(items,what){
  ok(isArray(items),'형식 오류 · '+what);
  const out=new Map();
  for(const r of items){ok(r&&key(r.id)&&!out.has(r.id),what+' 이름표가 올바르지 않거나 중복돼요.');out.set(r.id,r)}
  return out
 }
 function checkNavigation(p,forExport){
  ok(p&&key(p.id)&&good(p.title),'사건 제목과 식별자를 확인하세요.');
  const ms=index(p.modules,'모듈'), scenes=index(p.scenes,'장면'), choices=index(p.choices,'선택지');
  ok(ms.get('core')?.enabled===true,'기본 진행 모듈이 필요해요.');
  for(let m of ms.values())ok(typeof m.enabled==='boolean','모듈 사용 여부가 잘못됐어요.');
  const first=scenes.get(p.start);
  ok(first&&first.module==='core'&&first.kind==='normal','일반 장면 중 하나를 기본 진행의 시작점으로 설정하세요.');
  const ends=[];
  for(let s of scenes.values()){
   ok(good(s.title)&&ms.has(s.module)&&['normal','ending'].includes(s.kind),'장면 제목, 모듈과 결말 여부를 확인하세요.');
   if(s.kind==='ending'){
    ok(s.module==='core','이전 형식에서는 모든 결말이 기본 진행에 속해야 해요. 선택 결말을 유지하려면 전체 작업본으로 저장하세요.');
    ends.push(s.id)
   }
  }
  ok(ends.length,'기본 진행에 결말이 필요해요.');
  if(forExport)ok(choices.size,'이전 형식에는 하나 이상의 선택지가 필요해요.');
  const orders=new Set();
  for(let c of choices.values()){
   const from=scenes.get(c.from),to=scenes.get(c.to);
   ok(from&&to&&good(c.label)&&ms.has(c.module),'선택지의 출발·도착 장면, 문구와 모듈을 확인하세요.');
   ok([from,to].every(x=>x.module==='core'||x.module===c.module),'선택지에 다른 선택 모듈의 장면이 연결돼 있어요.');
   ok(actions.has(c.action)&&((from.kind==='ending')===(c.action==='preview_replay')),'선택지의 행동과 결말 후 다시 보기를 확인하세요.');
   let pair=c.from+'/'+c.order;
   ok(Number.isInteger(c.order)&&c.order>=0&&c.order<=2147483647&&!orders.has(pair),'선택지의 표시 순서가 잘못됐거나 중복돼요.');
   orders.add(pair)
  }
  return ends
 }
 const lut=Uint32Array.from({length:256},(_,i)=>{for(let b=0;b<8;b++)i=(i>>>1)^((i&1)?0xedb88320:0);return i>>>0});
 function crc32(input){let c=0xffffffff;for(let b of input)c=(c>>>8)^lut[(c^b)&255];return (c^0xffffffff)>>>0}
 function bytes(n){let a=new Uint8Array(n),view=new DataView(a.buffer);return {a,w:(at,v)=>view.setUint16(at,v,true),d:(at,v)=>view.setUint32(at,v,true)}}
 function zip(files){
  const local=[],central=[];let offset=0,length=0;
  for(let [name,text] of Object.entries(files)){
   const body=enc.encode(text),label=enc.encode(name);
   ok(body.length<=maxBytes,name+' 크기가 이전 형식의 16 MiB 한도를 넘습니다.');
   const h=bytes(30);h.d(0,0x04034b50);h.w(4,20);h.w(6,2048);h.w(12,33);h.d(14,crc32(body));h.d(18,body.length);h.d(22,body.length);h.w(26,label.length);
   const c=bytes(46);c.d(0,0x02014b50);c.w(4,20);c.a.set(h.a.subarray(4),6);c.d(42,offset);
   local.push(h.a,label,body);central.push(c.a,label);offset+=h.a.length+label.length+body.length;length+=c.a.length+label.length
  }
  let z=bytes(22);z.d(0,0x06054b50);z.w(8,central.length/2);z.w(10,central.length/2);z.d(12,length);z.d(16,offset);
  return new Blob([...local,...central,z.a],{type:'application/zip'})
 }
 function csv(header,rows){
  const field=v=>{const s=String(v);return /[,"\r\n]/.test(s)?'"'+s.replace(/"/g,'""')+'"':s};
  return '\ufeff'+header+'\r\n'+rows.map(r=>r.map(field).join(',')).join('\r\n')+'\r\n'
 }
 function exportPreview(p){
  const ends=checkNavigation(p,true);
  const manifest={
   package_format:'casepack-1',package_version:1,case_id:p.id,variant_id:'preview',title:p.title,locale:'ko-KR',scope:'navigation_only',
   entry_scene_id:p.start,files:{modules:'modules.csv',scenes:'scenes.csv',choices:'choices.csv'},
   checks:{required_module_ids:['core'],required_terminal_scene_ids:ends,all_enabled_scenes_reachable:true,each_reachable_scene_can_finish:true,first_ending_stops_traversal:true,required_terminals_without_optional_modules:true},
   notes:['이 파일은 체험판의 장면 연결 검사용입니다. 원고와 관계를 보존하려면 별도 전체 작업본을 저장하세요.','꺼진 모듈의 장면과 버튼을 포함합니다.']
  };
  const labels=new Set();
  function line(id){
   let name=id.length<=61?'ln_'+id:'line_'+id.slice(0,50)+'_'+crc32(enc.encode(id)).toString(16).padStart(8,'0');
   ok(!labels.has(name),'긴 선택지의 문구 식별자가 겹쳐요. 선택지 이름표를 변경하세요.');labels.add(name);return name
  }
  return zip({
   'manifest.json':JSON.stringify(manifest,null,2)+'\n',
   'modules.csv':csv('module_id,kind,requires,default_enabled',p.modules.map(m=>[m.id,m.id==='core'?'required':'optional',m.id==='core'?'':'core',m.enabled])),
   'scenes.csv':csv('scene_id,module_id,title,is_terminal,legacy_page',p.scenes.map(s=>[s.id,s.module,s.title,s.kind==='ending',''])),
   'choices.csv':csv('choice_id,scene_id,label_line_id,label_ko,action_kind,target_scene_id,module_id,sort_key,legacy_page,legacy_target_page',p.choices.map(c=>[c.id,c.from,line(c.id),c.label,c.action,c.to,c.module,c.order,'','']))
  })
 }
 const bool=v=>{ok(v==='true'||v==='false'||v===true||v===false,'이전 작업본에서 사용 여부를 확인할 수 없어요.');return v==='true'||v===true};
 function convert(o){
  const m=o?.manifest;
  ok(m?.package_format==='casepack-1'&&m.variant_id==='preview'&&m.scope==='navigation_only'&&key(m.case_id)&&good(m.title)&&key(m.entry_scene_id),'이전 체험판 형식을 확인하세요.');
  ok(isArray(o.modules)&&isArray(o.scenes)&&isArray(o.choices)&&[undefined,true,false].includes(o.hidden),'이전 작업본의 모듈·장면·선택지 목록을 확인하세요.');
  const original=m.case_id==='case01';
  let p=original?JSON.parse(JSON.stringify(DEMO)):{description:'',people:[],posts:[],dms:[],clues:[],missions:[]};
  const bodies=new Map((p.scenes||[]).map(s=>[s.id,s.body])),titles=new Map((p.modules||[]).map(s=>[s.id,s.title]));
  p.id=m.case_id;p.title=m.title;p.start=m.entry_scene_id;
  p.modules=o.modules.map(v=>{
   ok(v&&key(v.module_id)&&v.kind===(v.module_id==='core'?'required':'optional')&&v.requires===(v.module_id==='core'?'':'core'),'이전 편집기에서 작성한 기본·선택 모듈만 열 수 있어요.');
   return {id:v.module_id,title:titles.get(v.module_id)||(v.module_id==='core'?'기본 진행':v.module_id==='extra'?'선택 조사':v.module_id),enabled:bool(v.default_enabled)}
  });
  p.scenes=o.scenes.map(s=>{
   ok(s&&key(s.scene_id),'이전 장면의 식별자를 확인하세요.');
   return {id:s.scene_id,module:s.module_id,title:s.title,body:bodies.get(s.scene_id)||'',kind:bool(s.is_terminal)?'ending':'normal'}
  });
  p.choices=o.choices.map(c=>{
   ok(c&&(typeof c.sort_key==='string'||typeof c.sort_key==='number')&&/^\d{1,10}$/.test(String(c.sort_key)),'이전 선택지의 순서를 확인하세요.');
   return {id:c.choice_id,module:c.module_id,from:c.scene_id,to:c.target_scene_id,label:c.label_ko,action:c.action_kind,order:Number(c.sort_key)}
  });
  checkNavigation(p,false);
  if(original){
   const sm=new Set(p.scenes.map(x=>x.id)),mm=new Set(p.modules.map(x=>x.id));
   ok([...bodies.keys()].every(id=>sm.has(id))&&[...titles.keys()].every(id=>mm.has(id)),'원래 사건의 장면이나 모듈이 없어 원고 연결을 유지할 수 없어요.')
  }
  return {p,hidden:o.hidden===true}
 }
 function legacy(text){
  // Never parse imported HTML as a document or execute any of its source.
  ok(typeof text==='string'&&text.length<=32*1024*1024,'이전 HTML 작업본을 확인하세요. 최대 용량은 32 MiB입니다.');
  const found=[...text.matchAll(/^const shell64="[A-Za-z0-9+/]+={0,2}", draft64="([A-Za-z0-9+/]*={0,2})";\r?$/gm)];
  ok(found.length===1,'이전 편집기의 작업본을 찾지 못했어요. 저장한 HTML 사본을 선택하세요.');
  const raw=found[0][1];let list;
  try{
   if(raw){
    const data=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(Uint8Array.from(atob(raw),c=>c.charCodeAt(0))));
    list=data.all
   }else{
    const init=/^const seed=(\[[^\r\n]*\]);\r?$/m.exec(text);
    list=init&&JSON.parse(init[1])
   }
  }catch{throw Error('이전 작업본을 해석할 수 없어요. 원래 저장한 HTML 사본을 선택하세요.')}
  ok(isArray(list)&&list.length>0&&list.length<=100,'이전 사건 목록이 비어 있거나 100개를 넘어요.');
  const seen=new Set();
  for(let o of list){const id=o?.manifest?.case_id;ok(key(id)&&!seen.has(id),'이전 작업본의 사건 ID가 잘못됐거나 중복돼요.');seen.add(id)}
  return list.map(convert)
 }
 window.WorkIO={exportPreview,legacy}
})();
