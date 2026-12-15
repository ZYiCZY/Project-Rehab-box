import test from 'node:test';
import assert from 'node:assert/strict';
import {relay} from './relay.mjs';
test('summary access, restricted payload, deletion and Gemini isolation',async t=>{
  const write='x'.repeat(40),read='y'.repeat(40);
  const server=relay({WRITE_TOKEN:write,READ_TOKEN:read,APP_ORIGIN:'https://zyiczy.github.io',DB_PATH:':memory:',GEMINI_API_KEY:'mock'},async (_,opts)=>{
    assert.equal(opts.headers['x-goog-api-key'],'mock');
    return Response.json({candidates:[{content:{parts:[{text:'一起玩'}]}}]});
  });
  await new Promise(ok=>server.listen(0,'127.0.0.1',ok));
  t.after(()=>server.close());
  const call=(token,method,body,path='/weekly')=>fetch('http://127.0.0.1:'+server.address().port+path,{method,headers:{Authorization:'Bearer '+token},body:JSON.stringify(body)});
  const data={days:1,counts:[1,0,0,0,0,0,0]};
  assert.equal((await call('bad','GET')).status,401);
  assert.equal((await call(read,'PUT',data)).status,403);
  assert.equal((await call(write,'PUT',{...data,name:'no'})).status,400);
  assert.equal((await call(write,'PUT',data)).status,204);
  assert.deepEqual((await (await call(read,'GET')).json()).counts,data.counts);
  assert.equal((await (await call(write,'POST',data,'/report')).json()).text,'一起玩');
  assert.equal((await call(write,'POST',data,'/report')).status,429);
  assert.equal((await call(write,'DELETE')).status,204);
  assert.equal((await call(read,'GET')).status,404);
});
