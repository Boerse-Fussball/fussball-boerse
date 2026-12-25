(function(){
var box=document.getElementById('fristen');if(!box)return;
var now=new Date();now=new Date(now.getFullYear(),now.getMonth(),now.getDate());
var ev=[];
for(var y=now.getFullYear()-1;y<=now.getFullYear()+1;y++){
 ev.push([new Date(y,5,30),'Abmeldefrist für den Sommerwechsel']);
 ev.push([new Date(y,6,1),'Beginn der Sommer-Wechselperiode']);
 ev.push([new Date(y,7,31),'Ende der Sommer-Wechselperiode']);
 ev.push([new Date(y,11,31),'Abmeldefrist für den Winterwechsel']);
 ev.push([new Date(y,0,1),'Beginn der Winter-Wechselperiode']);
 ev.push([new Date(y,0,31),'Ende der Winter-Wechselperiode']);
}
ev=ev.filter(function(e){return e[0]>=now;}).sort(function(a,b){return a[0]-b[0];}).slice(0,3);
box.textContent='';
ev.forEach(function(e,i){var days=Math.round((e[0]-now)/864e5);var c=document.createElement('div');c.className='card';var b=document.createElement('b');
 b.textContent=(days===0?'Heute':(days===1?'Morgen':'In '+days+' Tagen'))+' · '+String(e[0].getDate()).padStart(2,'0')+'.'+String(e[0].getMonth()+1).padStart(2,'0')+'.'+e[0].getFullYear();
 var p=document.createElement('p');p.textContent=e[1];c.appendChild(b);c.appendChild(p);box.appendChild(c);});
})();