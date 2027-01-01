// 기획서 옆에 소리와 그림을 모두 담은 오프라인 체험판을 만든다.
const {readFileSync,writeFileSync}=require('node:fs');
const {join}=require('node:path');
const root=join(__dirname,'..');
const read=file=>readFileSync(join(root,file),'utf8');
const page=read('index.html')
  .replace(/src="((?:assets\/(?:kitchen\/\w+|audience|stickers|endings)|godot\/art\/tv\/telebeat)\.png)"/g,(_,file)=>
    'src="data:image/png;base64,'+readFileSync(join(root,file)).toString('base64')+'"')
  .replace('<link rel="stylesheet" href="style.css">',()=>'<style>\n'+read('style.css')+'</style>')
  .replace(/<script src="(src\/\w+\.js)"><\/script>/g,(_,file)=>'<script>\n'+read(file)+'</script>');
writeFileSync(join(root,'docs/hanip/hanip-play.html'),page);
