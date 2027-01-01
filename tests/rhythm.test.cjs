const {test}=require('node:test');
const assert=require('node:assert/strict');
const {shows,Round}=require('../src/rhythm.js');
for(const show of shows){
  test(show.title+'에서 두 마디를 모두 직접 치면 100점이다',()=>{
    const r=new Round(show);
    const b=r.notes;
    const patterns=show.patterns.split(' ');
    assert.equal(patterns.length,14);
    assert.equal(r.result().total,patterns.join('').length*2);
    assert.ok(b.every(n=>n.hit==null));
    for(const [i,pattern] of patterns.entries()){
      const at=2000+i*4000;
      assert.equal(b.filter(n=>n.at>=at&&n.at<at+4000).length,pattern.length*2);
    }
    assert.equal(r.result().score,0);
    assert.ok(b[0].at>=2000&&b.at(-1).at<58000);
    for(const [i,n] of b.entries()){
      assert.ok(!i||n.at-b[i-1].at>=250);
      assert.equal(r.input(n.at,1,n.kind==='up'),n);
    }
    assert.equal(r.result().score,100);
    assert.equal(r.result().exact,b.length);
    assert.equal(r.active,null);
    assert.equal(new Round(show,true).result().score,100);
  });
}
test('첫 박이 시작하기 전에도 허용된 입력을 받고 55ms와 120ms 경계를 구분한다',()=>{
  for(const error of [-121,-120,-56,-55,55,56,120,121]){
    const r=new Round(shows[3]);
    r.input(2000+error,1);
    assert.equal(r.result().hits,Number(Math.abs(error)<=120));
    assert.equal(r.result().exact,Number(Math.abs(error)<=55));
  }
});
test('준비는 채점하지 않고, 쉬는 박을 누르거나 중복 입력해도 다음 타격이 남는다',()=>{
  const r=new Round(shows[0]);
  for(const t of [1000,2500,4000,4500,4501,5500])r.input(t,1);
  assert.equal(r.result().hits,3);
  assert.deepEqual(r.penalties,[4000,4501]);
});
test('손을 바꿔도 떼기 점수를 주지 않고, 너무 일찍 떼도 누른 점수는 유지한다',()=>{
  const r=new Round(shows[2]);
  r.input(4000,7);
  r.input(5000,8,true);
  assert.equal(r.result().hits,1);
  r.input(5000,7,true);
  assert.equal(r.result().hits,2);
  r.input(8000,9);
  r.input(8500,9,true);
  r.input(9000,9,true);
  assert.equal(r.result().hits,3);
});
test('취소와 시간 초과 후에는 다음 떡을 누를 수 있다',()=>{
  const r=new Round(shows[2]);
  r.input(4000,1);r.cancel(1);r.input(5000,1,true);
  r.input(8000,2);r.expire(9200);
  assert.equal(r.active,null);
  r.input(12500,2);r.input(13500,2,true);
  assert.equal(r.result().hits,4);
});
test('한 묶음을 다시 시작해도 앞 묶음 기록이 유지된다',()=>{
  const r=new Round(shows[2]);
  r.input(4000,1);r.input(5000,1,true);
  r.input(8000,2);r.input(8900,2,true);r.input(9500,2);
  r.rewind(6000);
  assert.equal(r.result().hits,2);
  assert.equal(r.penalties.length,0);
  assert.ok(r.notes.filter(n=>n.at>=6000).every(n=>n.hit==null));
  r.input(5400,1);
  assert.deepEqual(r.penalties,[]);
  r.input(8000,2);r.input(9000,2,true);
  assert.equal(r.result().hits,4);
});
test('미래의 자동 입력은 현재 콤보와 점수에 들어가지 않는다',()=>{
  const r=new Round(shows[0],true);
  assert.equal(r.result(2499).score,0);
  assert.equal(r.result(2499).combo,0);
  assert.equal(r.result(2500).combo,1);
  assert.equal(r.result(8150).combo,6);
  assert.equal(r.result().maxCombo,94);
  assert.equal(r.result().score,100);
});
test('놓친 박은 판정 시간이 지난 뒤 콤보를 끊고 최대 콤보를 남긴다',()=>{
  const r=new Round(shows[0]);
  r.input(4500,1);r.input(5600,1);
  assert.equal(r.result(6620).combo,2);
  assert.equal(r.result(6621).combo,0);
  r.input(9500,1);
  assert.equal(r.result(9500).maxCombo,2);
  assert.equal(r.result(9500).combo,1);
  assert.equal(r.result(9500).exact,2);
});
test('불필요한 입력 뒤에는 콤보를 새로 세고 이어할 때는 이전 기록을 복원한다',()=>{
  const r=new Round(shows[0]);
  for(const t of [4500,5500,6500,6800,7500])r.input(t,1);
  assert.equal(r.result(6750).combo,3);
  assert.equal(r.result(6800).combo,0);
  assert.equal(r.result(7500).combo,1);
  assert.equal(r.result().maxCombo,3);
  r.rewind(6000);
  assert.equal(r.result(6000).combo,2);
  assert.equal(r.result(6000).maxCombo,2);
  assert.equal(r.result(6000).score,2);
});
test('떡은 누를 때와 뗄 때 콤보가 각각 올라간다',()=>{
  const r=new Round(shows[2]);
  r.input(4000,1);r.input(5000,1,true);
  assert.equal(r.result(4500).combo,1);
  assert.equal(r.result(5000).combo,2);
  assert.equal(r.result().maxCombo,2);
});
test('각 방송에서 5, 10, 15콤보마다 관객이 한 자리씩 찬다',()=>{
  for(const show of shows){
    const r=new Round(show,true);
    const notes=r.notes;
    assert.equal(r.result(notes[0].at-1).rating,0);
    for(const [i,n] of notes.entries()){
      const state=r.result(n.at);
      assert.equal(state.fans,Math.min(3,Math.floor((i+1)/5)));
      assert.equal(state.lastCheer===n.at,(i+1)%5===0);
      assert.equal(state.lastBurst===n.at,(i+1)%10===0);
      assert.equal(state.rating,Math.round(1000*(i+1)/notes.length)/10);
    }
    assert.equal(r.result().rating,100);
  }
});
test('콤보가 끊겨도 관객과 시청률은 유지되고 다음 성공은 성공 횟수만 높인다',()=>{
  const r=new Round(shows[0]);
  const notes=r.notes;
  for(const n of notes.slice(0,5))r.input(n.at,1);
  const before=r.result(notes[4].at);
  r.input(notes[4].at+140,1);
  r.input(notes[4].at+200,1);
  const after=r.result(notes[4].at+200);
  assert.equal(after.combo,0);
  assert.equal(after.fans,1);
  assert.equal(before.rating,after.rating);
  assert.ok(before.score>after.score);
  r.input(notes[6].at,1);
  const next=r.result(notes[6].at);
  assert.equal(next.combo,1);
  assert.equal(next.rating,Math.round((750*6+250*5)/next.total)/10);
});
test('이어하기로 취소된 응답에서 생긴 관객, 환호와 시청률을 되돌린다',()=>{
  const r=new Round(shows[0]);
  const notes=r.notes;
  for(const n of notes.slice(0,10))r.input(n.at,1);
  assert.equal(r.result(11000).fans,2);
  assert.equal(r.result(11000).lastBurst,11000);
  const atStart=r.result(9999);
  r.rewind(10000);
  assert.deepEqual(r.result(10000),atStart);
  assert.equal(r.result(11000).fans,1);
  assert.equal(r.result(11000).lastBurst,-Infinity);
  assert.equal(r.result(11000).rating,atStart.rating);
});

