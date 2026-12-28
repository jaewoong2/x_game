const assert=require('node:assert/strict'),fs=require('fs'),os=require('os'),path=require('path'),vm=require('vm'),{execFileSync}=require('child_process');
const python=process.env.DEADFEED_PYTHON || 'python';
const DEMO=JSON.parse(fs.readFileSync('studio/seed.json','utf8')),source=fs.readFileSync('legacy/DEADFEED-Editor.html','utf8');
const ctx=vm.createContext({window:{},atob,btoa,Blob,TextEncoder,TextDecoder,DEMO});
const run=code=>vm.runInContext(code,ctx)
run(fs.readFileSync('studio/model.js','utf8'));run(fs.readFileSync('studio/storage.js','utf8'));
const {legacy,exportPreview}=ctx.window.WorkIO;
const frozen=JSON.stringify(DEMO);
const test=async(p,label)=>{
 ctx.p=p;assert(run('checkShape(p)'));assert.equal(run('audit(p).errors.length'),0);
 let b=exportPreview(p);assert.equal(b.type,'application/zip');
 let out=fs.mkdtempSync(path.join('studio','storage-test-'));
 try{
 fs.writeFileSync(path.join(out,'test.zip'),new Uint8Array(await b.arrayBuffer()));
 execFileSync(python,['-c',`import pathlib,zipfile,sys,csv
p=pathlib.Path(sys.argv[1])
with zipfile.ZipFile(p/'test.zip') as z:
 assert set(z.namelist())=={'manifest.json','scenes.csv','choices.csv','modules.csv'}
 assert z.testzip() is None
 z.extractall(p)
with (p/'choices.csv').open(encoding='utf-8-sig') as f:
 rows=list(csv.DictReader(f));assert all(len(x['label_line_id'])<=64 for x in rows)
 assert rows[0]['label_ko']==sys.argv[2]
`,out,p.choices[0].label]);
 const check=(args)=>execFileSync(python,['legacy/check_pack.py',out,...args],{encoding:'utf8'});
 console.log(label,check([]).split('\n')[1],check(['--all']).split('\n').slice(-2)[0])
 }finally{fs.rmSync(out,{recursive:true,force:true})}
};
(async()=>{
 const ext=legacy(source);assert.equal(ext.length,2);
 await test(DEMO,'demo');
 await test(ext[0].p,'original html');
 await test(ext[1].p,'starter');
 const list=JSON.parse(source.match(/^const seed=(.+);$/m)[1]);
 const save=lst=>source.replace('draft64=""','draft64="'+Buffer.from(JSON.stringify({all:lst,here:'sc_start',pos:0}),'utf8').toString('base64')+'"');
 list[0].hidden=true;list[0].modules[1].default_enabled='false';list[0].choices[0].label_ko='다시,“읽기”\n"실험", 💬 </script><script>throw 1</script>';
 list[0].choices.push({...list[0].choices[0],choice_id:'new_button',sort_key:'20',label_ko:'추가한 버튼'});
 list[0].choices=list[0].choices.filter(x=>x.choice_id!=='s10_ask_doy');
 const a=JSON.parse(JSON.stringify(list[1]));a.manifest.case_id='case_added';a.manifest.title='다른 작품';a.choices[0].choice_id='x'.repeat(64);
 a.choices.push({...a.choices[0],choice_id:'x'.repeat(63)+'y',sort_key:'30'});list.push(a);
 const mod=legacy(save(list));assert.equal(mod.length,3);
 assert(mod[0].hidden);assert.equal(mod[0].p.choices.at(-1).id,'new_button');assert.equal(mod[0].p.choices[0].label,list[0].choices[0].label_ko);
 assert.equal(mod[0].p.posts.length,DEMO.posts.length);
 assert.equal(mod[0].p.scenes[0].body,DEMO.scenes[0].body);
 await test(mod[0].p,'edited');
 await test(mod[2].p,'added');
 assert.throws(()=>legacy('<script>throw 1</script>'));
 assert.throws(()=>legacy(save([])));
 assert.throws(()=>legacy(save([list[1],list[1]])));
 assert.throws(()=>legacy(source.replace('draft64=""','draft64="e30="')));
 assert.throws(()=>legacy(save([{...list[1],scenes:[]}])));
 assert.throws(()=>legacy(save([{...list[0],choices:[{...list[0].choices[0],choice_id:'<script>'}]}])));
 assert.equal(JSON.stringify(DEMO),frozen);
 console.log('Passed');
})().catch(e=>{console.error(e);process.exitCode=1})
