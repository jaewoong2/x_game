const $=id=>document.getElementById(id);
const sound=new BroadcastAudio();
const main=document.querySelector('main');
const showText=(id,value)=>{if($(id).textContent!==value)$(id).textContent=value};
let channel=0,mode='home',round,auto=false,from=0,previewStart=0,token=0;
let playlist=[],results=[];
const number=i=>'CH. 0'+(i+1);
let storage;
try{storage=window.localStorage}catch{}
const records=new BroadcastRecords(storage);
const albumState=()=>rewardsFor(shows.map((_,i)=>records.best(i,'rating')));
$('openAlbum').onclick=()=>displayAlbum();
$('albumBack').onclick=()=>displayAlbum();
$('closeAlbum').onclick=()=>$('album').close();
function goalFor(i,state){
  if(!state.channels[i].open)return shows[i-1].short+' 편 시청률 50%로 열려요';
  if(i<shows.length-1&&!state.channels[i+1].open)return '시청률 50%에 다음 방송이 열려요';
  if(!state.channels[i].sticker)return '시청률 70%에 기념 스티커를 받아요';
  if(!state.channels[i].ending)return '시청률 90%에 특별 엔딩이 열려요';
  return records.best(i,'rating')===100?'시청률 100% 달성!':'풀 콤보로 시청률 100%에 도전해요';
}
function setStars(id,score){
  const count=score>=90?3:score>=75?2:score>=50?1:0;
  const row=$(id);
  if(row.dataset.count===String(count))return;
  row.dataset.count=count;
  row.setAttribute('aria-label','별 '+count+'개');
  [...row.children].forEach((star,j)=>star.classList.toggle('earned',j<count));
}
function tally(t){
  const r=round.result(t);
  showText('combo',r.combo);
  showText('score',r.score+'점');
  showText('rating',r.rating.toFixed(1)+'%');
  drawAudience(r,t);
  setStars('stars',r.score);
  const age=t-r.lastHit;
  const pulse=r.combo&&age>=0&&age<230?Math.sin(Math.PI*age/230):0;
  $('rating').style.transform='scale('+(1+.1*pulse)+')';
  $('broadcast').classList.toggle('cheer',r.combo>0&&t-r.lastCheer<900);
  $('combo').style.transform='scale('+(1+.24*pulse)+') rotate('+(-4-5*pulse)+'deg)';
  $('combo').classList.toggle('hot',r.combo>=5);
  const streak=r.combo>0&&r.combo%5===0&&age>=0&&age<380;
  $('judge').classList.toggle('streak',streak);
  if(streak&&!round.active&&t<58000)showText('judge',r.combo+'연속!');
  showText('counter',auto?'자동 보기':'성공 '+r.hits+' / '+r.total);
  return r;
}
function layout(nextMode){
  mode=nextMode;
  const home=mode==='home',dialog=mode==='paused'||mode==='result';
  main.classList.toggle('onair',!home);
  $('awards').hidden=mode!=='result'||auto;
  $('ratingResult').hidden=mode!=='result'||auto;
  $('openAlbum').hidden=!home;
  if(mode!=='result')$('reward').hidden=true;
  $('special').hidden=true;
  $('home').hidden=!home;
  $('live').hidden=home;
  $('cover').hidden=!home;
  $('turn').hidden=home;
  $('meter').hidden=home;
  $('pause').hidden=mode!=='playing';
  $('overlay').hidden=!dialog;
  $('sound').disabled=dialog;
  if(dialog){
    $('resume').hidden=mode!=='paused';
    $('next').hidden=mode!=='result';
    $(mode==='paused'?'resume':'next').focus({preventScroll:true});
  }
}
function select(i){
  channel=i;
  main.classList.toggle('cooking',i===0);
  main.style.setProperty('--base',shows[i].base);
  showText('number',number(i));
  showText('title',shows[i].title);
  showText('help',shows[i].help);
  setupScene(i);
}
function home(i){
  token++;
  sound.stop();
  layout('home');
  select(i);
  previewStart=performance.now();
  round=new Round(shows[i],true);
  const state=albumState();
  const open=state.channels[i].open;
  $('start').disabled=!open;
  showText('start',open?'방송 시작 ▶':'잠긴 방송');
  $('series').disabled=!state.series;
  $('series').parentElement.title=state.series?'':'방송 다섯 편을 열면 이어서 할 수 있어요';
  if(!state.series)$('series').checked=false;
  showText('duration',$('series').checked?'선택한 채널부터 5분':'한 편 60초');
  showText('openAlbum','스티커 '+state.collected+'/'+shows.length);
  showText('goal',goalFor(i,state));
  const best=records.best(i),chain=records.best(i,'combo'),rating=records.best(i,'rating');
  const lines=[];
  if(best)lines.push('최고 '+best+'점');
  if(chain)lines.push('최대 '+chain+'콤보');
  if(rating)lines.push('최고 시청률 '+rating.toFixed(1)+'%');
  showText('best',lines.join('　')||'오늘의 방송');
  showText('status',shows[i].hold?'꾹 눌렀다 떼기':'한 손으로 톡');
  [...$('channels').children].forEach((b,j)=>{
    const item=state.channels[j];
    b.setAttribute('aria-pressed',i===j);
    b.setAttribute('aria-label',shows[j].title+(item.open?'':' 잠김'));
    b.classList.toggle('locked',!item.open);
    b.classList.toggle('collected',item.sticker);
  });
}
shows.forEach((show,i)=>{
  const button=document.createElement('button');
  button.setAttribute('aria-label',show.title);
  button.style.setProperty('--swatch',show.color);
  button.innerHTML=logo(i)+show.short;
  button.onclick=()=>home(i);
  $('channels').append(button);
});
$('series').onchange=()=>showText('duration',$('series').checked?'선택한 채널부터 5분':'한 편 60초');
$('sound').onclick=()=>{
  sound.mute(sound.enabled);
  $('sound').setAttribute('aria-pressed',sound.enabled);
  showText('sound',sound.enabled?'소리 켬':'소리 끔');
  $('sound').blur();
};
function start(watch,single=false){
  const state=albumState();
  if(!watch&&!state.channels[channel].open)return home(channel);
  auto=watch;
  results=[];
  playlist=Array.from({length:!single&&state.series&&$('series').checked?shows.length-1:0},(_,j)=>(channel+j+1)%5);
  launch(channel);
}
async function launch(i,resuming=false){
  const request=++token;
  layout('loading');
  if(!resuming){
    select(i);
    round=new Round(shows[i],auto);
    from=0;
  }
  showText('turn','준비');
  $('turn').classList.remove('mine');
  showText('judge','방송 준비 중');
  tally(from);
  showText('status',shows[i].short+(auto?' · 자동':' · 생방송'));
  try{await sound.prepare()}catch{showText('sound','무음')}
  if(request!==token)return;
  sound.start(channel,round,from);
  layout('playing');
  if(document.hidden)pause();
}
function pause(){
  if(mode!=='playing')return;
  const t=Math.max(0,sound.time());

  // 중단된 묶음만 시범부터 다시 들려준다.
  from=t<2000?0:Math.min(58000,2000+4000*Math.floor((t-2000)/4000));
  round.rewind(from);
  sound.stop();
  showText('heading','잠시 쉬어 갈게요');
  showText('report','계속하면 방금 본 시범부터 다시 시작해요.');
  $('retry').hidden=false;
  showText('retry','처음부터');
  layout('paused');
}
function finish(){
  sound.stop();
  const result=round.result();
  const before=albumState();
  const previous=records.best(channel);
  results.push({i:channel,...result,newBest:!auto&&result.score>previous});
  if(!auto)records.save(channel,result);
  const after=albumState();
  const prev=before.channels[channel],now=after.channels[channel];
  Object.assign(results.at(-1),{
    sticker:!prev.sticker&&now.sticker,ending:!prev.ending&&now.ending,
    finale:!before.finale&&after.finale
  });
  if(playlist.length){launch(playlist.shift());return}
  const total=Math.round(results.reduce((sum,r)=>sum+r.score,0)/results.length);
  const meanRating=results.reduce((sum,r)=>sum+r.rating,0)/results.length;
  showText('ratingResult',(results.length>1?'평균 시청률 ':'시청률 ')+meanRating.toFixed(1)+'%');
  setStars('awards',total);
  const boss=total>=90?'이 방송은 재방송도 잡아 둬요!':total>=65?'신입, 내일도 생방송 갑시다.':'…방금 그거 생방송이었어요?';
  showText('heading',auto?'시범을 마쳤어요':(results.length>1?'평균 ':'')+total+'점');
  const detail=results.length>1?results.map(r=>shows[r.i].short+' '+r.score+'점　'+r.maxCombo+'콤보　'+r.rating.toFixed(1)+'%').join('\n'):
    (results[0].newBest?'최고 기록 경신!\n':'')+
    (result.maxCombo===result.total?'풀 콤보!':'최대 '+result.maxCombo+'콤보')+
    '\n성공 '+result.hits+' / '+result.total+'회　정확 '+result.exact+'회';
  const next=(channel+1)%shows.length;
  const nextOpen=after.channels[next].open;
  const newlyOpened=nextOpen&&!before.channels[next].open;
  const news=[];
  if(newlyOpened)news.push('다음 방송 「'+shows[next].title+'」이 열렸어요!');
  if(results[0].sticker)news.push('기념 스티커를 받았어요.');
  if(results[0].ending)news.push('특별 엔딩이 열렸어요!');
  if(!news.length&&results.length===1&&!now.ending)news.push(goalFor(channel,after));
  const canPlay=after.channels[results[0].i].open;
  const summary=results.length>1?'':news.join('\n');
  showText('report',auto?(canPlay?'이번엔 직접 따라 해 볼까요?':goalFor(results[0].i,after)):detail+'\n'+(summary||boss));
  rewardButton(results,after);
  showText('next',auto?(canPlay?'직접 하기':'열린 방송으로'):nextOpen?'다음 방송 ▶':'다시 도전 ▶');
  $('retry').hidden=!auto&&!nextOpen;
  showText('retry',results.length>1?'5편 다시':'다시 하기');
  layout('result');
}
$('start').onclick=()=>start(false);
$('watch').onclick=()=>start(true);
$('pause').onclick=pause;
$('resume').onclick=()=>launch(channel,true);
$('back').onclick=()=>home(channel);
$('retry').onclick=()=>{
  if(mode==='result'&&results.length>1){channel=results[0].i;start(auto)}
  else if(mode==='paused')launch(channel);
  else start(auto,true);
};
$('next').onclick=()=>{
  const state=albumState();
  if(auto){
    channel=results[0].i;
    if(!state.channels[channel].open){
      while(channel>0&&!state.channels[channel].open)channel--;
      return home(channel);
    }
    start(false,results.length===1);
  }else{
    const next=(channel+1)%shows.length;
    if(state.channels[next].open)channel=next;
    start(false,true);
  }
};
function input(e,id,up=false){
  if(mode!=='playing'||auto)return;
  const n=round.input(sound.time(e.timeStamp),id,up);
  if(n&&sound.bus){
    sound.cue(n.kind);
    const {combo}=round.result(n.hit);
    if(combo>0&&combo%10===0)sound.cheer();
  }
}
main.addEventListener('pointerdown',e=>{
  if(mode!=='playing'||e.target.closest('button')||!e.isPrimary||e.button!==0)return;
  main.setPointerCapture(e.pointerId);
  input(e,e.pointerId);
});
main.addEventListener('pointerup',e=>input(e,e.pointerId,true));
main.addEventListener('pointercancel',e=>round.cancel(e.pointerId));
document.addEventListener('keydown',e=>{
  if($('album').open)return;
  if(e.key==='Escape'){
    if(mode==='paused')launch(channel,true);
    else pause();
  }
  if(mode==='playing'&&e.code==='Space'&&!e.target.closest('button')){
    e.preventDefault();
    if(!e.repeat)input(e,'keyboard');
  }
});
document.addEventListener('keyup',e=>{if(e.code==='Space')input(e,'keyboard',true)});
document.addEventListener('visibilitychange',()=>{if(document.hidden)pause()});
window.addEventListener('blur',pause);
main.addEventListener('contextmenu',e=>{if(mode==='playing')e.preventDefault()});
function render(t){
  round.expire(t);
  const intro=t<2000,outro=t>=58000;
  const player=!intro&&!outro&&t%4000<2000;
  const soon=!intro&&!outro&&!player&&t%4000>=3500;
  showText('turn',intro?'준비!':outro?'방송 끝!':player?(auto?'따라 하기':'내 차례!'):soon?'곧 내 차례':'잘 봐요');
  $('turn').classList.toggle('mine',player);
  const feedback=round.feedback;
  const missed=round.notes.some(n=>!n.demo&&n.hit==null&&t-n.at>145&&t-n.at<375);
  let message=player?'':'시범을 봐요';
  if(round.active)message='잎에 닿으면 떼요!';
  else if(auto&&round.notes.some(n=>!n.demo&&n.at<=t&&t-n.at<240))message='딱 맞아요!';
  else if(feedback&&t-feedback.at<285)message=feedback.text;
  else if(missed)message='아차!';
  showText('judge',intro?shows[channel].title:outro?'수고했어요!':message);
  const current=tally(t);
  showText('left',Math.ceil((60000-t)/1000)+'초');
  $('meter').firstElementChild.style.transform='scaleX('+t/60000+')';
  drawScene(channel,t,round);
  const special=outro&&!auto&&current.rating>=targets.ending;
  if(special&&$('special').hidden){
    printArt($('sceneCard'),channel,true);
    showText('sceneTitle',souvenir[channel][1]);
    showText('specialRating','특별 엔딩　시청률 '+$('rating').textContent);
  }
  $('special').hidden=!special;
}
function loop(){
  if(mode==='home'){
    const t=(performance.now()-previewStart)%60000;
    drawScene(channel,(t+2400)%60000,round,true);
  }else if(mode==='playing'){
    const t=Math.max(from,sound.time());
    if(t>=60000)finish();else render(t);
  }
  requestAnimationFrame(loop);
}
home(0);
loop();
