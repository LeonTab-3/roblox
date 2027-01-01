const {chromium}=require('playwright');
const G=(id,a,b)=>`<linearGradient id="${id}" x1="0" y1="0" x2="0.3" y2="1"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`;
const defs=`<defs>${G('gold','#ffe97a','#f09a12')}${G('steel','#eef4ff','#8796b8')}${G('red','#ff7a7a','#c91f3c')}${G('green','#a6f76a','#2f9e3a')}${G('blue','#8fdcff','#2272e0')}${G('wood','#d99a55','#8a5326')}${G('dark','#5b6788','#242a44')}${G('purple','#d6a4ff','#7a35d8')}${G('white','#ffffff','#c9cfe0')}${G('orange','#ffc46b','#e8601c')}</defs>`;
const p=(d,f,w=4)=>`<path d="${d}" fill="url(#${f})" stroke="#15122a" stroke-width="${w}" stroke-linejoin="round" stroke-linecap="round"/>`;
const l=(d,c='#fff',w=3,o=.7)=>`<path d="${d}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" opacity="${o}"/>`;
const c=(x,y,r,f,w=4)=>`<circle cx="${x}" cy="${y}" r="${r}" fill="url(#${f})" stroke="#15122a" stroke-width="${w}"/>`;
const dogtag=(x,y,rot,f)=>`<g transform="translate(${x} ${y}) rotate(${rot})">${p('M-14 -20 h28 a7 7 0 0 1 7 7 v28 a7 7 0 0 1 -7 7 h-28 a7 7 0 0 1 -7 -7 v-28 a7 7 0 0 1 7 -7 z',f)}${c(0,-12,4,'dark',3)}${l('M-11 1 H11 M-11 9 H6','#15122a',3.5,.65)}${l('M-15 -12 v24','#fff',3)}</g>`;
const bullet=(x,y,s=1)=>`<g transform="translate(${x} ${y}) scale(${s})">${p('M-7 4 C-7 -14 -2 -22 0 -24 C2 -22 7 -14 7 4 z','orange')}${p('M-8 4 h16 v20 h-16 z','gold')}${l('M-3 8 v12')}</g>`;
const I={
 p_tag:l('M20 6 C36 -2 52 8 44 22','#8796b8',4,1)+dogtag(32,38,-12,'steel'),
 p_tags:dogtag(20,36,-26,'steel')+dogtag(44,36,24,'steel')+dogtag(32,38,0,'gold'),
 p_chest:p('M8 30 C8 12 56 12 56 30 z','wood')+dogtag(32,22,8,'gold').replace('translate(32 22)','translate(32 22) scale(.55)')+p('M8 30 h48 v26 h-48 z','wood')+p('M8 36 h48 v6 h-48 z','gold',3)+p('M26 33 h12 v14 h-12 z','gold',3)+l('M13 24 q8 -8 20 -8'),
 p_cash:p('M6 20 h46 v26 h-46 z','green')+p('M12 28 h46 v26 h-46 z','green')+c(35,41,8,'white',3)+l('M35 36 v10 M38 38 q-6 -3 -6 1 t6 3 t-6 2','#2f9e3a',2.5,1)+l('M17 33 h8','#fff',3),
 p_heart:p('M32 56 C6 40 4 24 12 15 C20 7 29 11 32 18 C35 11 44 7 52 15 C60 24 58 40 32 56 z','red')+l('M14 24 q2 -9 10 -9','#fff',4),
 p_shield:p('M32 6 L55 15 V31 C55 45 45 53 32 59 C19 53 9 45 9 31 V15 z','blue')+p('M32 16 L45 21 V31 C45 39 40 45 32 49 C24 45 19 39 19 31 V21 z','steel',3)+l('M15 20 v12'),
 p_ammo:bullet(17,32,.95)+bullet(47,32,.95)+bullet(32,28,1.1)+p('M6 38 h52 v20 h-52 z','green')+p('M6 38 h52 v6 h-52 z','dark',3)+l('M14 51 h18','#fff',3),
 p_turret:p('M30 36 L14 58 M34 36 L50 58 M32 36 V58','dark',5)+p('M14 20 h30 a8 8 0 0 1 8 8 v8 h-38 z','green')+p('M2 22 h14 v6 h-14 z','steel',3)+p('M2 31 h14 v5 h-14 z','steel',3)+c(42,27,4,'red',3)+p('M24 10 h16 v10 h-16 z','dark',3),
 p_mine:p('M6 48 C6 30 58 30 58 48 C58 60 6 60 6 48 z','dark')+p('M16 38 C16 26 48 26 48 38 C48 46 16 46 16 38 z','steel')+c(32,30,8,'red')+l('M32 16 v-9 M17 20 l-6 -7 M47 20 l6 -7','#ffc424',4,1),
 p_wallet:p('M10 16 L44 7 L50 18','green')+p('M7 18 h46 a6 6 0 0 1 6 6 v28 a6 6 0 0 1 -6 6 h-46 z','wood')+p('M38 30 h21 v16 h-21 a8 8 0 0 1 0 -16 z','gold')+c(44,38,3,'dark',2)+l('M12 24 h20'),
 p_fit:p('M32 54 C10 40 8 26 15 19 C22 12 29 15 32 21 C35 15 42 12 49 19 C56 26 54 40 32 54 z','red')+p('M27 24 h10 v8 h8 v10 h-8 v8 h-10 v-8 h-8 v-10 h8 z','white',3),
 p_damage:bullet(24,34,1.25)+p('M46 6 L58 22 H51 V40 H41 V22 H34 z','green'),
 p_medic:p('M10 20 h44 a4 4 0 0 1 4 4 v28 a4 4 0 0 1 -4 4 h-44 a4 4 0 0 1 -4 -4 v-28 a4 4 0 0 1 4 -4 z','white')+p('M22 20 v-8 h20 v8','steel')+p('M27 27 h10 v8 h8 v10 h-8 v8 h-10 v-8 h-8 v-10 h8 z','red',3),
 p_gun:p('M4 22 h50 v11 h-18 l-3 6 h-8 l2 -6 h-9 l-4 17 h-10 l4 -18 h-4 z','dark')+p('M40 33 h9 v18 h-9 z','steel')+p('M52 20 h8 v8 h-8 z','steel',3)+l('M10 26 h38'),
 p_spray:p('M16 24 h28 a4 4 0 0 1 4 4 v28 a4 4 0 0 1 -4 4 h-28 a4 4 0 0 1 -4 -4 v-28 a4 4 0 0 1 4 -4 z','white')+p('M20 14 h20 v10 h-20 z','steel')+p('M26 6 h8 v8 h-8 z','white',3)+p('M12 34 h36 v14 h-36 z','white',3)+l('M19 29 v26','#fff',4,1)+c(50,8,3,'white',2)+c(57,15,3,'white',2)+c(53,23,2,'white',2),
 p_crown:p('M8 20 L20 34 L32 12 L44 34 L56 20 L50 52 H14 z','gold')+p('M14 46 h36 v8 h-36 z','gold',3)+c(32,38,5,'red',3)+c(8,18,4,'blue',3)+c(32,10,4,'blue',3)+c(56,18,4,'blue',3),
 p_check:c(32,32,26,'green')+l('M19 33 l9 10 l18 -20','#fff',8,1),
 p_skull:p('M32 6 C14 6 7 19 9 31 C10 39 16 41 17 46 L19 56 h26 l2 -10 C48 41 54 39 55 31 C57 19 50 6 32 6 z','white')+c(22,31,7,'dark',3)+c(42,31,7,'dark',3)+p('M32 38 l-4 7 h8 z','dark',2)+l('M26 49 v7 M32 49 v7 M38 49 v7','#15122a',3,1),
 p_frost:c(32,32,27,'blue')+l('M32 11 v42 M14 22 l36 20 M50 22 l-36 20 M26 13 l6 6 l6 -6 M26 51 l6 -6 l6 6','#fff',4.5,1),
 p_bomb:c(29,39,20,'dark')+p('M36 14 l12 10 l-7 8 l-12 -10 z','steel')+l('M45 18 q8 -12 13 -4','#d99a55',4,1)+p('M57 4 l3 7 l6 1 l-6 4 l1 7 l-6 -5 l-7 3 l4 -7 l-4 -6 l7 2 z','orange',2.5)+l('M17 34 q3 -10 12 -11','#fff',4),
};
(async()=>{const b=await chromium.launch(),pg=await b.newPage({viewport:{width:256,height:256}});
let all='';
for(const[n,body]of Object.entries(I)){const svg=`<svg width="256" height="256" viewBox="-4 -4 72 72">${defs}${body}</svg>`;await pg.setContent(`<style>body{margin:0}</style>${svg}`);await pg.screenshot({path:__dirname+'/'+n+'.png',omitBackground:true});all+=`<img src="data:image/png;base64,${require('fs').readFileSync(__dirname+'/'+n+'.png').toString('base64')}" width="150">`}
await pg.setViewportSize({width:1050,height:450});await pg.setContent(`<body style="margin:0;background:#4a5a96;display:flex;flex-wrap:wrap">${all}</body>`);await pg.screenshot({path:__dirname+'/sheet.png'});
await b.close()})();