const {BroadcastRecords,rewardsFor}=require('../src/progress.js');
test('정확 판정을 못 받아도 전부 연속으로 맞히면 시청률은 100%다',()=>{
  for(const show of shows){
    const r=new Round(show);
    for(const n of r.notes)r.input(n.at+100,1,n.kind==='up');
    assert.equal(r.result().score,60);
    assert.equal(r.result().rating,100);
  }
});
test('최고 시청률 50%, 70%, 90%에서 다음 방송, 스티커, 특별 엔딩이 차례로 열린다',()=>{
  for(const [rating,open,sticker,ending] of [
    [49.9,false,false,false],[50,true,false,false],[69.9,true,false,false],
    [70,true,true,false],[89.9,true,true,false],[90,true,true,true]
  ]){
    const {channels}=rewardsFor([rating,0,0,0,0]);
    assert.equal(channels[0].open,true);
    assert.equal(channels[1].open,open);
    assert.equal(channels[0].sticker,sticker);
    assert.equal(channels[0].ending,ending);
    assert.equal(channels[2].open,false);
  }
});
test('다섯 편을 열면 이어서 할 수 있고 스티커를 전부 모으면 단체 사진도 열린다',()=>{
  assert.equal(rewardsFor([50,50,50,49.9,90]).series,false);
  const allOpen=rewardsFor([70,70,70,70,69.9]);
  assert.equal(allOpen.series,true);
  assert.equal(allOpen.collected,4);
  assert.equal(allOpen.finale,false);
  assert.equal(rewardsFor([70,70,70,70,70]).finale,true);
});
test('예전 시청률을 한 번만 환산하고 항목마다 최고 기록을 보존한다',()=>{
  const data=new Map([['hanip-rating-1-0','40'],['hanip-rating-1-1','20']]);
  const storage={getItem:key=>data.get(key),setItem:(key,value)=>data.set(key,value)};
  const records=new BroadcastRecords(storage);
  assert.equal(records.best(0,'rating'),100);
  assert.equal(records.best(1,'rating'),50);
  records.save(1,{score:64,maxCombo:22,rating:70});
  records.save(1,{score:67,maxCombo:16,rating:60});
  records.save(2,{score:40,maxCombo:13,rating:40});
  const reload=new BroadcastRecords(storage);
  assert.equal(reload.best(1,'rating'),70);
  assert.equal(reload.best(1),67);
  assert.equal(reload.best(1,'combo'),22);
  assert.equal(reload.best(2,'rating'),40);
  assert.equal(data.get('hanip-rating-1-1'),'20');
});
test('기기 저장이 막혀 있어도 같은 창에서 방송을 열 수 있다',()=>{
  const denied=()=>{throw Error('저장 권한 없음')};
  const records=new BroadcastRecords({getItem:denied,setItem:denied});
  records.save(0,{score:55,maxCombo:30,rating:64});
  assert.equal(rewardsFor([records.best(0,'rating'),0]).channels[1].open,true);
});
