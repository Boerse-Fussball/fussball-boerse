(function(){
var URL_='https://xgbpskqkyplaewyxvpoz.supabase.co/rest/v1/rpc/online_ping';
var KEY='eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InhnYnBza3FreXBsYWV3eXh2cG96Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTc4NDY1MDQsImV4cCI6MjExMzQyMjUwNH0.UsLPicoa99RYJDgcIIDeATW2UmlSfxPWGIAcqf-PUDM';
function uid(){var k='bfOnlineId',v=null;try{v=sessionStorage.getItem(k);}catch(e){}
if(!v){v=(window.crypto&&crypto.randomUUID)?crypto.randomUUID():'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g,function(c){var r=Math.random()*16|0;return (c==='x'?r:(r&3|8)).toString(16);});
try{sessionStorage.setItem(k,v);}catch(e){}}return v;}
var id=uid();
var pill=document.createElement('div');
pill.style.cssText='position:fixed;left:0;bottom:38px;height:19px;width:84px;box-sizing:border-box;padding:0;justify-content:center;gap:5px;z-index:9981;background:rgba(11,16,32,.35);-webkit-backdrop-filter:blur(6px);backdrop-filter:blur(6px);color:#f2f1ec;border:1px solid rgba(255,226,59,.6);border-left:0;border-bottom:0;border-radius:0 8px 0 0;font:700 11px system-ui,sans-serif;display:none;align-items:center';pill.title='Personen gerade online';
var dot=document.createElement('span');dot.style.cssText='width:7px;height:7px;border-radius:50%;background:#3ddc84;box-shadow:0 0 8px #3ddc84';
var txt=document.createElement('span');
pill.appendChild(dot);pill.appendChild(txt);
function ping(){
  if(document.hidden)return;
  fetch(URL_,{method:'POST',headers:{'apikey':KEY,'Authorization':'Bearer '+KEY,'Content-Type':'application/json'},body:JSON.stringify({p_id:id})})
  .then(function(r){return r.ok?r.json():null;})
  .then(function(n){if(typeof n==='number'&&n>0){txt.textContent=n+' online';var tk=document.getElementById('bfTicker');if(tk&&tk.firstChild&&tk.firstChild.offsetWidth)pill.style.width=tk.firstChild.offsetWidth+'px';pill.style.display='flex';}})
  .catch(function(){});
}
function start(){document.body.appendChild(pill);ping();setInterval(ping,60000);document.addEventListener('visibilitychange',function(){if(!document.hidden)ping();});}
if(document.body)start();else document.addEventListener('DOMContentLoaded',start);
})();
