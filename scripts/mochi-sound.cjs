// 떡메치기 시범과 두 효과음의 타이밍을 맞춘다. 원본 배경음은 프로젝트에 포함된 3번 방송의 8초 구간이다.
const fs = require('node:fs');
const {execFileSync} = require('node:child_process');
process.chdir(require('node:path').resolve(__dirname, '..'));
const rate = 44100;
const pcm = ['-f', 'f32le', '-ar', String(rate), '-ac', '1'];
const decode = data => {
  const out = execFileSync('ffmpeg', ['-loglevel','error','-i','pipe:0',...pcm,'pipe:1'],
    {input:data, maxBuffer:20*1024*1024});
  return new Float32Array(out.buffer, out.byteOffset, out.length/4);
};
function save(path, input, options=[]) {
  execFileSync('ffmpeg', ['-loglevel','error','-y',...pcm,'-i','pipe:0',...options,path], {input});
}
const bg = decode(Buffer.from(fs.readFileSync('src/music.js','utf8').match(/musicData="([^"]+)"/)[1],'base64'));
const pop = decode(fs.readFileSync('godot/sound/400.wav'));
const song = new Float32Array(60*rate);
for(let i=0; i<song.length; i++) {
  song[i] = bg[16*rate+i%(8*rate)] * Math.min(1, (song.length-i)/(.55*rate));
}
// 묵직한 저음, 짧은 목재 울림, 닿는 순간의 마찰음. 같은 입력은 매번 같은 소리를 낸다.
const hit = new Float32Array(Math.round(.17*rate));
let seed = 21;
for(let i=0; i<hit.length; i++) {
  const t = i/rate;
  seed = (seed*16807)%2147483647;
  const body = Math.sin(2*Math.PI*(105*t+1.75*(1-Math.exp(-85*t)))) * .45*Math.exp(-30*t);
  const wood = (.23*Math.sin(2*Math.PI*361*t)+.10*Math.sin(2*Math.PI*827*t))*Math.exp(-88*t);
  const knock = (2*seed/2147483647-1)*.15*Math.exp(-170*t);
  hit[i] = (body+wood+knock)*Math.min(1,t/.0015,(hit.length-i)/300);
}
const tick = new Float32Array(Math.ceil(.026*rate));
let phase = 0;
for(let i=0; i<tick.length; i++) {
  const t = i/rate;
  phase += 2*Math.PI*940*Math.pow(.37,t/.026)/rate;
  tick[i] = Math.sin(phase)*.08*Math.min(1,t/.003)*Math.exp(-8*t/.026);
}
const add = (time, fx) => {
  for(let i=0; i<fx.length; i++) song[time*rate+i] += fx[i];
};
for(let sec=0; sec<58; sec+=.5) add(sec,tick);
const groups = JSON.parse(fs.readFileSync('godot/game/shows.json','utf8'))[2].patterns.split(' ');
if(groups.length!==14) throw Error('떡메치기 구간 개수 오류');
let strikes = 0, releases = 0;
groups.forEach((group,index)=>{
  if(!/^(?:[0-6]|\([0-6]{2}\))+$/.test(group)) throw Error(group);
  for(let j=0;j<group.length;j++) {
    if('()'.includes(group[j])) continue;
    const up = group[j+1]===')';
    add(2+index*4+Number(group[j])*.25, up ? pop : hit);
    if(up) releases++; else strikes++;
  }
});
const peak = song.reduce((a,b)=>Math.max(a, Math.abs(b)),0);
if(!(peak<1)) throw Error('시범 음량 확인 '+peak);
save('godot/sound/mallet.wav',hit);
save('godot/sound/show2.mp3',song,['-b:a','96k']);
console.log({strikes,releases,peak});
