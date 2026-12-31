const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage();await p.goto('file://'+__dirname+'/art.html');
for(const [n,w,h,t] of [['icon',512,512,false],['thumb',1920,1080,true]]){
 await p.setViewportSize({width:w,height:h});await p.evaluate(async([w,h,t])=>{await document.fonts.load('40px L');draw(w,h,t)},[w,h,t]);
 await p.locator('#c').screenshot({path:__dirname+'/'+n+'.png'});}
await b.close()})();
