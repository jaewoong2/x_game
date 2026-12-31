const puddingArt = `<defs>
 <linearGradient id="custard" x2="0" y2="1"><stop stop-color="#ffa32b"/><stop offset=".45" stop-color="#ffdf58"/><stop offset="1" stop-color="#ffbd32"/></linearGradient>
 <linearGradient id="syrup" x2="0" y2="1"><stop stop-color="#d5501a"/><stop offset="1" stop-color="#a7381c"/></linearGradient>
 <path id="glint" d="M0 -12 Q1 -2 9 0 Q1 2 0 12 Q-2 2 -9 0 Q-2 -2 0 -12Z" stroke="none"/>
 <g id="cherry">
 <path d="M0 0 Q-4 -27 18 -39" fill="none" stroke-width="3"/>
 <path d="M5 -24 Q-18 -24 -22 -41 Q0 -43 5 -24" fill="#58b88a" stroke-width="2.8"/>
 <path d="M0 -10 C-20 -20 -25 14 -4 17 C14 21 25 -14 0 -10Z" fill="#f84839" stroke-width="3"/>
 <path d="M-10 1 Q-10 -3 -6 -4" stroke="#ffe1ae" stroke-width="4"/>
 </g>
</defs>
<!-- 접시와 체리는 푸딩의 반동에 따라 움직이지 않는다. -->
<ellipse cx="210" cy="407" rx="154" ry="37" fill="#af523b" opacity=".19" stroke="none"/>
<path d="M50 371 Q67 434 210 435 Q354 434 370 371Z" fill="#62bdad"/>
<ellipse cx="210" cy="370" rx="161" ry="52" fill="#fffdf1"/>
<ellipse cx="210" cy="369" rx="145" ry="42" fill="#fff9df" stroke="#36af9d" stroke-width="4"/>
<ellipse cx="210" cy="372" rx="125" ry="32" fill="#eca65b" stroke="none"/>
<ellipse cx="210" cy="373" rx="112" ry="25" fill="#c76528" stroke="none"/>
<g id="body">
 <path d="M-76 -119 C-86 -99 -89 -49 -105 -24 C-128 15 129 16 105 -24 C89 -49 86 -99 76 -119 Q0 -162 -76 -119Z" fill="url(#custard)"/>
 <path d="M-93 -30 Q-87 -49 -82 -76" fill="none" stroke="#fff6a1" stroke-width="9"/>
 <path d="M-94 -19 Q-30 5 73 -15" fill="none" stroke="#ffec83" stroke-width="5"/>
</g>
<g id="caramel">
 <path d="M-76 -119 C-81 -103 -87 -74 -72 -78 Q-65 -79 -64 -92 Q-63 -101 -50 -96 Q-22 -89 14 -94 Q13 -95 13 -87 C14 -75 24 -75 26 -87 Q27 -100 49 -99 Q68 -98 76 -108 L76 -119Z" fill="url(#syrup)" stroke-width="3"/>
 <ellipse cy="-119" rx="76" ry="22" fill="#e96720"/>
 <path d="M-56 -121 Q-41 -131 -8 -131 M6 -131 L16 -130" stroke="#ffbb65" stroke-width="6" fill="none"/>
</g>
<use href="#cherry" transform="translate(310 376) rotate(17) scale(1.06)"/>
<g id="spoon">
 <path d="M24 -2 L119 -9 Q142 -9 141 1 Q141 13 119 10 L24 7Z" fill="#acd7de"/>
 <path d="M59 -4 L120 -12 C150 -15 151 14 121 13 L59 9Z" fill="#f65b43"/>
 <path d="M70 0 L117 -6" stroke="#ffa987" stroke-width="3"/>
 <path d="M32 -2 C12 -21 -29 -12 -34 -2 C-37 6 -25 13 0 13 Q23 13 32 5Z" fill="#b5dbe6"/>
 <path d="M-23 -2 Q-4 -10 12 -5" stroke="white" stroke-width="5" fill="none"/>
</g>
<g id="host">
 <path d="M-6 -31 Q0 -44 6 -31 L14 -15 L33 -13 Q46 -11 35 0 L22 12 L24 29 Q26 44 13 36 L0 28 L-16 36 Q-29 42 -25 27 L-22 11 L-36 -3 Q-44 -13 -30 -14 L-13 -15Z" fill="#ffcd32"/>
 <path d="M-4 -22 L0 -30" stroke="#fff9b2" stroke-width="4"/>
</g>
`;
const shape=(d,c='none',extra='')=>`<path d="${d}" fill="${c}" ${extra}/>`;
const oval=(x,y,w,h,c='#482626',s=0)=>`<ellipse cx="${x}" cy="${y}" rx="${w}" ry="${h}" fill="${c}" stroke-width="${s}"/>`;
const box=(x,y,w,h,r,c,s=3)=>`<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${c}" stroke-width="${s}"/>`;
const group=(x,y,art,k=1,rot=0)=>`<g transform="translate(${x} ${y}) rotate(${rot}) scale(${k})">${art}</g>`;
const repeat=(n,fn)=>Array.from({length:n},(_,i)=>fn(i)).join('');
const smile=(closed=false)=>oval(-41,10,11,6,'#ff977c')+oval(41,10,11,6,'#ff977c')+
  (closed?shape('M-31 -6l10 6 -10 5M31 -6L21 0l10 5'):oval(-25,0,5,8)+oval(25,0,5,8))+shape('M-7 5q7 10 14 0');
