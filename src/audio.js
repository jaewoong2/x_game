// 배경음악과 시범을 같은 시계에 예약하고 성공 효과음은 손이 닿았을 때 낸다.
class BroadcastAudio {
  enabled=true;
  async prepare(){
    if(this.ctx)return this.ctx.resume();
    const ctx=new AudioContext();
    this.ctx=ctx;
    this.volume=ctx.createGain();
    this.volume.connect(ctx.destination);
    this.mute(!this.enabled);
    const resume=ctx.resume();
    const bytes=Uint8Array.from(atob(musicData),c=>c.charCodeAt(0));
    this.track=await ctx.decodeAudioData(bytes.buffer);
    const cheerBytes=Uint8Array.from(atob(cheerData),c=>c.charCodeAt(0));
    this.crowd=await ctx.decodeAudioData(cheerBytes.buffer).catch(()=>null);
    await resume;
  }
  mute(value){
    this.enabled=!value;
    if(this.ctx)this.volume.gain.value=value?0:0.65;
  }
  stop(){
    if(this.bus){
      this.bus.disconnect();
      for(const s of this.sources)s.stop();
      this.bus=null;
    }
  }
  cue(kind,when=this.ctx.currentTime){
    const ctx=this.ctx;
    const tick=kind==='tick';
    const o=ctx.createOscillator(),g=ctx.createGain();
    const freq= tick?940:kind==='up'?420:[760,350,400,990,220][this.channel];
    const len=tick ? .026 : .113;
    o.type=tick||this.channel===4?'triangle':'sine';
    o.frequency.setValueAtTime(freq,when);
    o.frequency.exponentialRampToValueAtTime(freq*(kind==='up'?2.6:.37),when+len);
    g.gain.setValueAtTime(.0001,when);
    g.gain.linearRampToValueAtTime(tick ? .08 : .43,when+.003);
    g.gain.exponentialRampToValueAtTime(.0001,when+len);
    o.connect(g).connect(this.bus);o.start(when);o.stop(when+len);
    this.sources.push(o);
  }
  cheer(when=this.ctx.currentTime){
    if(!this.crowd||!this.bus)return;
    const source=this.ctx.createBufferSource();
    source.buffer=this.crowd;
    source.connect(this.bus);
    source.start(when);
    this.sources.push(source);
  }
  start(channel,round,from){
    this.stop();
    this.channel=channel;
    const countIn=from>0&&from<58000?2000:0;
    const ctx=this.ctx;
    if(!ctx||ctx.state!=='running'||!this.track){
      this.wall=performance.now()-from+countIn+100;
      return;
    }
    this.sources=[];
    this.bus=ctx.createGain();this.bus.connect(this.volume);
    const start=ctx.currentTime+.12+countIn/1000;
    this.origin=start-from/1000;
    const music=ctx.createBufferSource(),gain=ctx.createGain();
    music.buffer=this.track;music.loop=true;
    music.loopStart=channel*8;music.loopEnd=Math.min(this.track.duration,channel*8+8);
    const level=[.63,.62,1,.8,.72][channel];
    gain.gain.setValueAtTime(0,start);
    gain.gain.linearRampToValueAtTime(level,start+.015);
    gain.gain.setValueAtTime(level,Math.max(start+.015,this.origin+59.45));
    gain.gain.linearRampToValueAtTime(0,Math.max(start+.02,this.origin+60));
    music.connect(gain).connect(this.bus);
    music.start(start,channel*8+(from%8000)/1000);
    music.stop(this.origin+60);this.sources.push(music);
    for(let t=from-countIn;t<58000;t+=500)this.cue('tick',this.origin+t/1000);
    if(!round.watch)return;
    for(const [i,n] of round.notes.entries()){
      if(n.at<from)continue;
      const when=this.origin+n.at/1000;
      this.cue(n.kind,when);
      if((i+1)%10===0)this.cheer(when);
    }
  }
  time(timestamp=performance.now()){
    if(!this.bus)return timestamp-this.wall;
    return (this.ctx.currentTime-this.origin)*1000-(performance.now()-timestamp);
  }
}
