// 숫자 하나는 반 박(250ms)이다. 떡은 누르기와 놓기를 쌍으로 적는다.
const shows = [
  {title:'푸딩 탄력 검사', short:'푸딩', color:'#ffce66', base:'#ffedc9', floor:'#ffb58c',
   help:'숟가락이 푸딩에 닿을 때 톡!', patterns:'26 26 046 0246 256 026 246 0256 236 0346 2456 0236 02456 026'},
  {title:'직장인 졸음 참기', short:'직장인', color:'#9ebbf8', base:'#e0e5ff', floor:'#b9a8dd',
   help:'고개가 푹 떨어질 때 톡 눌러 깨워요.', patterns:'4 04 26 046 024 36 025 146 035 0246 236 0356 01346 04'},
  {title:'찹쌀떡 스트레칭', short:'찹쌀떡', color:'#ffb4ca', base:'#ffdfeb', floor:'#eca4b6',
   help:'떡이 들썩이면 꾹, 양옆 잎에 닿으면 떼요.', hold:true, patterns:'04 04 26 06 02 46 14 0246 03 25 0346 15 0236 06'},
  {title:'펭귄 국민체조', short:'펭귄', color:'#81dfd5', base:'#d6f9fa', floor:'#86d1ef',
   help:'펭귄이 날개를 모을 때 박수 치듯 톡!', patterns:'04 04 0246 26 0246 034 126 0234 2456 1246 0145 02346 012456 046'},
  {title:'김밥 공장', short:'김밥', color:'#b7db85', base:'#e6f4cd', floor:'#97c4a0',
   help:'칼이 내려오면 톡! 칼을 눕히면 쉬어요.', patterns:'024 024 026 246 04 023 046 124 2356 0146 0235 1346 01246 024'}
];
function chartFor(show) {
  const notes=[];
  for (const [i,pattern] of show.patterns.split(' ').entries()) {
    for (const part of [0,1]) {
      const base=2000+i*4000+part*2000;
      for(const [j,n] of [...pattern].entries()){
        const kind=!show.hold?'tap':j%2?'up':'down';
        notes.push({at:base+250*Number(n),kind,side:j%2});
      }
    }
  }
  return notes;
}
class Round {
  constructor(show,watch=false){
    this.notes=chartFor(show);
    this.watch=watch;
    this.active=null;
    this.penalties=[];
    this.feedback=null;
    this.start=2000;
    if(watch)for(const n of this.notes)n.hit=n.at;
  }
  input(t,id,up=false){
    if(this.watch||t<this.start-120||t>=58000)return;
    let n;
    if(up){
      if(!this.active||this.active.id!==id)return;
      n=this.notes[this.active.index+1];
      this.active=null;
    }else{
      if(this.active)return;
      n=this.notes.find(x=>x.at>=this.start&&x.kind!=='up'&&x.hit==null&&Math.abs(t-x.at)<=120);
      if(!n){
        if(t>=this.start){
          this.penalties.push(t);
          this.feedback={text:'엇!',at:t,ok:false};
        }
        return;
      }
    }
    const offset=t-n.at;
    if(Math.abs(offset)>120){
      this.feedback={text:offset<0?'일찍 뗐어요':'조금 늦었어요',at:t,ok:false};
      return;
    }
    n.hit=t;
    if(n.kind==='down')this.active={id,index:this.notes.indexOf(n)};
    this.feedback={text:Math.abs(offset)<=55?'딱 맞아요!':offset<0?'살짝 빨라요':'살짝 늦어요',at:t,ok:true};
    return n;
  }
  expire(t){
    if(this.active&&t>this.notes[this.active.index+1].at+148){
      this.active=null;
      this.feedback={text:'너무 오래 눌렀어요',at:t,ok:false};
    }
  }
  rewind(from){
    if(this.watch)return;
    this.start=Math.max(2000,from);
    for(const n of this.notes)if(n.at>=from)delete n.hit;
    this.penalties=this.penalties.filter(time=>time<from);
    this.active=null;
    this.feedback=null;
  }
  cancel(id){
    if(this.active?.id===id)this.active=null;
  }
  // 같은 기록으로 현재 화면과 최종 결과를 계산해야 이어하기에서 콤보도 돌아온다.
  result(t=Infinity){
    let total=0,hits=0,exact=0,combo=0,maxCombo=0,lastHit=-Infinity;
    let lastCheer=-Infinity,lastBurst=-Infinity;
    let penalties=0,lastPenalty=-Infinity;
    for(const time of this.penalties){
      if(time<=t){penalties++;lastPenalty=time}
    }
    let nextPenalty=0;
    for(const note of this.notes){
      total++;
      if(note.hit==null||note.hit>t){
        if(t>note.at+120)combo=0;
        continue;
      }
      while(nextPenalty<penalties&&this.penalties[nextPenalty]<note.hit){
        combo=0;
        nextPenalty++;
      }
      lastHit=note.hit;
      hits++;
      if(Math.abs(note.hit-note.at)<=55)exact++;
      maxCombo=Math.max(maxCombo,++combo);
      if(combo%5===0)lastCheer=note.hit;
      if(combo%10===0)lastBurst=note.hit;
    }
    if(penalties&&lastPenalty>=lastHit)combo=0;
    const score=Math.max(0,Math.round((3*hits+2*exact-2*penalties)*20/total));
    // 시청률은 성공 횟수로 최대 75%, 한 편에서 가장 긴 콤보로 최대 25%를 얻는다.
    const rating=Math.round((750*hits+250*maxCombo)/total)/10;
    const fans=Math.min(3,Math.floor(maxCombo/5));
    return {score,exact,hits,total,combo,maxCombo,lastHit,rating,fans,lastCheer,lastBurst};
  }
}
if(typeof module!=='undefined')module.exports={shows,Round,chartFor};
