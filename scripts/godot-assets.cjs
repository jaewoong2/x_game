// 웹 체험판에 들어 있는 원본을 Godot에서 쓸 그림과 음원으로 내보낸다.
const fs=require('node:fs');
const {execFileSync}=require('node:child_process');
const {chromium}=require('playwright');
const {shows,chartFor}=require('../src/rhythm.js');
process.chdir(require('node:path').resolve(__dirname,'..'));
const read=f=>fs.readFileSync(f,'utf8');
const write=(f,data)=>fs.writeFileSync('godot/'+f,data);
for(const f of ['kitchen/set','kitchen/props','kitchen/chef','stickers','audience','endings']){
  write('art/'+f.split('/').pop()+'.png',fs.readFileSync('assets/'+f+'.png'));
}
const unpack=name=>Buffer.from(read('src/'+name+'.js').match(/Data="([^"]+)"/)[1],'base64');
write('sound/cheer.wav',unpack('cheer'));
const rate=44100;
function sound(args,input){
  return execFileSync('ffmpeg',['-loglevel','error',...args,'pipe:1'],{input,maxBuffer:20*1024*1024});
}
const pcm=['-f','f32le','-ar',String(rate),'-ac','1'];
const bg=new Float32Array(sound(['-i','pipe:0',...pcm],unpack('music')).buffer);
const frequencies=[760,350,400,990,220];
function cue(samples,time,hz,tick=false){
  const len=tick?.026:.113;
  let phase=0;
  for(let n=0;n<rate*len;n++){
    const t=n/rate;
    phase+=2*Math.PI*hz*Math.pow(hz===420?2.6:.37,t/len)/rate;
    samples[Math.round(time*rate/1000)+n]+=Math.sin(phase)*(tick?.08:.43)*Math.min(1,t/.003)*Math.exp(-8*t/len);
  }
}
for(const hz of frequencies){
  const a=new Float32Array(Math.ceil(rate*.12));
  cue(a,0,hz);
  execFileSync('ffmpeg',['-loglevel','error','-y',...pcm,'-i','pipe:0','godot/sound/'+hz+'.wav'],{input:a});
}
shows.forEach((show,i)=>{
  // 시범과 박자 소리를 미리 섞어 화면의 프레임 간격에 영향을 받지 않게 한다.
  const a=new Float32Array(60*rate);
  for(let n=0;n<a.length;n++)a[n]=(bg[i*8*rate+n%(8*rate)]||0)*[.63,.62,1,.8,.72][i]*Math.min(1,(a.length-n)/(.55*rate));
  for(let ms=0;ms<58000;ms+=500)cue(a,ms,940,true);
  for(const note of chartFor(show))if(note.demo)cue(a,note.at,frequencies[i]);
  execFileSync('ffmpeg',['-loglevel','error','-y',...pcm,'-i','pipe:0','-b:a','96k','godot/sound/show'+i+'.mp3'],{input:a});
});
write('game/shows.json',JSON.stringify(shows,null,2)+'\n');
(async()=>{
  const browser=await chromium.launch({channel:'chrome',headless:true});
  try{
    const page=await browser.newPage();
    await page.addScriptTag({content:read('src/rhythm.js')+'\n'+read('src/scenes.js')});
    for(let i=1;i<5;i++){
      const png=await page.evaluate(async i=>{
        const canvas=document.createElement('canvas');
        canvas.width=420*5;canvas.height=468*5;
        const ctx=canvas.getContext('2d');
        for(let n=0;n<25;n++){
          const t=n<8?n*8050:n*95;
          const p={lift:0,contact:0,miss:false,w:0,pressed:false,holding:false,stretch:0,action:'up',age:1000};
          if(n>=9&&n<=12){p.lift=Math.sin((n-8)*Math.PI/4);p.contact=ease((n-10)/2)}
          if(n>=13&&n<=18){p.age=(n-13)*80;p.w=bounce(p.age);p.pressed=p.age<145}
          if(n===19)p.miss=true;
          if(n>=20){p.holding=true;p.stretch=(n-20)/4}
          const body=n<8?backdrop(i,t):[null,office,rice,gym,factory][i](p,t);
          const svg='<svg xmlns="http://www.w3.org/2000/svg" width="420" height="468" stroke="#4b2928" stroke-width="4" fill="#4b2928" stroke-linejoin="round" stroke-linecap="round">'+body+'</svg>';
          const image=new Image();
          image.src='data:image/svg+xml;charset=utf-8,'+encodeURIComponent(svg);
          await image.decode();
          ctx.drawImage(image,n%5*420,Math.floor(n/5)*468);
        }
        return canvas.toDataURL().split(',')[1];
      },i);
      write('art/show'+i+'.png',Buffer.from(png,'base64'));
    }
  }finally{await browser.close()}
})();
