(function(){
var gold='#ffe23b';
function el(t,s,x){var e=document.createElement(t);if(s)e.style.cssText=s;if(x!=null)e.textContent=x;return e;}
var btn=el('button','position:fixed;left:calc(50% - 3px);top:-70px;transform:translateX(-100%);width:calc(50% - 12px);max-width:230px;box-sizing:border-box;z-index:9999;background:'+gold+';color:#111;border:0;border-radius:999px;padding:8px 10px;font:800 13px system-ui,sans-serif;box-shadow:0 0 22px rgba(255,226,59,.6),0 6px 22px rgba(0,0,0,.45);cursor:pointer;transition:top .6s cubic-bezier(.2,.9,.3,1.2);white-space:nowrap','\u26BD Anleitung');
btn.setAttribute('aria-haspopup','dialog');
try{var dd=new Date(),mm=dd.getMonth()+1,tt=dd.getDate(),qq=(location.search.match(/[?&]saison=([a-z]+)/)||[])[1];
var xm=qq?qq==='weihnachten':((mm===12&&tt<31)||(mm===1&&tt>1&&tt<=6));
if(xm){var hat=el('span','position:absolute;left:6px;top:-10px;width:0;height:0;border-left:9px solid transparent;border-right:9px solid transparent;border-bottom:15px solid #d62828;transform:rotate(-20deg);pointer-events:none');
hat.appendChild(el('span','position:absolute;left:-10px;top:12px;width:20px;height:4px;border-radius:3px;background:#fff'));
hat.appendChild(el('span','position:absolute;left:-3px;top:-4px;width:6px;height:6px;border-radius:50%;background:#fff'));
btn.appendChild(hat);}}catch(e){}
var ov=el('div','position:fixed;inset:0;z-index:10000;background:rgba(0,0,0,.7);display:none;flex-direction:column;align-items:center');
var bar=el('div','width:100%;max-width:940px;display:flex;align-items:center;justify-content:space-between;gap:10px;padding:10px 14px;background:#0b1020;border-bottom:2px solid '+gold+';box-sizing:border-box');
bar.appendChild(el('b','color:'+gold+';font:800 16px system-ui,sans-serif','\u26BD Anleitung der Fu\u00DFball-B\u00F6rse'));
var right=el('div','display:flex;align-items:center;gap:12px');
var nt=el('a','color:#e8ecf6;font:14px system-ui,sans-serif','In neuem Tab');nt.href='anleitung.html';nt.target='_blank';nt.rel='noopener';
var x=el('button','background:'+gold+';color:#111;border:0;border-radius:999px;width:38px;height:38px;font-size:24px;font-weight:800;cursor:pointer;line-height:1','\u00D7');x.setAttribute('aria-label','Schlie\u00DFen');
var dl=el('a','color:'+gold+';font:700 14px system-ui,sans-serif;white-space:nowrap','\uD83D\uDCF2 App laden (bald im Store)');dl.href='./#download';dl.addEventListener('click',function(){close();});
right.appendChild(dl);right.appendChild(nt);right.appendChild(x);bar.appendChild(right);
var fr=el('iframe','width:100%;max-width:940px;flex:1;border:0;background:#04060b');
fr.title='Anleitung';
ov.appendChild(bar);ov.appendChild(fr);
function open(){if(!fr.src)fr.src='anleitung.html?v=3';ov.style.display='flex';btn.style.top='-70px';document.documentElement.style.overflow='hidden';}
function close(){ov.style.display='none';btn.style.top='12px';document.documentElement.style.overflow='';}
btn.addEventListener('click',open);x.addEventListener('click',close);
ov.addEventListener('click',function(e){if(e.target===ov)close();});
document.addEventListener('keydown',function(e){if(e.key==='Escape')close();});
var tip=el('div','position:fixed;left:50%;top:-90px;transform:translateX(-50%);z-index:9998;background:#0b1020;color:#f2f1ec;border:1.5px solid '+gold+';border-radius:14px;padding:9px 14px;font:14px/1.35 system-ui,sans-serif;box-shadow:0 6px 22px rgba(0,0,0,.5);max-width:86vw;text-align:center;transition:top .6s ease,opacity .5s ease;cursor:pointer','\uD83D\uDC46 Hier findest du die komplette Anleitung mit allen Funktionen.');
function hideTip(){tip.style.opacity='0';tip.style.pointerEvents='none';}
tip.addEventListener('click',function(){hideTip();open();});
btn.addEventListener('click',hideTip);
function start(){document.body.appendChild(btn);document.body.appendChild(ov);document.body.appendChild(tip);
setTimeout(function(){btn.style.top='12px';},900);
var seen=false;try{seen=sessionStorage.getItem('hilfeTip')==='1';}catch(e){}
if(!seen){setTimeout(function(){tip.style.top='62px';},1700);setTimeout(hideTip,9000);try{sessionStorage.setItem('hilfeTip','1');}catch(e){}}}
if(document.body)start();else document.addEventListener('DOMContentLoaded',start);
})();
