// One consented family per deployment. Bind to a trusted HTTPS reverse proxy.
import {createServer} from 'node:http';
import {DatabaseSync} from 'node:sqlite';
import {timingSafeEqual} from 'node:crypto';
import {pathToFileURL} from 'node:url';

export function relay(config, generate = fetch) {
  const {WRITE_TOKEN:write, READ_TOKEN:read, APP_ORIGIN:origin, GEMINI_API_KEY:key} = config;
  if (!origin || !/^https:\/\//.test(origin) || ![write,read].every(v=>v && /^[a-zA-Z0-9_-]{32,128}$/.test(v)) || read===write) throw Error('Configure APP_ORIGIN and two distinct random tokens');
  const db = new DatabaseSync(config.DB_PATH || 'weekly.sqlite');
  db.exec('CREATE TABLE IF NOT EXISTS summary(id INTEGER PRIMARY KEY, item TEXT)');
  const latest = db.prepare('SELECT item FROM summary WHERE id=1');
  const store = db.prepare('INSERT OR REPLACE INTO summary VALUES(1,?)');
  const matches = (a,b) => a.length === b.length && timingSafeEqual(Buffer.from(a),Buffer.from(b));
  let nextAI = 0;
  const server = createServer(async(req,res)=>{
    const send=(code,obj={})=>{
      res.writeHead(code,{'Content-Type':'application/json','Cache-Control':'no-store'});
      res.end(JSON.stringify(obj));
    };
    if(req.headers.origin && req.headers.origin!==origin) return send(403);
    res.setHeader('Access-Control-Allow-Origin',origin);
    res.setHeader('Access-Control-Allow-Headers','Authorization, Content-Type');
    res.setHeader('Access-Control-Allow-Methods','GET, PUT, POST, DELETE');
    if(req.method==='OPTIONS') return send(204);
    const auth=req.headers.authorization || '';
    const owner=matches(auth,'Bearer '+write);
    if(!owner && !matches(auth,'Bearer '+read)) return send(401);
    try{
      if(req.url==='/weekly' && req.method==='GET') {
        const row=latest.get();
        return row ? send(200,JSON.parse(row.item)) : send(404);
      }
      if(!owner) return send(403);
      if(req.url==='/weekly' && req.method==='DELETE'){
        db.exec('DELETE FROM summary');
        return send(204);
      }
      if(!(req.url==='/weekly' && req.method==='PUT') && !(req.url==='/report' && req.method==='POST')) return send(404);
      let raw='';
      for await(const chunk of req){raw+=chunk;if(raw.length>1024)return send(413);}
      const data=JSON.parse(raw);
      const {days,counts}=data;
      if(Object.keys(data).length!==2 || !Number.isInteger(days)||days<0||days>7||
         !Array.isArray(counts)||counts.length!==7||
         !counts.every(n=>Number.isInteger(n)&&n>=0&&n<=2000))return send(400);
      if(req.url==='/weekly'){
        store.run(JSON.stringify({days,counts,updated:new Date().toISOString()}));
        return send(204);
      }
      if(!key)return send(503);
      if(Date.now()<nextAI)return send(429);
      nextAI=Date.now()+30000;
      const prompt='以繁體中文寫 80 字內的家人週報，只描述參與，附一個陪伴建議。不推論健康與能力。近七天參與 '+days+' 天。數字、找食材、地鼠、泡茶、拼圖、呼吸、熱氣球次數依序為 '+counts.join('、');
      const r=await generate('https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent',{
        method:'POST',headers:{'Content-Type':'application/json','x-goog-api-key':key},
        signal:AbortSignal.timeout(12000),body:JSON.stringify({contents:[{parts:[{text:prompt}]}]})});
      if(!r.ok)return send(502);
      const text=(await r.json()).candidates?.[0]?.content?.parts?.[0]?.text;
      if(!text || text.length>160 || /診斷|治療|退化|病情|療效/.test(text))return send(502);
      return send(200,{text});
    }catch(e){return send(e instanceof SyntaxError?400:502);}
  });
  server.on('close',()=>db.close());
  return server;
}
if(process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href){
  process.umask(0o077);
  relay(process.env).listen(Number(process.env.PORT||8787),'127.0.0.1');
}
