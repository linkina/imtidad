const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();
async function shot(mode,size,out){const p=await b.newPage({viewport:{width:size,height:size},deviceScaleFactor:1});
await p.goto(`file://${__dirname}/icon.html?mode=${mode}&size=${size}`);await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(200);
await p.screenshot({path:out,omitBackground:true,clip:{x:0,y:0,width:size,height:size}});await p.close();}
const ROOT=require('path').resolve(__dirname,'../..');const R=ROOT+'/android/app/src/main/res/';
const d={mdpi:[48,108],hdpi:[72,162],xhdpi:[96,216],xxhdpi:[144,324],xxxhdpi:[192,432]};
for(const [k,[l,a]] of Object.entries(d)){
 await shot('square',l,`${R}mipmap-${k}/ic_launcher.png`);
 await shot('round',l,`${R}mipmap-${k}/ic_launcher_round.png`);
 await shot('fg',a,`${R}mipmap-${k}/ic_launcher_foreground.png`);
}
await shot('square',512,ROOT+'/docs/store/icone-512.png');
// Version web
await shot('full',192,ROOT+'/web/icons/Icon-192.png');
await shot('full',512,ROOT+'/web/icons/Icon-512.png');
await shot('square',192,ROOT+'/web/icons/Icon-maskable-192.png');
await shot('square',512,ROOT+'/web/icons/Icon-maskable-512.png');
await shot('full',64,ROOT+'/web/favicon.png');
// iPhone (carré plein, sans transparence : Apple arrondit les coins)
const I=ROOT+'/ios/Runner/Assets.xcassets/';
for(const [pt,scales] of [[20,[1,2,3]],[29,[1,2,3]],[40,[1,2,3]],[60,[2,3]],[76,[1,2]],[83.5,[2]],[1024,[1]]])
 for(const x of scales) await shot('square',pt*x,`${I}AppIcon.appiconset/Icon-App-${pt}x${pt}@${x}x.png`);
await b.close();})();
