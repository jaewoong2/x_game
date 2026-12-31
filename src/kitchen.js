// 원본 그림에서 냄비 바닥과 접시 중심을 기준으로 각 동작의 위치를 맞춘다.
const kitchen=document.getElementById('kitchen');
const brush=kitchen.getContext('2d');
const plates=document.getElementById('props');
const chef=document.getElementById('chef');
const room=document.getElementById('room');
const cuts=[
  [25,44,465,416,379,455], [519,52,472,408,878,455], [1035,50,457,410,1370,455],
  [24,550,462,431,371,973], [491,550,508,431,886,973], [1015,550,508,431,1400,973]
];
const puddingFrames=[
  [197,28,370,274], [925,115,444,182], [212,333,350,352], [938,398,383,281]
];
function cook(t,floor,wall){
  // 네 박 시범이 시작될 때 큰 동작을 보여 주고 응답 중에는 잔동작만 남긴다.
  const beat=Math.floor(t/500);
  const tick=Math.floor(t/80)*80;
  const phase=beat%32;
  const frame=t>=58000?(t<58800?4:5):
    phase<4?0:phase<6?1:phase<12?2:phase<20?(phase%4===0?2:3):phase<22?4:phase<28?5:0;
  const [sx,sy,w,h,pot,base]=cuts[frame];
  const scale=Math.max(.1,Math.min(.36,(floor-50)/420));
  const x=111+103*scale;
  brush.save();
  brush.translate(x,floor);
  brush.scale(scale,scale);
  const strain=frame===2||frame===3;
  brush.translate(strain?Math.sin(tick*.039)*3:0,0);
  brush.drawImage(chef,sx,sy,w,h,sx-pot,sy-base,w,h);
  // 뚜껑이 튀면 냄비 옆으로 거품이 포물선을 그리며 떨어진다.
  if(frame===4||frame===5){
    const seconds=(t>=58000?t-58000:t%16000-10000)/1000;
    for(let j=0;j<10;j++){
      const age=seconds-.043*j;
      if(age<0||age>1)continue;
      const y=-164-(594+46*(j%4))*age+942*age*age;
      if(y>-12)continue;
      brush.beginPath();
      brush.arc((j%2?1:-1)*(153+j*26)*age,y,7+j%4*3,0,Math.PI*2);
      brush.fillStyle='#fff8e3';
      brush.strokeStyle='#76462e';
      brush.lineWidth=3;
      brush.fill();
      brush.stroke();
    }
  }
  if(frame===4||strain||frame===1){
    for(let i=0;i<3;i++){
      const u=((tick+i*400)%1200)/1200;
      const dx=67+Math.sin(u*5+i)*13+u*31;
      const dy=-(frame===4?234:127)-u*176;
      brush.globalAlpha=Math.sin(u*Math.PI)*.8;
      brush.fillStyle='#fffdf0';
      brush.beginPath();
      brush.arc(dx,dy,6+u*17,0,Math.PI*2);
      brush.fill();
    }
  }
  brush.restore();
  brush.save();
  brush.globalAlpha=.18+.17*Math.cos(t*.01257);
  brush.fillStyle='#fff253';
  brush.beginPath();
  brush.arc(366,floor-101*wall,11*wall,0,Math.PI*2);
  brush.fill();
  brush.restore();
}
function sparkle(x,y,size,rot){
  brush.save();
  brush.translate(x,y);
  brush.rotate(rot);
  brush.beginPath();
  for(let i=0;i<8;i++){
    const r=size*(i%2?.35:1);
    brush.lineTo(r*Math.cos(i*Math.PI/4),r*Math.sin(i*Math.PI/4));
  }
  brush.closePath();
  brush.fillStyle='#fff573';
  brush.fill();
  brush.strokeStyle='#a95413';
  brush.lineWidth=1.6;
  brush.stroke();
  brush.restore();
}
function dessert(x,y,scale,p){
  const {age,lift,contact,w}=p;
  brush.save();
  brush.translate(x,y);
  brush.scale(scale,scale);
  brush.drawImage(plates,82,740,588,249,-197,-92,394,167);
  // 눌림, 반동, 기울임을 각각 다른 그림으로 보여 준다.
  const frame=age>=42&&age<113?1:age>=132&&age<205?2:age>=205&&age<284?3:0;
  const [sx,sy,sw,sh]=puddingFrames[frame];
  const height=177-44*w-(frame===2?13*w:0);
  const width=242+28*w;
  const top=30-height;
  brush.drawImage(plates,sx,sy,sw,sh,-width/2-16,top,width,height);
  const spoonY=top+height*(frame===1?.22:.12);
  const gap=40*(1-contact)+58*lift;
  const rebound=age<240?Math.sin(Math.PI*clamp((age-90)/150))*37:0;
  brush.save();
  brush.translate(-26,spoonY-gap*ease((age-75)/45)-rebound);
  brush.rotate((contact*6-lift*10)*Math.PI/180);
  brush.drawImage(plates,850,714,609,265,-54,-117,277,121);
  brush.restore();
  if(age>=0&&age<300){
    const u=age/300;
    for(let j=0;j<6;j++){
      const a=j*Math.PI/3+.23;
      sparkle(-16+Math.cos(a)*(136+33*u),-58+Math.sin(a)*(94+46*u),
        Math.sin(u*Math.PI)*(j%2?10:15),u+.42*j);
    }
  }
  brush.restore();
}
function drawKitchen(t,round,preview){
  if(![plates,chef,room].every(s=>s.complete&&s.naturalWidth))return false;
  const width=kitchen.clientWidth;
  const height=kitchen.clientHeight;
  if(!width||!height)return false;
  const h=420*height/width;
  const pixels=Math.min(2,window.devicePixelRatio||1);
  const pw=Math.round(width*pixels),ph=Math.round(height*pixels);
  if(kitchen.width!==pw||kitchen.height!==ph){kitchen.width=pw;kitchen.height=ph}
  brush.setTransform(pw/420,0,0,ph/h,0,0);
  const floor=h*.32;
  const wall=Math.min(1,floor/135);
  const offset=floor-237*wall;
  if(offset>0)brush.drawImage(room,0,0,941,100,0,0,420,offset+1);
  brush.drawImage(room,0,0,941,630,0,offset,420,282*wall);
  const table=floor+43*wall;
  brush.drawImage(room,0,628,941,1044,0,table-1,420,h-table+1);
  cook(t,floor,wall);
  const bottom=preview?h-62:h-Math.max(0,765-h)*.24;
  const center=table+(bottom-table)*.58;
  const size=Math.min(1,(bottom-table)/(preview?382:463));
  const twins=t>=17900&&t<41800;
  if(twins){
    for(const side of [0,1])dessert(side?313:107,center-20,Math.min(.502,size),pose(round,t,side));
  }else{
    dessert(210,center,size,pose(round,t));
  }
  return true;
}
