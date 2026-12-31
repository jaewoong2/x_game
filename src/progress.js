// 시청률은 소수점 한 자리로 표시하고 보상도 같은 숫자로 판단한다.
const targets={next:50,sticker:70,ending:90};
function rewardsFor(ratings){
  const channels=ratings.map((rating,i)=>({
    open:i===0||ratings[i-1]>=targets.next,
    sticker:rating>=targets.sticker,
    ending:rating>=targets.ending
  }));
  const collected=channels.filter(c=>c.sticker).length;
  return {channels,collected,finale:collected===channels.length,series:channels.every(c=>c.open)};
}

class BroadcastRecords {
  constructor(storage){
    this.storage=storage;
    this.memory=new Map();
  }
  get(key){
    try{
      const value=Number(this.storage.getItem(key));
      if(Number.isFinite(value)&&value>0)this.memory.set(key,Math.max(this.memory.get(key)||0,value));
    }catch{} // 저장이 막혀도 이 창에서는 이어서 플레이할 수 있다.
    return this.memory.get(key)||0;
  }
  best(i,kind='score'){
    if(kind==='rating'){
      // 이전 40% 만점 기록을 그대로 두고 읽을 때만 단위를 바꾼다.
      const old=Math.min(40,this.get('hanip-rating-1-'+i));
      return Math.max(Math.round(old*25)/10,this.get('hanip-rating-2-'+i));
    }
    return this.get((kind==='combo'?'hanip-combo-1-':'hanip-1-')+i);
  }
  save(i,result){
    for(const [kind,key,value] of [
      ['score','hanip-1-',result.score],
      ['combo','hanip-combo-1-',result.maxCombo],
      ['rating','hanip-rating-2-',result.rating]
    ]){
      if(value<=this.best(i,kind))continue;
      this.memory.set(key+i,value);
      try{this.storage.setItem(key+i,String(value))}catch{}
    }
  }
}
if(typeof module!=='undefined')module.exports={BroadcastRecords,rewardsFor,targets};
