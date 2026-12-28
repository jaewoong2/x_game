(function () {
  'use strict';
  const W=150,H=56,DX=190,DY=96;
  const esc=x=>String(x??'').replace(/[&<>"']/g,s=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[s]));
  const pairKey=(a,b)=>a<b?a+'|'+b:b+'|'+a;
  let teardown=()=>{}, serial=0;
  const paths={
    search:'M21 21l-5-5 M18 10a8 8 0 1 1-16 0 8 8 0 1 1 16 0',
    plus:'M5 12h14 M12 5v14',minus:'M5 12h14',close:'M6 6l12 12 M6 18L18 6',
    fit:'M8 4H4v4 M16 4h4v4 M20 16v4h-4 M8 20H4v-4 M9 9h6v6H9z',
    pen:'M4 20l5-1L21 7l-4-4L5 15z M14 6l4 4',
    move:'M4 12h16 M14 6l6 6-6 6',start:'M7 4h10 M12 5v15 M7 8h10v6H7',
    link:'M10 13a5 5 0 0 0 7 0l3-3a5 5 0 0 0-7-7l-2 2 M14 11a5 5 0 0 0-7 0l-3 3a5 5 0 0 0 7 7l2-2',
    eye:'M2 12q10-16 20 0-10 16-20 0z M15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0',
  };
  function icon(name){return '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="'+paths[name]+'"/></svg>'}
  function prepare(p){
    const list=p.scenes.map((s,index)=>({s,index,id:s.id,end:s.kind==='ending',out:[],into:[],items:[],rank:Infinity,ok:false}));
    const by=new Map(list.map(n=>[n.id,n]));
    const groups=new Map(), broken=[];
    for(const c of [...p.choices].sort((a,b)=>+a.order - +b.order)){
      const a=by.get(c.from),b=by.get(c.to);
      if(a)a.out.push(c);
      if(b)b.into.push(c);
      if(!a||!b){broken.push(c);continue}
      const key=c.from+'|'+c.to;
      if(!groups.has(key))groups.set(key,{a,b,links:[],idx:groups.size});
      groups.get(key).links.push(c)
    }
    for(const [k,t] of [['posts','게시글'],['dms','DM'],['clues','단서'],['missions','미션']]){
      for(const item of p[k]||[]){
        const n=by.get(item.scene);
        if(n)n.items.push({t,k,item,label:item.title||item.name||item.label||item.question||item.body||item.text||item.id})
      }
    }
    const walk=[], start=by.get(p.start);
    if(start){walk.push(start);start.rank=0}
    for(const u of walk)if(!u.end){
      for(const c of u.out){const v=by.get(c.to); if(v&&v.rank===Infinity){v.rank=u.rank+1;walk.push(v)}}
    }
    const endq=list.filter(n=>n.end);
    endq.forEach(n=>n.ok=true);
    for(const v of endq)for(const c of v.into){
      const u=by.get(c.from);if(u&&!u.ok){u.ok=true;endq.push(u)}
    }
    const edges=[...groups.values()];
    for(const e of edges){
      e.replay=e.a.end;
      e.back=e.replay || e.links.some(c=>['revise','exit_side'].includes(c.action))||e.a===e.b||e.a.rank>e.b.rank;
      e.aux=e.links.some(c=>c.module&&c.module!=='core');
      e.weight=e.replay?0:e.links[0].action==='exit_side'?0.18:e.back ? .6 : 1;
    }
    for(const n of list){
      n.issue=!isFinite(n.rank)?'미도달':!n.ok?'진행 막힘':n.out.some(c=>!by.has(c.to))?'연결 누락':'';
      n.tag=n.issue||(n.id===p.start?'시작':n.end?'결말':n.s.module&&n.s.module!=='core'?'선택':n.out.length>1?'분기':'장면');
      n.style=n.issue?'warn':n.end?'end':n.id===p.start?'start':n.tag==='선택'?'aux':'base';
      n.no=String(n.index+1).padStart(2,'0');
      n.title=n.s.title||'제목 없는 장면';
      n.key=[n.title,n.id,n.no,...n.out.map(c=>c.label),...n.items.map(i=>i.label)].join(' ').toLowerCase()
    }
    return {list,by,edges,broken,start};
  }
  // A compact grid keeps long narratives visible. Local swaps shorten joins without changing the story.
  function layout(g,ratio){
    const {list,edges}=g,n=list.length;
    let cols=1,score=0;
    for(let c=1;c<=Math.min(n,Math.ceil(Math.sqrt(n*3))+1);c++){
      const rows=Math.ceil(n/c),factor=Math.min(ratio/(c*DX),1/(rows*DY))*(.83+.17*n/(c*rows));
      if(factor>score){score=factor;cols=c}
    }
    const rows=Math.ceil(n/cols),cells=Array.from({length:cols*rows},(_,i)=>{
      const r=Math.floor(i/cols);
      return {col:r%2?cols-1-i%cols:i%cols,row:r,order:i}
    });
    const ordered=[...list].sort((a,b)=>(a===g.start?-1:b===g.start?1:0)||(!isFinite(a.rank)-!isFinite(b.rank))||a.index-b.index);
    const sites=cells.map((u,i)=>ordered[i]||null);
    sites.forEach((u,i)=>{if(u){u.cell=cells[i];u.preferred=i;u.neighbors=[]}});
    for(const e of edges){e.a.neighbors.push(e);e.b.neighbors.push(e)}
    const cost=(u,c)=>{
      if(!u)return 0;
      let sum=Math.abs(u.preferred-c.order)*.095;
      for(const e of u.neighbors) {
        const v=e.a===u?e.b:e.a;
        if(v===u)continue;
        const x=Math.abs(c.col-v.cell.col),y=Math.abs(c.row-v.cell.row);
        sum+=e.weight*((x+y)+(x&&y ? .45 : 0)+(x+y>1 ? .82 : 0));
      }return sum;
    };
    if(n<350)for(let pass=0;pass<7;pass++){
      let gain=0;
      for(let i=g.start?1:0;i<sites.length;i++){
        for(let j=i+1;j<sites.length;j++){
          const u=sites[i],v=sites[j],a=cells[i],b=cells[j];
          if(!u&&!v)continue;
          const before=cost(u,a)+cost(v,b);
          if(u)u.cell=b;if(v)v.cell=a;
          if(before-cost(u,b)-cost(v,a)>.001){sites[i]=v;sites[j]=u;gain++}
          else{if(u)u.cell=a;if(v)v.cell=b}
        }
      }
      if(!gain)break
    }
    for(const u of list){
      u.x=(u.cell.col+.5)*DX+8;u.y=(u.cell.row+.5)*DY+8
    }
    const width=cols*DX+16,height=rows*DY+16;
    // Route in gutters only. A channel tracks previous use so independent arrows keep separate lanes.
    const traffic=new Map(),lanes=new Map();
    const xn=cols*2+1,yn=rows*2+1;
    const index=u=>(u.cell.row*2+1)*xn+u.cell.col*2+1;
    const point=i=>[i%xn*DX/2+8, Math.floor(i/xn)*DY/2+8];
    function route(e){
      const a=index(e.a),b=index(e.b);
      if(a===b)return [a,a+1,a+1-xn,a-xn,b];
      const todo=[{i:a,cost:0,hops:[a],dir:0}],seen=new Set();
      while(todo.length){
        let win=0;for(let j=1;j<todo.length;j++)if(todo[j].cost<todo[win].cost)win=j;
        const {i,cost,hops,dir}=todo.splice(win,1)[0];
        if(i===b)return hops;
        if(seen.has(i))continue;
        seen.add(i);
        for(const d of [1,xn,-1,-xn]){
          const k=i+d,x=k%xn,y=Math.floor(k/xn);
          if(k<0||k>=xn*yn||seen.has(k)||(Math.abs(d)===1&&y!==Math.floor(i/xn))||(k!==b&&x%2&&y%2))continue;
          const busy=traffic.get(pairKey(i,k))||0;
          todo.push({i:k,dir:d,hops:hops.concat(k),cost:cost+(Math.abs(d)===1?1.35:1)+(dir&&dir!==d?2.3:0)+busy*1.6})
        }
      }
      return [a,b]
    }
    const byLength=[...edges].sort((a,b)=>Number(a.back)-Number(b.back)||Math.abs(a.a.index-a.b.index)-Math.abs(b.a.index-b.b.index));
    for(const e of byLength){
      const q=route(e),occupied=new Set();
      for(let j=1;j<q.length;j++){
        const k=pairKey(q[j-1],q[j]);
        traffic.set(k,1+(traffic.get(k)||0));
        (lanes.get(k)||[]).forEach(l=>occupied.add(l))
      }
      const off=[0,-6,6,-12,12,-16,16].find(v=>!occupied.has(v))??0;
      for(let j=1;j<q.length;j++){
        const k=pairKey(q[j-1],q[j]);
        if(!lanes.has(k))lanes.set(k,[]);
        lanes.get(k).push(off)
      }
      const pts=q.filter((v,i)=>i===0||i===q.length-1||q[i+1]-v!==v-q[i-1]).map(i=>point(i).map(k=>k+off));
      const adjust=(a,b,target)=>{
        if(a[0]===b[0])a[1]=target.y+Math.sign(b[1]-a[1])*(H/2+1.6);
        else a[0]=target.x+Math.sign(b[0]-a[0])*(W/2+1.6);
      };
      adjust(pts[0],pts[1],e.a);adjust(pts.at(-1),pts.at(-2),e.b);
      const path=['M'+pts[0].join(',')];
      for(let j=1;j<pts.length-1;j++){
        const [x,y]=pts[j];
        const corner=([a,b])=>[x+Math.sign(a-x)*Math.min(7,Math.abs(a-x)*.48),y+Math.sign(b-y)*Math.min(7,Math.abs(b-y)*.48)];
        path.push('L'+corner(pts[j-1]).join(',')+' Q'+x+','+y+' '+corner(pts[j+1]).join(','))
      }
      e.path=path.join(' ')+' L'+pts.at(-1).join(',');
    }
    return {width,height}
  }
  function mount(el,p,opt={}){
    teardown();
    const g=prepare(p),{list,by,edges,broken}=g;
    const uid='fm'+(++serial);
    const button=(cmd,label,text,cls='')=>'<button type="button" class="fm-btn '+cls+'" data-cmd="'+cmd+'" title="'+esc(label)+'" aria-label="'+esc(label)+'">'+text+'</button>';
    const act=(id,label)=>button(id,label,icon(id));
    if(!list.length){
      el.innerHTML='<div class="fm-root fm-empty"><strong>표시할 장면이 없어요</strong>'+button('new','장면 만들기','첫 장면 만들기')+'</div>';
      const b=el.querySelector('button'),fresh=()=>opt.addScene?.();b.addEventListener('click',fresh);teardown=()=>{b.removeEventListener('click',fresh)};return
    }
    el.innerHTML='<div class="fm-root"><div class="fm-bar"><div class="fm-find">'+icon('search')+'<input type="search" placeholder="장면·선택지 찾기" aria-label="장면, 선택지, 미션 검색" autocomplete="off"><div class="fm-results" hidden></div></div><select class="fm-filter" aria-label="장면 강조"><option value="all">전체 흐름</option><option value="fork">갈림길</option><option value="end">결말</option><option value="issue">연결 문제</option><option value="mission">미션 포함</option></select><span class="fm-grow"></span><div class="fm-zoombar">'+act('minus','축소')+button('actual','실제 크기','100%','fm-scale')+act('plus','확대')+act('fit','전체 보기')+'</div></div>'+
      '<div class="fm-area"><div class="fm-view" tabindex="0" role="region" aria-label="장면 분기 지도. 방향키로 이동, 더하기와 빼기로 확대 축소, 숫자 0으로 전체 보기"><div class="fm-world"></div></div><aside class="fm-panel" hidden></aside><div class="fm-hint" hidden></div><div class="fm-edge-tip" hidden></div></div>'+
      '<div class="fm-legend"><span><i class="fm-pin fm-start"></i>시작</span><span><i class="fm-pin fm-end"></i>결말</span><span><i class="fm-pin fm-aux"></i>선택 경로</span><span><i class="fm-back"></i>복귀</span><label><input type="checkbox" class="fm-replay" checked>결말 이후</label><span class="fm-grow"></span><span class="fm-count"></span></div></div>';
    const root=el.firstElementChild, one=s=>root.querySelector(s), area=one('.fm-area'),view=one('.fm-view'),panel=one('.fm-panel'),stage=one('.fm-world'),input=one('input'),results=one('.fm-results'),filter=one('.fm-filter'),hint=one('.fm-hint'),tip=one('.fm-edge-tip'),replay=one('.fm-replay');
    const signal=new AbortController(), on=(node,type,handler,options={})=>node.addEventListener(type,handler,{signal:signal.signal,...options});
    const colors={line:'#8d97b3',side:'#299c8b',back:'#dd864d',hot:'#6353d4',faint:'#d8dbe4'};
    let size,selected=by.get(opt.selected)||null,connect=null,zoom=1,x=0,y=0,fitting=true,low=.1,tid=0;
    const linked=n=>n.items.filter(i=>i.k==='missions');
    function draw(){
      const w=view.clientWidth||900,h=view.clientHeight||570;
      size=layout(g,w/h);
      const markers=Object.entries(colors).map(([id,color])=>'<marker id="'+uid+id+'" markerWidth="7" markerHeight="7" refX="6.7" refY="3.5" orient="auto" markerUnits="userSpaceOnUse"><path d="M0 0L7 3.5L0 7z" fill="'+color+'"/></marker>').join('');
      stage.style.width=size.width+'px';stage.style.height=size.height+'px';
      stage.innerHTML='<svg class="fm-paths" aria-hidden="true" width="'+size.width+'" height="'+size.height+'" viewBox="0 0 '+size.width+' '+size.height+'"><defs>'+markers+'</defs>'+edges.map(e=>'<g class="fm-edge" data-edge="'+e.idx+'"><path class="fm-stroke" d="'+e.path+'"'+(e.back?' stroke-dasharray="5 4"':'')+'/><path class="fm-hit" d="'+e.path+'"/></g>').join('')+'</svg>'+
      list.map(n=>'<button type="button" data-node="'+n.index+'" class="fm-node fm-'+n.style+'" title="'+esc(n.no+' · '+n.title+'  /  '+n.tag+'  /  선택지 '+n.out.length)+'" style="left:'+(n.x-W/2)+'px;top:'+(n.y-H/2)+'px"><span class="fm-mini"><b>'+n.no+'</b><span>'+n.tag+'</span>'+(linked(n).length?'<em>미션</em>':'')+'<span class="fm-arrows">↗ '+n.out.length+'</span></span><strong>'+esc(n.title)+'</strong></button>').join('');
      list.forEach(n=>n.el=one('[data-node="'+n.index+'"]'));
      edges.forEach(e=>{e.el=one('[data-edge="'+e.idx+'"]');e.line=e.el.firstElementChild});
      paint()
    }
    function show(n){
      switch(filter.value){
        case 'fork':return n.out.length>1&&!n.end;
        case 'end':return n.end;
        case 'issue':return !!n.issue;
        case 'mission':return linked(n).length>0;
        default:return true;
      }
    }
    function paint(){
      const focus=connect||(!panel.hidden&&selected),near=new Set();
      for(const e of edges){
        const hidden=e.replay&&!replay.checked;
        const hot=focus&&(focus===e.a||focus===e.b);
        if(hot&&!hidden){near.add(e.a);near.add(e.b)}
        const color=hot?(e.back?'back':'hot'):focus?'faint':e.back?'back':e.aux?'side':'line';
        e.el.style.display=hidden?'none':'';
        e.line.setAttribute('stroke',colors[color]);e.line.setAttribute('stroke-width',hot?'2.6':'1.65');
        e.line.setAttribute('marker-end','url(#'+uid+color+')');
        if(hot)e.el.parentNode.appendChild(e.el)
      }
      for(const n of list){
        n.el.classList.toggle('fm-picked',n===selected);
        n.el.classList.toggle('fm-dim',!connect&&(focus?(!near.has(n)&&n!==focus):!show(n)));
        n.el.setAttribute('aria-pressed',String(n===selected))
      }
      const m=list.filter(n=>show(n)).length, issues=list.filter(n=>n.issue).length;
      one('.fm-count').textContent=(filter.value==='all'?'장면 '+list.length+' · 선택지 '+p.choices.length:'강조 '+m+' / '+list.length)+(issues?' · 문제 '+issues:'')+(broken.length?' · 누락 연결 '+broken.length:'');
    }
    function box(){
      const w=view.clientWidth||900,h=view.clientHeight||570;
      const docked=!panel.hidden, narrow=area.clientWidth<700;
      return {w:w-(docked&&!narrow?panel.offsetWidth+18:0),h:h-(docked&&narrow?panel.offsetHeight+16:0)}
    }
    function apply(){
      const {w,h}=box();
      x=Math.min(w-36,Math.max(36-size.width*zoom,x));y=Math.min(h-36,Math.max(36-size.height*zoom,y));
      stage.style.transform='translate('+x+'px,'+y+'px) scale('+zoom+')';
      one('.fm-scale').textContent=Math.round(zoom*100)+'%';
      view.style.backgroundPosition=x+'px '+y+'px';
      tip.hidden=true
    }
    function fit(){
      fitting=true;
      const {w,h}=box();
      zoom=Math.max(.005,Math.min(1.18,(w-12)/size.width,(h-12)/size.height));
      low=Math.min(.22,zoom);x=(w-zoom*size.width)/2;y=(h-zoom*size.height)/2;apply()
    }
    function center(n,minimum=0){
      fitting=false;
      const {w,h}=box();zoom=Math.max(zoom,minimum);
      x=w/2-n.x*zoom;y=h/2-n.y*zoom;apply()
    }
    function scale(v,ax=box().w/2,ay=box().h/2){
      fitting=false;
      const value=Math.max(low,Math.min(2.8,v));
      x=ax-(ax-x)*value/zoom;y=ay-(ay-y)*value/zoom;zoom=value;apply()
    }
    function target(id){const n=by.get(id);return n?n.no+' · '+n.title:'연결할 장면 없음'}
    function goto(id,label=''){
      const n=by.get(id);
      return n?'<button type="button" class="fm-jump" data-goto="'+n.index+'">'+esc(label||target(id))+icon('move')+'</button>':'<small class="fm-no">연결할 장면 없음</small>'
    }
    function item(c,out){
      const id=out?c.to:c.from;
      return '<div class="fm-option"><button type="button" data-edit="'+esc(c.id)+'" title="선택지 편집">'+esc(c.label||'선택지 문구 없음')+icon('pen')+'</button>'+goto(id,(out?'':'출발 ')+target(id))+'</div>'
    }
    function detail(n){
      panel.hidden=false;
      panel.innerHTML='<div class="fm-panel-top"><div><small>'+n.no+' · '+n.tag+'</small><h3>'+esc(n.title)+'</h3></div>'+act('close','상세 닫기')+'</div><div class="fm-pad">'+
      (n.issue?'<div class="fm-problem">'+(n.issue==='미도달'?'시작점에서 이 장면으로 가는 길이 없습니다.':n.issue==='진행 막힘'?'이곳에서 결말로 갈 수 없습니다.':'목적지가 없는 선택지를 고쳐 주세요.')+'</div>':'')+
      '<div class="fm-tools">'+button('edit','장면 편집',icon('pen')+'장면 편집')+button('add','선택지 추가',icon('plus')+'선택지','fm-primary')+'</div>'+
      (n.s.body?'<p class="fm-snippet">'+esc(String(n.s.body).slice(0,180))+'</p>':'')+
      '<div class="fm-heading">'+(n.end?'결말 이후':'나가는 선택지')+' <span>'+n.out.length+'</span></div>'+
      (n.out.map(c=>item(c,true)).join('')||'<small>'+(n.end?'이 장면에서 끝납니다.':'선택지를 연결해 주세요.')+'</small>')+
      '<div class="fm-tools">'+button('link','지도에서 도착 장면 지정',icon('link')+'지도에서 연결')+button('new','다음 장면 만들기','새 장면')+'</div>'+
      (n.items.length?'<div class="fm-heading">연결된 원고 <span>'+n.items.length+'</span></div>'+n.items.map((it,i)=>'<div class="fm-option"><button type="button" data-linked="'+i+'"><span class="fm-item-text"><small>'+it.t+'</small>'+esc(String(it.label).slice(0,76))+'</span>'+icon('pen')+'</button>'+
      (it.k==='missions'?['success','retry'].map((k,j)=>it.item[k]?goto(it.item[k],(j?'재시도 · ':'성공 · ')+target(it.item[k])):'').join(''):'')+'</div>').join(''):'')+
      (n.into.length?'<details class="fm-incoming"><summary>들어오는 선택지 '+n.into.length+'</summary>'+n.into.map(c=>item(c,false)).join('')+'</details>':'')+'</div>';
      panel.scrollTop=0;
      const pad=panel.querySelector('.fm-pad');if(pad)pad.scrollTop=0
    }
    function close(reset=false){
      connect=null;panel.hidden=true;hint.hidden=true;results.hidden=true;tip.hidden=true;
      selected=null;opt.select?.('');paint();if(reset)fit()
    }
    function pick(n){
      if(!n)return;
      results.hidden=true;input.value='';
      if(connect){const id=connect.id;hint.hidden=true;connect=null;paint();opt.addChoice?.(id,n.id);return}
      selected=n;opt.select?.(n.id);detail(n);paint();center(n,.92)
    }
    function search(){
      const q=input.value.toLowerCase().trim();
      const matches=list.filter(n=>q?n.key.includes(q):show(n));
      results.innerHTML=matches.map(n=>'<button type="button" data-goto="'+n.index+'"><span>'+esc(n.no+' · '+n.title)+'</span><small>'+n.tag+'</small></button>').join('')||'<small>일치하는 장면이 없어요.</small>';
      results.hidden=false;results.scrollTop=0
    }
    on(results,'mousedown',e=>e.preventDefault());
    on(input,'focus',search);on(input,'click',search);on(input,'input',search);
    on(input,'keydown',e=>{
      if(e.key==='Enter'||e.key==='ArrowDown'){
        e.preventDefault();const first=results.querySelector('button');
        if(first)e.key==='Enter'?first.click():first.focus()
      }
    });
    on(root,'focusout',e=>{if(e.relatedTarget&&!e.relatedTarget.closest?.('.fm-find'))results.hidden=true});
    on(root,'keydown',e=>{
      if(e.key==='Escape'){if(!results.hidden){results.hidden=true;input.blur()}else close(true)}
    });
    on(filter,'change',()=>{close(true);paint()});on(replay,'change',paint);
    on(root,'click',e=>{
      if(!e.target.closest('.fm-find'))results.hidden=true;
      const b=e.target.closest('button');
      if(!b)return;
      const a=b.dataset;
      if(a.node!=null||a.goto!=null){pick(list[+(a.node??a.goto)]);return}
      if(a.edit!=null){opt.editChoice?.(a.edit);return}
      if(a.linked!=null&&selected){
        const t=selected.items[+a.linked];
        if(opt.openLinked)opt.openLinked(t.k,t.item.id);
        else if(t.k==='missions')opt.editMission?.(t.item.id);
        return
      }
      switch(a.cmd){
        case 'minus':scale(zoom/1.24);break;
        case 'plus':scale(zoom*1.24);break;
        case 'actual':scale(1);break;
        case 'fit':if(connect)fit();else close(true);break;
        case 'close':close(true);break;
        case 'edit':opt.editScene?.(selected.id);break;
        case 'new':opt.addScene?.(selected?.id);break;
        case 'add':opt.addChoice?.(selected.id);break;
        case 'link':
          connect=selected;panel.hidden=true;hint.hidden=false;
          hint.innerHTML='<span>'+esc(connect.no)+'번에서 이어질 장면을 선택하세요.</span>'+button('cancel','연결 취소','취소');fit();paint();break;
        case 'cancel':close(true);break;
      }
    });
    on(view,'wheel',e=>{
      e.preventDefault();
      const r=view.getBoundingClientRect();scale(zoom*Math.exp(Math.max(-.32,Math.min(.32,-e.deltaY*.0026))),e.clientX-r.left,e.clientY-r.top)
    },{passive:false});
    on(view,'keydown',e=>{
      if(e.key==='+'||e.key==='=')scale(zoom*1.24);
      else if(e.key==='-')scale(zoom/1.24);
      else if(e.key==='0')close(true);
      else if(e.key.startsWith('Arrow')){
        fitting=false;
        x+=e.key==='ArrowLeft'?56:e.key==='ArrowRight'?-56:0;
        y+=e.key==='ArrowUp'?56:e.key==='ArrowDown'?-56:0;apply()
      }else return;
      e.preventDefault()
    });
    on(view,'focusin',e=>{const i=e.target.dataset.node;if(i!=null&&e.target.matches(':focus-visible'))center(list[+i],.9)});
    let drag=null,prevent=false;
    on(view,'pointerdown',e=>{
      if(e.button!==0||drag)return;prevent=false;
      drag={x:e.clientX,y:e.clientY,u:x,v:y,id:e.pointerId}
    });
    on(view,'pointermove',e=>{
      if(!drag||drag.id!==e.pointerId){
        const path=e.target.closest('[data-edge]');
        if(!path){tip.hidden=true;return}
        const edge=edges[+path.dataset.edge];tip.textContent=edge.links.map(c=>c.label).join('  /  ');
        tip.hidden=false;
        const r=area.getBoundingClientRect();
        tip.style.left=Math.max(2,Math.min(r.width-tip.offsetWidth-6,e.clientX-r.left+10))+'px';
        tip.style.top=Math.max(2,Math.min(r.height-tip.offsetHeight-6,e.clientY-r.top+10))+'px';
        return
      }
      const dx=e.clientX-drag.x,dy=e.clientY-drag.y;
      if(!prevent&&Math.hypot(dx,dy)<5)return;
      if(!prevent){view.setPointerCapture(e.pointerId);view.classList.add('fm-grab')}
      prevent=true;fitting=false;x=drag.u+dx;y=drag.v+dy;apply()
    });
    function finish(e){
      if(!drag||e.pointerId!==drag.id)return;drag=null;view.classList.remove('fm-grab');
      clearTimeout(tid);tid=setTimeout(()=>{prevent=false},300)
    }
    on(view,'pointerup',finish);on(view,'pointercancel',finish);on(view,'lostpointercapture',finish);
    on(view,'pointerleave',e=>{tip.hidden=true;if(!prevent)finish(e)});
    on(view,'click',e=>{
      if(prevent&&e.detail){e.preventDefault();e.stopPropagation();prevent=false;return}
      const b=e.target.closest('[data-edge]');
      if(b&&!connect){pick(edges[+b.dataset.edge].a);return}
      if(!e.target.closest('button')&&!b&&!connect&&!panel.hidden)close(true)
    },{capture:true});
    let prevWidth=0,prevHeight=0;
    function resize(){
      const width=view.clientWidth,height=view.clientHeight;
      if(width===prevWidth&&height===prevHeight&&size)return;
      prevWidth=width;prevHeight=height;
      root.classList.toggle('fm-small',width<700);
      draw();if(fitting||!selected||panel.hidden)fit();else center(selected,.92)
    }
    resize();
    if(selected)pick(selected);
    let ro;
    if(typeof ResizeObserver==='function'){ro=new ResizeObserver(resize);ro.observe(view)}
    else on(window,'resize',resize);
    teardown=()=>{signal.abort();ro?.disconnect();clearTimeout(tid);teardown=()=>{}}
  }

  function diagram(p){
    const g=prepare(p),{list,edges}=g;
    const xml=v=>esc(String(v).replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g,' '));
    if(!list.length)throw Error('표시할 장면이 없어요.');
    const box=layout(g,1.72),w=Math.max(980,box.width+76),h=box.height+206;
    let colors={go:'#76859d',opt:'#0f9185',back:'#d16f33',replay:'#9e82c9'};
    const trim=(s,n)=>s.length>n?s.slice(0,n-1)+'…':s;
    let out=`<svg xmlns="http://www.w3.org/2000/svg" role="img" aria-label="${xml(p.title)} 분기 흐름도" viewBox="0 0 ${w} ${h}" width="${w*1.5}" height="${h*1.5}" font-family="Noto Sans CJK KR, Apple SD Gothic Neo, Malgun Gothic, sans-serif"><defs>`;
    for(let [k,v] of Object.entries(colors))out+=`<marker id="arrow_${k}" markerWidth="8" markerHeight="8" refX="7.5" refY="4" markerUnits="userSpaceOnUse" orient="auto"><path d="M0,0 L8,4 L0,8 Z" fill="${v}"/></marker>`;
    out+=`</defs><rect width="100%" height="100%" fill="#f7f8fc"/><rect width="100%" height="91" fill="white"/>
    <text x="40" y="33" font-weight="700" font-size="13" fill="#5a49d7" letter-spacing="1">DEADFEED  /  STUDIO</text><text x="40" y="68" font-weight="700" font-size="24" fill="#202637">${xml(trim(p.title,22))}  ·  전체 흐름도</text>
    <text x="${w-40}" y="65" text-anchor="end" font-size="14" fill="#475066">장면 ${list.length}개   /   선택지 ${p.choices.length}개   /   결말 ${list.filter(o=>o.end).length}개</text>
    <g transform="translate(${(w-box.width)/2},115)">`;
    for(let e of edges){
      let c=e.replay?'replay':e.back?'back':e.aux?'opt':'go';
      out+=`<path d="${e.path}" fill="none" stroke="${colors[c]}" stroke-width="1.7" marker-end="url(#arrow_${c})" ${e.back?'stroke-dasharray="5,4"':''}><title>${xml(e.links.map(x=>x.label).join(' / '))}</title></path>`
    }
    const tones={base:['#fff','#cad0df','#5144c7','#252a3b'],start:['#5b4bd9','#5b4bd9','#e8e6ff','#fff'],end:['#ddf8ee','#79cbb3','#077767','#14564f'],aux:['#e8f9fa','#8ecace','#10787e','#194f5c'],warn:['#fff2e9','#e89457','#be4a27','#7a311f']};
    for(let n of list){
      const [bg,border,accent,ink]=tones[n.style],mission=n.items.some(i=>i.k==='missions');
      out+=`<g transform="translate(${n.x-75},${n.y-28})"><title>${xml(n.title)}</title>
      <rect width="150" height="56" rx="9" fill="${bg}" stroke="${border}"/><text x="10" y="20" font-size="11" font-weight="700" fill="${accent}">${n.no}  ${n.tag}${mission?' · 미션':''}</text><text x="140" y="20" text-anchor="end" font-size="11" fill="${accent}">${n.out.length}개</text>
      <text x="10" y="42" font-size="${Math.min(13.5,128/Math.max(1,Array.from(trim(n.title,14)).reduce((s,c)=>s+(c===" "?.3:/[a-z0-9]/i.test(c)?.6:1),0))).toFixed(1)}" font-weight="700" fill="${ink}">${xml(trim(n.title,14))}</text></g>`
    }
    out+='</g>';
    let ix=0;for(let [k,title] of Object.entries({go:'일반 이동',opt:'선택 조사',back:'재시도·복귀',replay:'결말 후 이동'})){
      out+=`<g transform="translate(${40+ix*155},${h-40})"><path d="M0 0H29" stroke="${colors[k]}" stroke-width="2" marker-end="url(#arrow_${k})" ${ix>1?'stroke-dasharray="5,4"':''}/><text x="39" y="4" font-size="13" fill="#495164">${title}</text></g>`;ix++
    }
    return out+`<text x="${w-40}" y="${h-36}" text-anchor="end" font-size="12" fill="#5b667e">같은 출발·도착 장면의 선택지는 한 선으로 표시</text></svg>`
  }

  window.FlowMap={mount,diagram,destroy(){teardown()}}
})();
