// 웹 시안의 네 방송을 부품 SVG로 나눈다. 앱의 다른 그림, 음원, 박자표는 건드리지 않는다.
const fs=require('node:fs');
const path=require('node:path');
const vm=require('node:vm');
process.chdir(path.resolve(__dirname,'..'));
const {shows}=require('../src/rhythm.js');
const web=vm.createContext({shows});
vm.runInContext(fs.readFileSync('src/scenes.js','utf8'),web);
const make=code=>vm.runInContext(code,web);
const SCALE=3;
// 이름: [viewBox, 그림]. 좌표는 웹 시안의 값을 그대로 쓴다.
const parts={
  head:[[-82,-84,164,146],make('head(false)')],
  head_sleep:[[-82,-84,164,146],make('head(true)')],
  chair:[[108,250,204,134],make(`box(124,261,172,150,31,'#536296')+shape('M121 380 Q133 313 210 320 Q287 313 299 380Z','#fffdf0')+shape('M199 349h22l3 41h-28z','#fa7650')`)],
  desk:[[28,362,364,82],make(`oval(210,418,163,23,'#8e6c8a',0)+box(42,377,336,46,12,'#cf8861',4)+box(36,370,348,25,11,'#ffcc88',4)`)],
  mug:[[-28,-54,72,82],make(`box(14,-9,24,24,8,'#eefff4')+box(-21,-19,44,41,9,'#8ed8bb')+shape('M-9 -29q-9 -10 1 -19')`)],
  zzz:[[-18,-18,38,38],make(`shape('M-10 -10h22L-10 10h22','none','stroke-width="6"')`)],
  board:[[12,36,256,192],make(`box(21,45,236,138,6,'#579e94')+shape('M44 149v-75M44 149h177 M57 127l37 -32 26 21 33 -23 23 28 33 -38','none','stroke="#fff9e2"')+box(104,166,125,55,5,'#8a6051')`)],
  cabinet:[[96,158,141,70],make(`box(104,166,125,55,5,'#8a6051')+shape('M112 194h109 M156 180h20 M156 208h20')`)],
  tv:[[-60,-62,120,114],make(`box(-53,-32,106,77,11,'#cd6148')+box(-44,-23,67,57,9,'#b3e5d4')+shape('M-27 -8h34M-27 5h21 M-5 -33L-26 -53M-5 -33L15 -52')+oval(36,-8,6,6,'#ffdd6a')`)],
  plate:[[20,300,380,126],make(`oval(210,368,183,54,'#e3ab85',4)+oval(210,359,183,54,'#fff9de',4)`)],
  leaf:[[-8,-40,48,48],make(`shape('M0 0Q-8 -30 31 -33Q38 0 0 0Z','#68bd76')+shape('M-2 1l22 -23')`)],
  chevron:[[-30,-10,60,36],make(`shape('M-21 0L0 16L21 0','none','stroke="#b64256" stroke-width="9"')`)],
  hills:[[-100,0,640,240],make(`oval(210,80,72,72,'#ffbc82')+shape('M-90 199Q79 8 220 183Q340 14 521 155V230H-90Z','#99cfb1')`)],
  bunny:[[-56,-82,112,156],make(`oval(-18,-44,13,32,'#fffaf0',3)+oval(18,-44,13,32,'#fffaf0',3)+oval(0,25,31,43,'#ffacaa',3)+oval(0,0,43,34,'#fffaf0',3)+group(0,0,smile(),.61)+shape('M-25 29L-51 -4 M25 29L51 -4')`)],
  ice:[[62,364,296,72],make(`oval(210,405,141,25,'#508ebb')+oval(210,395,143,25,'#fffcf4',4)`)],
  feet:[[-68,62,136,32],make(`oval(-34,78,27,11,'#ffae35',4)+oval(34,78,27,11,'#ffae35',4)`)],
  penguin:[[-72,-86,166,172],make('penguin(false)')],
  penguin_clap:[[-72,-86,166,172],make('penguin(true)')],
  arm:[[-74,-24,82,46],make(`shape('M0 -11 Q-22 -24 -58 -10Q-76 3 -56 15Q-23 21 0 9Z','#305475')`)],
  mountains:[[-80,0,580,200],make(`shape('M-70 181L91 27L196 149L310 10L487 181Z','#a2cee5')+shape('M49 70L91 27L130 73L93 56L77 73Z M255 77L310 10L362 60L309 44L290 61Z','#fff')`)],
  conveyor:[[8,344,404,84],make(`box(14,350,392,71,23,'#729597',4)`)],
  wheel:[[-22,-22,44,44],make(`oval(0,0,18,18,'#f0eacb',3)+shape('M0 -9V9')`)],
  log:[[173,261,215,98],make(`box(179,267,203,86,27,'#2a4c46',4)+repeat(3,j=>shape('M'+(272+35*j)+' 283v48','none','stroke="#466d5e" stroke-width="7"'))`)],
  roll:[[-64,-64,128,128],make('roll()')],
  knife:[[-70,-10,222,68],make(`shape('M-64 0H58V52H-28Q-64 50 -64 0Z','#f5ffff')+shape('M-51 9h90M20 19L2 36M36 19L18 36','none','stroke="#99bfc9"')+box(58,-5,88,21,9,'#fd674a')+oval(129,6,4,4,'white')`)],
  machine:[[-60,-124,120,264],make(`box(-16,-120,32,200,7,'#829898')+box(-51,59,102,54,13,'#eb8d48')+shape('M-33 80h66M-33 91h66M-26 113l-18 29 22 12M26 113l18 29 -22 12')`)],
};
fs.mkdirSync('godot/art/parts',{recursive:true});
const boxes={};
for(const [name,[view,art]] of Object.entries(parts)){
  boxes[name]=view;
  fs.writeFileSync('godot/art/parts/'+name+'.svg',
    `<svg xmlns="http://www.w3.org/2000/svg" width="${view[2]*SCALE}" height="${view[3]*SCALE}" viewBox="${view.join(' ')}" stroke="#4b2928" stroke-width="4" fill="#4b2928" stroke-linejoin="round" stroke-linecap="round">${art}</svg>\n`);
}
fs.writeFileSync('godot/art/parts/parts.json',JSON.stringify(boxes)+'\n');
console.log(Object.keys(parts).length+'개 부품');
