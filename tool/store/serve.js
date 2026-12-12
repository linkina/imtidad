const http=require('http'),fs=require('fs'),path=require('path');
const root=path.resolve(__dirname,'../../build/web');
const types={'.html':'text/html','.js':'text/javascript','.mjs':'text/javascript','.wasm':'application/wasm','.json':'application/json','.png':'image/png','.ttf':'font/ttf','.otf':'font/otf','.css':'text/css'};
http.createServer((q,r)=>{let p=decodeURIComponent(q.url.split('?')[0]);let f=path.join(root,p);
 if(!fs.existsSync(f)||fs.statSync(f).isDirectory()){ if(fs.existsSync(path.join(f,'index.html'))) f=path.join(f,'index.html'); else f=path.join(root,'index.html');}
 r.writeHead(200,{'content-type':types[path.extname(f)]||'application/octet-stream'});fs.createReadStream(f).pipe(r);}).listen(8770);
