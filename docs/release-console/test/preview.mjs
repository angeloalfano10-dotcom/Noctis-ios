// Isolated, loopback-only release rehearsal. No live credentials, bridge, hardware or disk storage.
import {createServer} from "node:http";
import {fleet} from "../src/fleet.js";
import {randomHex,seal,unseal,unhex} from "../src/crypto.js";
import {wallSeconds} from "../src/time.js";
const devices=["Studio","Bedroom","Workshop"].map(name=>({name,topic:name,key:randomHex(32),timezone:"UTC",build:randomHex(32)}));
const db=new Map();
const bridge={env:{RELEASE_TOKEN:"preview",NOCTIS_FLEET:JSON.stringify(devices)},store:{
  get:k=>structuredClone(db.get(k)),put:(k,v)=>Object.entries(typeof k==="string"?{[k]:v}:k).forEach(([n,r])=>db.set(n,structuredClone(r))),
  delete:k=>[k].flat().forEach(n=>db.delete(n))}};
const origin="http://127.0.0.1:4862";
function send(path,options){
  const u=new URL(path,origin);
  return fleet(bridge,new Request(u,options),u);
}
async function check(d,i){
  const nonce=randomHex(12),key=unhex(d.key);
  const ping={nonce,build:d.build,wall:wallSeconds("UTC"),valid:true,ready:i!==1||Date.now()%60000<20000};
  const res=await send("/fleet/check/"+d.topic,{method:"POST",body:await seal(key,JSON.stringify(ping),"fleet/check")});
  if(!res.ok)return;
  const offer=JSON.parse(await unseal(key,await res.text(),"fleet/reply/"+nonce));
  if(!offer.url)return;
  const image=await send(new URL(offer.url).pathname);
  if(image.ok && (await image.arrayBuffer()).byteLength===offer.size)d.build=db.get("fleet:release").build;
}
await Promise.all(devices.map(check));
setInterval(()=>devices.forEach(check),12000);
createServer(async(req,res)=>{
  try {
    if(req.headers.host!=="127.0.0.1:4862" || req.headers.origin && req.headers.origin!==origin) {res.writeHead(403).end();return}
    const chunks=[];let length=0;
    for await(const chunk of req){length+=chunk.length;if(length>0x3f0000){res.writeHead(413).end();return}chunks.push(chunk)}
    const url=new URL(req.url,origin);
    const reply=await send(url.pathname==="/" ? "/releases" : url.pathname,{method:req.method,headers:req.headers,body:length?Buffer.concat(chunks):undefined});
    res.writeHead(reply.status,Object.fromEntries(reply.headers));
    if((reply.headers.get("content-type")||"").startsWith("text/html"))
      res.end((await reply.text()).replace("OS releases","Local rehearsal · Simulated devices").replace("Release token","Use preview as the token"));
    else res.end(Buffer.from(await reply.arrayBuffer()));
  }catch{res.writeHead(400).end()}
}).listen(4862,"127.0.0.1",()=>console.log(origin+"/releases"));
