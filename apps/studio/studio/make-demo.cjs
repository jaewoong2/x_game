const fs=require('fs'),vm=require('vm'),p=JSON.parse(fs.readFileSync('studio/seed.json','utf8'));
global.window={};
require('./map.js');require('./ai.js');
fs.mkdirSync('examples',{recursive:true});
fs.writeFileSync('examples/case01-flow.svg',window.FlowMap.diagram(p));
let cfg={type:'all',id:'',private:false,rev:1,task:'주변 인물 한 명과 공개 글, 그 글에서 확인 가능한 단서 한 개를 묶어 추가해 줘. 기존 결말은 건드리지 마.'};
fs.writeFileSync('examples/AI-request.txt',window.AuthorAI.prompt(p,cfg));
fs.writeFileSync('examples/AI-proposal.json',window.AuthorAI.example(p,cfg));
fs.writeFileSync('examples/AI-blocked.json',JSON.stringify({format:'deadfeed-edit-1',case_id:p.id,rev:1,changes:[{type:'choices',id:'s15_retry_frame',op:'remove'}]},null,2));
