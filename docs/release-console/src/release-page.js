export const consolePage = String.raw`<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>NOCTIS · Releases</title>
<style>
*{box-sizing:border-box}body{margin:0;color:#f5f6fb;background:#10131c;font:16px/1.5 system-ui,sans-serif;--muted:#b2b9cd;--line:#313748;--sun:#ffbf7e}
main,header{width:min(1080px,91vw);margin:auto}header,.row,.actions{display:flex;gap:14px;align-items:center;justify-content:space-between;flex-wrap:wrap}
header{height:86px;border-bottom:1px solid var(--line)}header strong{letter-spacing:.18em;font-size:15px;display:flex;align-items:center;gap:16px}
i{display:inline-block;width:11px;height:20px;border-radius:8px;background:currentColor;box-shadow:17px 0 currentColor;margin-right:18px}
h1,h2,p{margin:0}h1{font-size:clamp(34px,5vw,58px);letter-spacing:-.05em;line-height:1.04;font-weight:600}h2{font-size:21px;letter-spacing:-.03em}
p,small,time,label{color:var(--muted)}small,th{font:500 13px/1.5 ui-monospace,monospace;letter-spacing:.03em}
button,input,textarea{font:inherit;color:inherit;border:1px solid #444d61;background:#202635;border-radius:12px;padding:11px 16px}button{cursor:pointer;font-weight:600}
button:hover{border-color:var(--sun)}button:disabled{opacity:.5;cursor:default}button.primary{background:var(--sun);color:#281c13;border-color:transparent}
input:not([type=checkbox]),textarea{width:100%;margin:7px 0 16px;background:#111621}input[type=checkbox]{width:19px;height:19px;accent-color:var(--sun)}:focus-visible{outline:3px solid #fff;outline-offset:3px}
section{margin:32px 0}.sky{background:radial-gradient(ellipse at 87% 132%,#db895e 0%,#624046 23%,transparent 56%),linear-gradient(125deg,#1b2036,#272f55);padding:clamp(23px,4vw,48px);border-radius:26px;overflow:hidden;position:relative}
.sky small{color:#ffcca0}.sky h1{margin:12px 0}.sky p{color:#d8dced;max-width:52ch}.sky .row{margin-top:32px}.sky i{position:absolute;right:13%;top:20%;width:30px;height:50px;box-shadow:51px 0 currentColor,0 0 60px #fff3;transform:rotate(5deg)}
#login{max-width:475px;margin:9vh auto}#login h1{font-size:37px}#login p{margin-bottom:20px}
.actions{justify-content:flex-start}.table{overflow:auto}table{width:100%;border-collapse:collapse;white-space:nowrap}td,th{text-align:left;padding:17px 10px;border-bottom:1px solid var(--line)}th{color:var(--muted)}
td:first-child{width:36px}td small{display:block;color:var(--muted)}progress{accent-color:var(--sun);width:105px}dialog{border:1px solid var(--line);border-radius:24px;color:inherit;background:#191e2c;padding:28px;width:min(460px,92vw)}dialog::backdrop{background:#050811c9}
dialog p{margin:12px 0 20px}#notice{color:#ffcf9f;min-height:24px;overflow-wrap:anywhere}#build{display:block;margin-top:16px}#notes{white-space:pre-wrap;overflow-wrap:anywhere}
[hidden]{display:none!important}@media(max-width:720px){.sky i{display:none}.sky .row{margin-top:20px}header{height:72px}button{font-size:14px}.actions{gap:7px}td,th{padding:14px 6px}}
</style>
<header><strong><i></i>NOCTIS</strong><small>OS releases</small><button id="logout" hidden>Lock</button></header>
<main>
<section id="login" class="sky"><h1>Release console</h1><p>Manage updates for enrolled bedside devices.</p>
<form id="auth"><label>Release token<input id="token" type="password" autocomplete="off" required></label><button class="primary">Unlock console</button></form></section>
<div id="dash" hidden>
<section class="sky"><i></i><small id="status">NOCTIS OS</small><h1 id="version"></h1><p id="notes"></p><small id="build"></small>
<div class="row"><button id="upload" class="primary">Upload OS</button><div class="actions"><span id="totals"></span><button id="pause">Pause rollout</button></div></div></section>
<div class="row"><h2>Bedside devices</h2><button id="reload">Refresh</button></div>
<section class="table"><table><thead><tr><th><input type="checkbox" id="all" aria-label="Select eligible devices"></th><th>Device</th><th>Last contact</th><th>Installed build</th><th>Rollout</th></tr></thead><tbody id="devices"></tbody></table>
<p id="empty">The first device will appear here after enrollment.</p></section>
<div class="actions"><button id="queue" class="primary">Queue selected</button><button id="cancel">Cancel queued</button><button id="everyone">Queue all eligible</button></div>
<section><p>Devices wait during sleep, during snooze, within an hour of an alarm and while a night still needs to sync. A pause prevents new downloads. Installs already in progress finish normally.</p></section></div>
<p role="status" id="notice"></p>
<dialog id="modal"><form id="fileform"><h2>Stage a release</h2><p>Choose the 4B fleet app binary. Staging never starts an update.</p>
<label>Application image<input type="file" id="file" accept=".bin" required></label>
<label>What changed?<textarea id="changes" rows="3" maxlength="240" required></textarea></label>
<div class="row"><button type="button" id="back">Cancel</button><button class="primary" id="stage">Verify &amp; stage</button></div><p id="error" role="alert"></p></form></dialog>
</main>
<script>
const $=id=>document.getElementById(id), chosen=new Set();
let token="",state={},timer,busy=false;
async function api(path="",body,headers={}){
 const res=await fetch("/admin/releases"+path,{method:body?"POST":"GET",headers:{authorization:"Bearer "+token,...headers},body});
 const data=await res.json(); if(!res.ok)throw Error(data.error||"Request failed");return data;
}
function render(){
 const {devices,latest,paused}=state;
 $("version").textContent=latest?"OS "+latest.version:"Ready for your first build";
 $("status").textContent=paused?"ROLLOUT PAUSED":"NOCTIS OS   /   4B";
 $("notes").textContent=latest?.notes||"Stage a build, check its identity and choose who receives it.";
 $("build").textContent=latest?"Build "+latest.build.slice(0,12)+"   ·   "+(latest.size/1048576).toFixed(2)+" MB   ·   SHA-256 "+latest.hash.slice(0,12):"";
 $("totals").textContent=devices.filter(d=>d.state==="installed").length+" of "+devices.length+" installed";
 $("pause").disabled=!latest;$("pause").textContent=paused?"Resume rollout":"Pause rollout";
 $("devices").replaceChildren();$("empty").hidden=devices.length>0;
 for(const d of devices){
   const tr=$("devices").insertRow(), box=document.createElement("input");box.type="checkbox";box.setAttribute("aria-label",d.name);
   box.disabled=!latest||!d.build||d.build===latest.build||["downloading","verifying"].includes(d.state);
   if(box.disabled)chosen.delete(d.name);box.checked=chosen.has(d.name);box.onchange=()=>{box.checked?chosen.add(d.name):chosen.delete(d.name);buttons()};
   tr.insertCell().append(box);const name=tr.insertCell();name.textContent=d.name;const model=document.createElement("small");model.textContent=d.model;name.append(model);
   tr.insertCell().textContent=d.seen?new Date(d.seen).toLocaleString():"Waiting for bootstrap";
   tr.insertCell().textContent=d.build?.slice(0,12)||"—";
   const status=tr.insertCell();status.textContent=d.state==="queued"&&!d.ready?"Queued · waiting for idle":d.state;
   if(d.state==="downloading"){const p=document.createElement("progress");p.max=100;if(d.percent)p.value=d.percent;status.append(document.createElement("br"),p)}
 }
 buttons();
}
function buttons(){
 const available=state.devices.filter(d=>d.build&&d.build!==state.latest?.build&&!["downloading","verifying"].includes(d.state));
 $("everyone").disabled=!state.latest||!available.length;$("all").checked=available.length>0&&available.every(d=>chosen.has(d.name));
 $("queue").disabled=$("cancel").disabled=!chosen.size;$("queue").textContent="Queue selected ("+chosen.size+")";
}
async function refresh(){if(!token||busy)return;try{const data=await api();if(!token)return;state=data;$("login").hidden=true;$("dash").hidden=$("logout").hidden=false;render()}catch(e){$("notice").textContent=e.message}}
$("auth").onsubmit=async e=>{e.preventDefault();token=$("token").value.trim();$("token").value="";$("notice").textContent="";await refresh();clearInterval(timer);if($("login").hidden)timer=setInterval(refresh,15000)};
$("logout").onclick=()=>location.reload();$("reload").onclick=refresh;
$("upload").onclick=()=>{$("error").textContent="";$("modal").showModal()};$("back").onclick=()=>$("modal").close();
$("fileform").onsubmit=async e=>{e.preventDefault();const file=$("file").files[0];busy=true;$("stage").disabled=true;
try{if(file.size>0x3f0000)throw Error("Too large for the update slot.");$("error").textContent="Uploading and checking the digest…";await api("/upload",file,{"x-release-notes":encodeURIComponent($("changes").value)});$("modal").close();chosen.clear();$("notice").textContent="Build verified. No devices queued."}
catch(err){$("error").textContent=err.message}finally{busy=false;$("stage").disabled=false;await refresh()}};
$("all").onchange=()=>{for(const box of $("devices").querySelectorAll("input:enabled")){box.checked=$("all").checked;box.onchange()}};
async function act(action,all=false){
 const names=all?state.devices.filter(d=>d.build&&d.build!==state.latest.build&&!["downloading","verifying"].includes(d.state)).map(d=>d.name):Array.from(chosen);
 if(busy||!confirm(action.toUpperCase()+" · OS "+state.latest.version+" · "+state.latest.build.slice(0,12)+"\n"+(action==="queue"||action==="cancel"?names.join(", "):"Entire rollout")))return;
 busy=true;try{const r=await api("/queue",JSON.stringify({action,names,hash:state.latest.hash}));chosen.clear();$("notice").textContent=r.changed===undefined?"Rollout updated.":r.changed+" devices updated in queue."}catch(e){$("notice").textContent=e.message}finally{busy=false;await refresh()}
}
$("pause").onclick=()=>act(state.paused?"resume":"pause");$("queue").onclick=()=>act("queue");$("everyone").onclick=()=>act("queue",true);$("cancel").onclick=()=>act("cancel");
</script></html>`;
