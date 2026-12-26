const {chromium}=require(process.env.APPDATA+'/npm/node_modules/playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:+(process.argv[4]||1080),height:+(process.argv[5]||1920)}});
await p.goto('file:///'+process.argv[2].split(String.fromCharCode(92)).join('/'));await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(800);
await p.screenshot({path:process.argv[3]});await b.close()})();