function head(blink){
  return oval(-57,4,11,14,'#f9af83',4)+oval(57,4,11,14,'#f9af83',4)+
  box(-56,-50,112,97,38,'#ffd4a3',4)+
  shape('M-55 0 Q-77 -65 -26 -64 Q20 -89 48 -53 Q72 -45 54 0 L42 -27 Q14 -8 -8 -19 L5 -31 Q-21 -17 -44 -25Z','#47343c')+
  shape('M-42 -45q8 -8 22 -8','none','stroke="#795958"')+group(0,8,smile(blink))+
  shape('M-41 -6h30v26h-30z M11 -6h30v26H11z M-11 4h22','none','stroke-width="2.4"');
}
function penguin(clap){
  return oval(0,0,65,79,'#264361',5)+oval(0,22,54,54,'#fffbef')+
    oval(-20,-13,29,34,'#fffbef')+oval(20,-13,29,34,'#fffbef')+
    (clap?shape('M-31 -10l9 -6 8 6M31 -10l-9 -6 -8 6'):oval(-23,-12,5,7)+oval(23,-12,5,7))+
    oval(-35,0,10,5,'#ffb99e')+oval(35,0,10,5,'#ffb99e')+
    shape('M-13 0Q0 -14 13 0Q0 21 -13 0','#ffb02d')+
    shape('M-57 -44Q0 -59 57 -44L53 -58Q0 -74 -53 -58Z','#f04f45')+
    shape('M49 -50Q58 -80 79 -66L67 -52L88 -36Q59 -31 49 -50','#ed4f41');
}
function roll(){
  return oval(0,0,60,60,'#263f42',4)+oval(0,0,49,49,'#fffbed',3)+
    repeat(12,i=>group(0,0,oval(0,38,3,5,'#efe0b4'),1,i*30))+
    box(-26,-25,27,29,6,'#f47840')+box(2,-25,25,29,6,'#ffc936')+
    box(-26,5,33,19,5,'#77be70')+box(8,4,18,21,5,'#f2949d');
}
function logo(i){
  return `<svg viewBox="-80 -71 160 142" stroke="#482626" stroke-width="6" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true">${[
    shape('M-44 -37Q0 -60 44 -37L61 36Q0 65 -61 36Z','#ffd049')+oval(0,-36,44,14,'#e67428',5)+shape('M-36 -12l-6 29','none','stroke="#fff6a1"'),
    group(0,11,head(false),.93),oval(0,4,66,48,'#fffcf3',5)+shape('M-40 -11q8 -12 24 -14','none','stroke="#f9e5d8"'),
    group(0,3,penguin(),.8),roll()][i]}</svg>`;
}
// 배경은 경과 시간만 읽는다. 같은 시각이면 점수와 무관하게 같은 장면이 나온다.
function backdrop(i,t){
  const s=t/1000, p=s/60, sway=Math.sin(s*3),late=s>40;
  const wall=repeat(12,j=>box(44*j-52,-120,19,410,0,'#ffffff45',0));
  const floor=box(-300,208,1020,620,0,shows[i].floor)+
    repeat(19,j=>box(j*43-180,210,21,600,0,'#ffffff30',0))+
    repeat(12,j=>box(-250,210+j*43,920,21,0,'#ffffff35',0));
  let art='';
  if(i===0){
    const chef=head(late)+shape('M-46 -42L-50 -60C-92 -70 -69 -126 -34 -111Q0 -151 29 -110C85 -133 94 -66 50 -59L44 -42Z','#fffaf3')+
      shape('M-34 -57h70 M-20 -71l-3 -16M18 -71l2 -16');
    art=box(23,63,104,82,7,'#99dcde')+shape('M75 63v81M23 100h104')+
      group(171+17*sway,149,chef,.65,sway*(late?20:5))+
      box(-20,178,460,40,3,'#cb9566')+
      group(100,161,shape('M-54 -7h108M-40 -7Q-35 31 0 28Q35 31 40 -7Z','#5e9a9b')+box(-45,-15,90,10,5,'#ffe285'),1,late?sway*10:0);
    if(s>10)art+=repeat(5,j=>oval(86+23*Math.sin(s+j),138-(s*19+j*22)%105,11+p*15,17+p*12,'#fff9e0c7'));
    if(s>26)art+=group(94,178,shape('M-36 0Q-60 -28 -30 -65L-17 -38 Q-10 -55 1 -88Q8 -44 21 -42L30 -59Q58 -8 29 0Z','#ff8242'),.54+p*.5+.09*sway);
    if(late)art+=group(333-60*p,133,box(-8,0,34,58,9,'#f6634a')+shape('M10 2V-8H-29')+repeat(8,j=>oval(-35-j*15,9*Math.sin(s*4+j),14,15,'#fffefa')),1,-10);
  }else if(i===1){
    const paper=40+p*185;
    art=box(21,45,236,138,6,'#579e94')+
      shape('M44 149v-75M44 149h177 M57 127l37 -32 26 21 33 -23 23 28 33 -38','none','stroke="#fff9e2"')+
      box(104,166,125,55,5,'#8a6051')+
      group(140,127,box(-53,-32,106,77,11,'#cd6148')+box(-44,-23,67,57,9,'#b3e5d4')+
        shape('M-27 -8h34M-27 5h21 M-5 -33L-26 -53M-5 -33L15 -52')+oval(36,-8,6,6,'#ffdd6a'),.93,sway*7)+
      group(301,56,box(-38,0,76,paper,3,'#fffdf0')+repeat(Math.floor(paper/12),j=>shape(`M-25 ${8+j*12}h${j%2?49:34}`,'none','stroke-width="2"')),1,sway*4);
    if(late)art+=repeat(5,j=>group(50+j*74,190-(s*30+j*29)%142,box(0,0,32,44,0,'white'),1,23*sway+j*36));
  }else if(i===2){
    art=oval(210,80,72,72,'#ffbc82')+shape('M-90 199Q79 8 220 183Q340 14 521 155V230H-90Z','#99cfb1')+
      repeat(3,j=>group(78+j*132,140,oval(-18,-44,13,32,'#fffaf0',3)+oval(18,-44,13,32,'#fffaf0',3)+
        oval(0,25,31,43,'#ffacaa',3)+oval(0,0,43,34,'#fffaf0',3)+group(0,0,smile(),.61)+
        shape('M-25 29L-51 -4 M25 29L51 -4'),.75,late&&j===2?180+20*sway:(12+p*45)*Math.sin(s*1.4+j)));
  }else if(i===3){
    art=shape('M-70 181L91 27L196 149L310 10L487 181Z','#a2cee5')+
      shape('M49 70L91 27L130 73L93 56L77 73Z M255 77L310 10L362 60L309 44L290 61Z','#fff')+
      box(-50,170,520,45,9,'#f9ffff')+
      repeat(5,j=>group(54+j*76+(late&&j===4?-1*(s-40)*20:0),148+7*Math.cos(s*3+j),penguin(false),.49,Math.sin(s*3+j*.37)*(late?41:12)))+
      repeat(14,j=>oval(j*36-26,(s*19+j*51)%196,4,4,'white'));
  }else{
    art=box(-55,146,530,65,20,'#879bab')+repeat(9,j=>group((j*63+s*40)%566-80,180,roll(),.4,s*100))+
      group(201,0,box(-16,-120,32,200,7,'#829898')+box(-51,59,102,54,13,'#eb8d48')+
        shape('M-33 80h66M-33 91h66M-26 113l-18 29 22 12M26 113l18 29 -22 12'),1,9*sway)+
      repeat(Math.floor(p*11),j=>group(358-(j%3)*42,171-39*Math.floor(j/3),roll(),.4,late?j*17+15*sway:0));
    if(s>52)art+=group((s-52)*59-40,70+30*sway,roll(),.69,s*145);
  }
  return wall+'<g opacity=".68" stroke-width="3">'+art+'</g>'+floor;
}
const clamp=x=>Math.max(0,Math.min(x,1));
const ease=x=>(1-Math.cos(Math.PI*clamp(x)))/2;
const move=(id,s)=>document.getElementById(id).setAttribute('transform',s);
function bounce(age){
  if(age<0||age>390)return 0;
  const keys=[[0,0],[70,1],[160,-.48],[240,.19],[320,-.07],[390,0]];
  for(let i=1;i<keys.length;i++){
    const [a,x]=keys[i-1],[b,y]=keys[i];
    if(age<=b)return x+(y-x)*ease((age-a)/(b-a));
  }
}
// 다음 입력의 예고와 이미 판정한 동작의 반동을 별도로 계산한다.
function pose(round,t,side=null){
  let lift=0,contact=0,last=-Infinity,stretch=0,holding=false,miss=false,action='tap',index=0;
  const notes=round.notes;
  for(const [i,n] of notes.entries()){
    if(side!==null&&n.side!==side)continue;
    const dt=t-n.at;
    if(dt < -300)break;
    if(n.hit!=null&&n.hit<=t){
      last=n.hit;action=n.kind;index=i;
    }
    if(n.kind==='down'&&n.hit!=null&&t>=n.hit){
      const end=notes[i+1];
      if(t<(end.hit??end.at+120)&&(round.watch||n.demo||round.active?.index===i)){
        stretch=clamp((t-n.hit)/(end.at-n.hit));
        holding=true;
      }
    }
    if(dt>120&&dt<370&&n.hit==null)miss=true;
    if(n.kind==='up')continue;
    if(dt>=-250&&dt<0&&(n.hit==null||n.hit>t)){
      const x=(dt+250)/250;
      lift=Math.sin(Math.PI*x);
      contact=Math.max(contact,ease((x-.45)/.55));
    }
    if(dt>=0&&dt<175&&(n.hit==null||n.hit>=n.at||t-n.hit<140))contact=Math.max(contact,1-ease(dt/175));
  }
  const age=t-last;
  const w=bounce(age)*(notes[index+1]?.at-notes[index]?.at===250 ? .61 : 1);
  return {age,w,lift,contact,miss,stretch,action,holding,index,pressed:age<145};
}
function drawPudding({lift,contact,w,age},prefix=''){
  move(prefix+'body',`translate(210 370) scale(${1+.15*w} ${1-.26*w})`);
  move(prefix+'caramel',`translate(210 ${370+31*w}) scale(${1+.12*bounce(age-30)} ${1-.03*w})`);
  const y=190-39*lift+20*contact;
  const tip=y+(219+31*w-y)*(1-ease((age-65)/75));
  const rot=-24+13*contact-9*lift;
  move(prefix+'spoon',`translate(210 ${tip}) rotate(${rot})`);
  const r=rot*Math.PI/180;
  move(prefix+'host',`translate(${210+126*Math.cos(r)} ${tip+126*Math.sin(r)}) rotate(${rot*.6})`);
}
function office({miss,contact,lift,w,pressed},t){
  const sleepy=miss||contact>.56&&!pressed;
  const nod=contact*31-lift*12-w*31+(miss?15:0);
  return oval(210,418,163,23,'#8e6c8a',0)+box(124,261,172,150,31,'#536296')+
    shape('M121 380 Q133 313 210 320 Q287 313 299 380Z','#fffdf0')+
    shape('M199 349h22l3 41h-28z','#fa7650')+
    group(210,273+nod,head(sleepy),1.31,nod*.52)+
    box(42,377,336,46,12,'#cf8861',4)+box(36,370,348,25,11,'#ffcc88',4)+
    group(308,353,box(14,-9,24,24,8,'#eefff4')+box(-21,-19,44,41,9,'#8ed8bb')+shape('M-9 -29q-9 -10 1 -19'),1,4*w)+
    (pressed?shape('M99 240l-19 -19M90 252l-24 -2M328 240l15 -16','none','stroke-width="7"'):
      group(307,244-(t%1800)*.016,shape('M-10 -10h22L-10 10h22','none','stroke-width="6"'),miss?1.4:.87,-8));
}
function rice({holding,stretch,action,w,lift,contact,miss},t){
  const pop=action==='up'?w:0;
  const width=holding?96+45*stretch:89+pop*30;
  const height=holding?115-37*stretch:137+lift*21-contact*9-pop*28;
  const leaf=shape('M0 0Q-8 -30 31 -33Q38 0 0 0Z','#68bd76')+shape('M-2 1l22 -23');
  return oval(210,368,183,54,'#e3ab85',4)+oval(210,359,183,54,'#fff9de',4)+
    group(351,351,leaf)+group(69,351,leaf,1,-90)+
    group(210,374+Math.min(0,pop*61),
      shape(`M${-width} -24 C${-width} ${-height*1.45} ${width} ${-height*1.45} ${width} -24 Q${width} 4 0 4 Q${-width} 4 ${-width} -24`,'#fffbef')+
      shape(`M-55 ${-height*.70}q10 -14 25 -17`,'none','stroke="#f9e5d8" stroke-width="8"'),1,miss?9:0)+
    (holding?'':group(210,194+20*contact-17*lift,shape('M-21 0L0 16L21 0','none','stroke="#b64256" stroke-width="9"')));
}
function gym({lift,contact,pressed,w,miss},t){
  const clap=pressed?1:Math.max(0,.2+.56*contact-.35*lift);
  const arm=shape('M0 -11 Q-22 -24 -58 -10Q-76 3 -56 15Q-23 21 0 9Z','#305475');
  return oval(210,405,141,25,'#508ebb')+oval(210,395,143,25,'#fffcf4',4)+
    group(210,294+18*lift-15*w,
       oval(-34,78,27,11,'#ffae35',4)+oval(34,78,27,11,'#ffae35',4)+penguin(pressed)+
       repeat(2,j=>`<g transform="scale(${j?1:-1} 1)">${group(-58,28,arm,1,32-205*clap)}</g>`),1.17,miss?19:3*Math.sin(t/420));
}
function factory({lift,contact,w,pressed,age},t){
  const arm=shape('M-64 0H58V52H-28Q-64 50 -64 0Z','#f5ffff')+
    shape('M-51 9h90M20 19L2 36M36 19L18 36','none','stroke="#99bfc9"')+box(58,-5,88,21,9,'#fd674a')+oval(129,6,4,4,'white');
  const cut=clamp(age/480);
  return box(14,350,392,71,23,'#729597',4)+
     repeat(7,j=>group(47+j*54,386,oval(0,0,18,18,'#f0eacb',3)+shape('M0 -9V9'),1,t*.16))+
     box(179,267,203,86,27,'#2a4c46',4)+
     repeat(3,j=>shape(`M${272+35*j} 283v48`,'none','stroke="#466d5e" stroke-width="7"'))+
     group(177,310,roll(),.76)+
     (age<480?group(166-183*cut,309-50*Math.sin(Math.PI*cut),roll(),.77,-220*cut):'')+
     group(183,168-49*lift+39*contact+49*w,arm,1.1,pressed?0:-10+10*contact-13*lift);
}
function setupScene(i){
  const canvas=document.getElementById('kitchen');
  if(canvas){
    canvas.hidden=true;
    document.getElementById('stage').style.display='';
  }
  const foreground=i===0 ? '<g id="first">'+puddingArt+'</g><g id="second" display="none">'+
    puddingArt.replaceAll('id="','id="twin-').replaceAll('url(#','url(#twin-')+'</g>' : '';
  document.getElementById('stage').innerHTML='<g id="backdrop"></g><g id="foreground">'+
    foreground+'</g><g id="burst"></g><g id="ending"></g>';
}
function drawScene(i,t,round,preview=false){
  if(i===0&&typeof drawKitchen==='function'){
    kitchen.hidden=false;
    if(drawKitchen(t,round,preview)){
      const stage=document.getElementById('stage');
      // 마지막 두 초에는 카메라에 캐러멜이 튀는 장면을 주방 위에 겹친다.
      if(!preview&&t>=58000){
        stage.style.display='';
        document.getElementById('ending').innerHTML=punchline(i,t);
      }else stage.style.display='none';
      return;
    }
    kitchen.hidden=true;
  }
  const bg=document.getElementById('backdrop');
  const step=Math.floor(t/80);
  if(bg.dataset.step!==String(step)){
    bg.dataset.step=step;
    bg.innerHTML=backdrop(i,step*80);
  }
  const ending=document.getElementById('ending');
  if(!preview&&t>=58000)ending.innerHTML=punchline(i,t);
  else if(ending.firstChild)ending.replaceChildren();
  const p=pose(round,t);
  const front=document.getElementById('foreground');
  const twins=i===0&&t>=17900&&t<41800;
  if(i===0){
    // 두 푸딩은 각자 자기 차례에만 움직인다.
    const second=document.getElementById('second');
    second.setAttribute('display',twins?'inline':'none');
    if(twins){
      for(const side of [0,1]){
        move(side?'second':'first',`translate(${side?310:110} 376) scale(.59) translate(-210 -370)`);
        drawPudding(pose(round,t,side),side?'twin-':'');
      }
    }else{
      const size=t>=41800?1.18:1;
      move('first',`translate(210 364) scale(${size}) translate(-210 -370)`);
      drawPudding(p);
    }
  }else front.innerHTML=[null,office,rice,gym,factory][i](p,t);
  const width=document.getElementById('stage').clientWidth;
  const height=document.getElementById('stage').clientHeight;
  const extra=Math.max(0,420*height/width-468);
  const scale=preview ? .84 : 1;
  const y=preview ? -41+Math.min(85,extra*.26) : extra*.17;
  move('backdrop',`translate(0 ${-extra*.15-(preview?25:0)})`);
  move('foreground',`translate(210 ${y+272}) scale(${scale}) translate(-210 -272)`);
  const k=clamp(p.age/310);
  const cx=twins?(round.notes[p.index].side?310:110):210;
  const burst=document.getElementById('burst');
  if(k===1){
    if(burst.firstChild)burst.replaceChildren();
  }else{
    burst.innerHTML=group(cx,(twins?337:296)+y,
      repeat(6,j=>group(Math.cos(j*1.047)*(108+39*k),Math.sin(j*1.047)*(75+22*k),
        shape('M0 -15L4 -4L13 0L4 4L0 15L-4 4L-13 0L-4 -4Z','#fff082','stroke-width="2"'),Math.sin(k*Math.PI),j*10)),scale*(twins ? .58 : 1));
  }
}
// 입력을 모두 마친 뒤에만 카메라 앞까지 크게 움직인다.
function punchline(i,t){
  const a=(t-58000)/1000;
  if(a<0)return '';
  const grow=ease(a/.57),fall=ease((a-.28)/.58);
  if(i===0){
    return group(212,290,shape('M-94 -26 Q-204 -145 -70 -95 Q-22 -80 6 -155 Q35 -185 43 -96 Q58 -48 153 -94 Q214 -93 139 -19 Q85 6 148 88 Q163 145 65 108 Q-6 78 -41 159 Q-85 192 -80 99 Q-78 57 -178 93 Q-205 76 -154 42Z','#d87727')+
      shape('M-101 -56q-19 -41 31 -18 M79 -51l42 -17','none','stroke="#ffbe65" stroke-width="12"'),grow,-6);
  }
  if(i===1)return repeat(10,j=>group(40+j*39,-60+ease((a-j*.057)/.83)*(436-j%3*34),
    box(-49,-69,98,138,4,'#fffef4')+repeat(6,k=>shape(`M-29 ${k*17-45}h${k%2?41:58}`)),.97,19*Math.sin(5*a+j)));
  if(i===2)return repeat(4,j=>group(110+j*64,336-fall*(240-j*53),
    oval(-18,-44,13,32,'#fffaf0',3)+oval(18,-44,13,32,'#fffaf0',3)+
    oval(0,0,43,34,'#fffaf0',3)+group(0,0,smile(true),.61),grow*.83,fall*350+j*16));
  if(i===3)return repeat(5,j=>group(-80+ease((a-.09*j)/1.05)*(171+j*60),
    365-j%2*70, penguin(true),.64,88+9*Math.sin(a*9+j)));
  return group(210,292,roll(),2.65*grow,360*fall);
}
