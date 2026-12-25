(function(){
var items=[
['⚽','Spielgesuche','Gegner für Testspiele finden, Spiele anbieten oder verlegen, mit Suche im Umkreis.','anleitung.html#start'],
['🤝','Spiel anfragen','Mit einem Tipp anfragen, zusagen oder ablehnen, danach ab in den Kalender.','anleitung.html#anfragen'],
['🔔','Glocke','Neue Nachrichten, Antworten und Tipp-Erinnerungen an einem Ort, plus Merkliste.','anleitung.html#anfragen'],
['🔁','Transfers','Spieler und Trainer suchen einen Verein, Vereine suchen Spieler oder Trainer.','anleitung.html#transfers'],
['🛡️','Vereine','Verein anlegen, Mannschaften pflegen, öffentliche Vereinsseite.','anleitung.html#verein'],
['🏟️','Platzbörse','Plätze anbieten oder mieten, mit Belegungskalender.','anleitung.html#platz'],
['🏆','Hallen-Events','Turniere und Hallen-Testspiele verabreden, mit Bild.','anleitung.html#events'],
['🙋','Aushilfen','Schiedsrichter, Helfer und Spieler für ein Spiel suchen oder anbieten.','anleitung.html#aushilfen'],
['🎯','Tippspiel','1. und 2. Bundesliga, eigene Tipprunden mit Freunden oder dem Verein. Nur Punkte und Ehre.','anleitung.html#tippspiel'],
['📋','Wechsel-Ratgeber','Fristen, Abmeldung und Vorlagen für den Vereinswechsel.','anleitung.html#wechsel'],
['💬','Nachrichten','Direkt mit anderen Vereinen schreiben.','anleitung.html#nachrichten'],
['🏅','20 Sportarten','Nicht nur Fußball: oben die Sportart wechseln.','anleitung.html#sport']
];
function el(t,s,x){var e=document.createElement(t);if(s)e.style.cssText=s;if(x!=null)e.textContent=x;return e;}
var gold='#f5c542';
var btn=el('button','position:fixed;left:50%;top:-70px;transform:translateX(-50%);z-index:9999;background:'+gold+';color:#111;border:0;border-radius:999px;padding:11px 16px;font:700 14px system-ui,sans-serif;box-shadow:0 6px 22px rgba(0,0,0,.45);cursor:pointer;transition:top .6s cubic-bezier(.2,.9,.3,1.2)','Was kann die Börse?');
btn.setAttribute('aria-haspopup','dialog');
var ov=el('div','position:fixed;inset:0;z-index:10000;background:rgba(0,0,0,.6);display:none;align-items:flex-start;justify-content:center');
var box=el('div','background:#0b1020;color:#e8ecf6;width:100%;max-width:560px;max-height:82vh;overflow:auto;border-radius:0 0 18px 18px;padding:18px 18px 26px;font:15px/1.45 system-ui,sans-serif;border-bottom:2px solid '+gold);
box.setAttribute('role','dialog');box.setAttribute('aria-label','Funktionen der Fußball-Börse');
var head=el('div','display:flex;align-items:center;justify-content:space-between;margin-bottom:6px');
head.appendChild(el('b','font-size:18px;color:'+gold,'Das kannst du mit der Börse machen'));
var x=el('button','background:none;border:0;color:#e8ecf6;font-size:26px;cursor:pointer;line-height:1','×');x.setAttribute('aria-label','Schließen');head.appendChild(x);
box.appendChild(head);
box.appendChild(el('p','margin:0 0 12px;color:#9aa6c4','Alles kostenlos, ohne Bezahlfunktion. Tippe auf einen Punkt für die Erklärung.'));
items.forEach(function(i){var a=el('a','display:flex;gap:12px;padding:10px 4px;border-top:1px solid #1d2742;color:inherit;text-decoration:none');a.href=i[3];
a.appendChild(el('span','font-size:22px;width:30px;text-align:center',i[0]));var d=el('div');d.appendChild(el('b','display:block',i[1]));d.appendChild(el('span','color:#9aa6c4;font-size:14px',i[2]));a.appendChild(d);box.appendChild(a);});
var go=el('a','display:block;margin-top:14px;text-align:center;background:'+gold+';color:#111;border-radius:12px;padding:12px;font-weight:800;text-decoration:none','App im Browser öffnen');go.href='app/';box.appendChild(go);
ov.appendChild(box);
function open(){ov.style.display='flex';btn.style.top='-70px';}
function close(){ov.style.display='none';btn.style.top='12px';}
btn.addEventListener('click',open);x.addEventListener('click',close);
ov.addEventListener('click',function(e){if(e.target===ov)close();});
document.addEventListener('keydown',function(e){if(e.key==='Escape')close();});
function start(){document.body.appendChild(btn);document.body.appendChild(ov);setTimeout(function(){btn.style.top='12px';},900);setTimeout(function(){if(btn.style.top!=='12px'&&ov.style.display!=='flex')btn.style.top='12px';},2500);}
if(document.body)start();else document.addEventListener('DOMContentLoaded',start);
})();
