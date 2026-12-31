// 마지막 칸은 다섯 방송의 스티커를 전부 모았을 때 열리는 단체 사진이다.
const souvenir=[
  ['푸딩 탄력 검사','한 숟갈의 반동','한 번 더 두드렸더니 요리사까지 천장에 닿았어요.'],
  ['직장인 졸음 참기','보고서로 퇴근합니다','부장님, 보고서는 벌써 날려 보냈습니다.'],
  ['찹쌀떡 스트레칭','달까지 한 번 더','찹쌀떡을 늘리던 토끼들이 이번엔 달까지 뛰어올라요.'],
  ['펭귄 국민체조','빙판 위의 앙코르','체조는 끝났는데 펭귄이 한 바퀴 더 돌아요. 이번엔 한 발로요.'],
  ['김밥 공장','막차는 김밥 열차','오늘 마지막 김밥이 출발해요. 다음 역은 야식입니다.'],
  ['단체 사진','우리 방송, 계속됩니다','다섯 방송을 마친 출연진이 한자리에 모였어요. 신입 PD님, 내일도 잘 부탁해요!']
];
function printArt(canvas,i,ending=false){
  const sheet=$(ending?'endingSheet':'stickerSheet');
  const ctx=canvas.getContext('2d');
  ctx.clearRect(0,0,canvas.width,canvas.height);
  if(!sheet.naturalWidth){
    if(!sheet.complete)sheet.addEventListener('load',()=>printArt(canvas,i,ending),{once:true});
    return;
  }
  const y=512*Math.floor(i/3);
  if(ending){
    ctx.drawImage(sheet,512*(i%3)+3,y+3,506,506,0,0,canvas.width,canvas.height);
    return;
  }
  // 윗줄에서 푸딩 접시와 서류 더미 사이의 여백은 아래로 갈수록 왼쪽으로 옮겨 간다.
  const [left,right]=[[0,512],[500,1032],[1032,1536],[0,500],[500,1010],[1010,1536]][i];
  const scale=canvas.width/Math.max(512,right-left);
  ctx.save();
  ctx.translate((canvas.width-(right-left)*scale)/2,(canvas.height-512*scale)/2);
  ctx.scale(scale,scale);
  ctx.translate(-left,-y);
  if(i<2){
    const side=i===0?left:right;
    ctx.beginPath();
    ctx.moveTo(side,0);
    ctx.lineTo(512,0);
    ctx.lineTo(512,352);
    ctx.lineTo(500,384);
    ctx.lineTo(500,512);
    ctx.lineTo(side,512);
    ctx.clip();
  }
  ctx.drawImage(sheet,left,y,right-left,512,left,y,right-left,512);
  ctx.restore();
}
function displayAlbum(i=null){
  const progress=albumState();
  const grid=$('collection'),card=$('postcard');
  const isGrid=i===null;
  const finale=i===shows.length;
  const prize=finale?{sticker:progress.finale,ending:progress.finale}:progress.channels[i];
  grid.hidden=!isGrid;
  card.hidden=isGrid||!prize.sticker;
  $('albumBack').hidden=isGrid;
  showText('albumCount','스티커 '+progress.collected+' / '+shows.length+'장');
  if(isGrid){
    showText('albumTitle','방송 기념 앨범');
    showText('caption',progress.finale?'단체 사진까지 모았어요. 그림을 눌러 다시 보세요.':'시청률 70%에 스티커, 90%에 특별 엔딩이 열려요. 스티커 다섯 장을 모으면 단체 사진도 볼 수 있어요.');
    grid.replaceChildren();
    souvenir.forEach(([name],j)=>{
      const final=j===shows.length;
      const has=final?progress.finale:progress.channels[j].sticker;
      const ending=final?progress.finale:progress.channels[j].ending;
      const b=document.createElement('button'),picture=document.createElement('canvas');
      picture.width=picture.height=216;
      printArt(picture,j);
      b.classList.toggle('missing',!has);
      const state=ending?(final?'완성':'엔딩 보기'):has?'스티커':final?'5장 필요':'미수집';
      b.setAttribute('aria-label',name+' '+state);
      const tag=document.createElement('small');
      tag.textContent=state;
      b.append(picture,final?name:shows[j].short,tag);
      b.onclick=()=>displayAlbum(j);
      grid.append(b);
    });
  }else{
    const [name,title,caption]=souvenir[i];
    showText('albumTitle',prize.ending?title:name);
    if(prize.sticker)printArt(card,i,prize.ending);
    card.classList.toggle('scene',prize.ending);
    card.setAttribute('aria-label',prize.ending?caption:name+' 기념 스티커');
    const hint=finale?'스티커를 '+(shows.length-progress.collected)+'장 더 모으면 단체 사진을 볼 수 있어요.':
      '최고 시청률 '+records.best(i,'rating').toFixed(1)+'%\n'+(prize.sticker?'시청률 90%를 달성하면 특별 엔딩이 열려요.':'시청률 70%를 달성하면 이 스티커를 받아요.');
    showText('caption',prize.ending?caption:hint);
  }
  if(!$('album').open)$('album').showModal();
  $(isGrid?'closeAlbum':'albumBack').focus({preventScroll:true});
  $('album').scrollTop=0;
}
function rewardButton(results,progress){
  const final=results.some(r=>r.finale);
  const single=results.length===1;
  const first=results[0];
  const earned=results.filter(r=>r.sticker||r.ending);
  const i=final?shows.length:single?first.i:earned[0]?.i;
  const button=$('reward');
  button.hidden=auto||i==null||(!final&&!progress.channels[i].sticker);
  if(button.hidden)return;
  printArt($('prize'),i);
  const label=final?'단체 사진이 열렸어요':!single?'새로 모은 기념품 보기':
    progress.channels[i].ending?'특별 엔딩 보기':'기념 스티커 보기';
  showText('prizeText',label+'  ›');
  button.onclick=()=>displayAlbum(single||final?i:null);
}
