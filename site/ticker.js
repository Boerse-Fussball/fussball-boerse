(function(){
function el(t,s,x){var e=document.createElement(t);if(s)e.style.cssText=s;if(x!=null)e.textContent=x;return e;}
var st=document.createElement('style');
st.textContent='@keyframes bfTick{from{transform:translateX(0)}to{transform:translateX(-50%)}}#bfTicker:hover .bfTrack{animation-play-state:paused}#bfTicker a{color:#f2f1ec;text-decoration:none}#bfTicker a:hover{color:#ffe23b;text-decoration:underline}';
document.head.appendChild(st);
var bar=el('div','position:fixed;left:0;right:0;bottom:0;z-index:9980;height:38px;background:rgba(11,16,32,.55);-webkit-backdrop-filter:blur(6px);backdrop-filter:blur(6px);border-top:1px solid rgba(255,226,59,.6);overflow:hidden;display:none;align-items:center;font:600 14px system-ui,sans-serif');
bar.id='bfTicker';
var lab=el('div','flex:0 0 auto;background:rgba(255,226,59,.9);color:#111;padding:0 10px;height:100%;display:flex;align-items:center;font-weight:800;z-index:1','\u26BD Ticker');
var wrap=el('div','flex:1;overflow:hidden;white-space:nowrap');
var track=el('div','display:inline-block;white-space:nowrap');track.className='bfTrack';
wrap.appendChild(track);bar.appendChild(lab);bar.appendChild(wrap);
function build(items){
  var h=document.createDocumentFragment();
  items.forEach(function(i){
    var a=document.createElement('a');a.href=i.l;a.target='_blank';a.rel='noopener noreferrer';
    a.textContent=i.t;a.style.margin='0 6px 0 0';
    var s=el('span','opacity:.65;font-size:12px;margin:0 26px 0 0','('+i.s+')');
    h.appendChild(a);h.appendChild(s);
  });
  return h;
}
function start(){
  fetch('news.json?'+Math.floor(Date.now()/600000)).then(function(r){return r.ok?r.json():null;}).then(function(d){
    if(!d||!d.items||!d.items.length)return;
    track.appendChild(build(d.items));track.appendChild(build(d.items));
    var secs=Math.max(40,d.items.length*7);
    track.style.animation='bfTick '+secs+'s linear infinite';
    document.body.appendChild(bar);bar.style.display='flex';
    document.body.style.paddingBottom='42px';
  }).catch(function(){});
}
if(document.body)start();else document.addEventListener('DOMContentLoaded',start);
})();
