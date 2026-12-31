// 세 동물이 기다리거나 손뼉을 치거나 만세를 부르는 그림을 행별로 읽는다.
const fanSheet=document.getElementById('fans');
const audience=document.getElementById('audience').getContext('2d');
const fanFrames=[
  [[40,65,348,359],[464,18,310,406],[868,78,339,346]],
  [[42,470,348,369],[465,430,322,409],[864,487,343,352]],
  [[4,891,431,350],[438,854,371,387],[829,900,405,341]]
];
const confettiColors=['#ff5142','#ffc417','#007f80','#fff9dd'];
const stillAudience=window.matchMedia('(prefers-reduced-motion: reduce)');
const streamers=document.getElementById('streamers');
for(let i=0;i<28;i++){
  const piece=document.createElement('i');
  piece.style.background=confettiColors[i%4];
  streamers.append(piece);
}
// 양옆에서만 색종이를 날려 중앙의 판정 지점을 비워 둔다.
function celebrate(age){
  streamers.hidden=age<0||age>=1150||stillAudience.matches;
  if(streamers.hidden)return;
  for(let i=0;i<streamers.children.length;i++){
    const piece=streamers.children[i];
    const u=(age-(i%7)*35)/940;
    piece.hidden=u<=0||u>=1;
    if(piece.hidden)continue;
    const side=i%2?1:-1;
    const x=50+side*(51-(9+i%9)*Math.sin(u*Math.PI));
    const y=37+i%5*5-(74+i%6*10)*u+114*u*u;
    piece.style.left=x+'%';
    piece.style.top=y+'%';
    piece.style.transform='rotate('+(i*47+520*u*side)+'deg) scaleX('+Math.cos(u*14+i)+')';
    piece.style.opacity=Math.min(1,(1-u)*4);
  }
}
function cheerBurst(age){
  for(let j=0;j<16;j++){
    const u=(age-32*(j%5))/720;
    if(u<0||u>1)continue;
    const sign=j%2?1:-1;
    const x=240+sign*(58+j*5+u*(85+j*4));
    const y=172-(465+j%4*55)*u+560*u*u;
    audience.save();
    audience.translate(x,y);
    audience.rotate(sign*(u*7+j));
    audience.fillStyle=confettiColors[j%4];
    audience.globalAlpha=Math.min(1,(1-u)*4);
    audience.fillRect(-5,-10,10,20);
    audience.restore();
  }
}
function drawAudience(r,t){
  audience.clearRect(0,0,480,228);
  celebrate(r.combo?t-r.lastBurst:Infinity);
  if(!r.fans||!fanSheet.naturalWidth)return;
  const still=stillAudience.matches;
  const age=t-r.lastHit;
  const cheer=t-r.lastCheer;
  const celebrating=r.combo>0&&cheer>=0&&cheer<900;
  if(celebrating&&!still)cheerBurst(cheer);
  for(let i=0;i<r.fans;i++){
    const jump=cheer-i*65;
    const clap=age-i*25;
    const cheering=celebrating&&jump>=0&&jump<700;
    const clapping=r.combo>0&&clap>=0&&clap<220;
    const row=cheering?2:clapping?1:0;
    const [sx,sy,sw,sh]=fanFrames[row][i];
    const x=240+(i-(r.fans-1)/2)*120;
    const k=cheering ? .344 : .324;
    const rise=still?0:cheering?Math.abs(Math.sin(jump*Math.PI/350))*49:
      clapping?Math.sin(clap*Math.PI/220)*13:0;
    audience.drawImage(fanSheet,sx,sy,sw,sh,x-sw*k/2,228-sh*k-rise,sw*k,sh*k);
  }
}
