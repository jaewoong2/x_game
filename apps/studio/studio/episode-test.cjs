const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const {spawnSync}=require('node:child_process');
global.window={};
require('./episode.js');
require('./ai.js');
const A=window.AuthorAI;
const {starter,audit,checkShape}=vm.runInNewContext(fs.readFileSync('studio/model.js','utf8')+'\n;({starter,audit,checkShape})',{});
const p=starter('시험용 단편','episode_test'),c={type:'episode',id:p.start,task:'기록의 모순',rev:7};
const text=A.example(p,c),sample=JSON.parse(text),before=JSON.stringify(p);
for(const data of [{...sample,rev:6},{...sample,anchor:'sc_end'},{...sample,changes:[]},
 {...sample,story:{...sample.story,correct:3}},{...sample,story:{...sample.story,reply:''}},
 {...sample,story:{...sample.story,secret:'숨긴 값'}},{...sample,story:{...sample.story,second:sample.story.first}}]){
 const v=A.preview(p,JSON.stringify(data),c);
 assert(v.errors.length&&!v.next&&!v.changes.length);
 assert.equal(JSON.stringify(p),before);
}
const v=A.preview(p,text,c);
assert.equal(JSON.stringify(p),before);
assert.equal(v.changes.length,18);
assert(v.changes.every(x=>x.op==='add'));
checkShape(v.next);assert.equal(audit(v.next).errors.length,0);
const next=structuredClone(v.next);
next.people[0].secret='HIDDEN_MARKER';
next.dms[0].reply='HIDDEN_MARKER';
assert(!A.prompt(next,{...c,private:true}).includes('HIDDEN_MARKER'));
sample.story.handle='@other';
sample.story.correct=1;
const second=A.preview(next,JSON.stringify(sample),c);
checkShape(second.next);assert.equal(audit(second.next).errors.length,0);
assert.equal(second.next.missions.length,2);
// 실제 조립기와 획득 규칙까지 적용해 두 경로, 오답 복귀, 근거 조합을 재현한다.
const run=spawnSync(process.env.DEADFEED_PYTHON||'python',['-X','utf8','-c',`
import sys,json
sys.path.insert(0, '../api')
from app.content import load_case,notebook
from app.grading import available,matches
case=load_case(json.load(sys.stdin))
def move(scene,choice):
    return next(x["to"] for x in case["choices"] if x["from"]==scene and x["label"]==choice)
for mission in case["missions"]:
    quiz=mission["scene"]
    feed=next(x["from"] for x in case["choices"] if x["to"]==quiz)
    assert any(x["from"]==case["start"] and x["to"]==feed for x in case["choices"])
    path=[case["start"],feed,quiz]
    held,gained=notebook(case,path)
    assert gained==1 and len(held)==3 and available(case,path,held,{})==[mission]
    assert notebook(case,[quiz])==({},0)
    ids=[slot["options"][0] for slot in mission["slots"]]
    assert matches(mission,{k:held[k] for k in ids})
    assert not matches(mission,{k:v for k,v in held.items() if k!=ids[0]})
    assert move(quiz,mission["answer"])==mission["success"]
    assert move(mission["success"],"본편으로 돌아가기")==case["start"]
    assert move(mission["retry"],"원래 글부터 다시 보기")==feed
    assert any(x["from"]==quiz and x["to"]==mission["retry"] for x in case["choices"])
`],{input:JSON.stringify(second.next),encoding:'utf8'});
assert.equal(run.status,0,run.stderr);
console.log('짧은 추리 2편 · 변환, 거절, 비공개 보호, 실제 조립과 근거 판정 통과');
