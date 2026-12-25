#!/usr/bin/env python3
"""Erzeugt oeffentliche Vereinsseiten (verein/*.html), vereine.html und Sitemap-Eintraege.
Aufruf: python3 tool/gen_clubs.py _site
Nutzt nur den oeffentlichen anon-Schluessel aus lib/config.dart."""
import html, json, re, sys, urllib.request, datetime, unicodedata

out = sys.argv[1] if len(sys.argv) > 1 else "_site"
BASE = "https://boerse-fussball.github.io/fussball-boerse/"
SUPA = "https://xgbpskqkyplaewyxvpoz.supabase.co"
KEY = re.search(r"eyJ[\w.-]+", open("lib/config.dart", encoding="utf-8").read()).group(0)
today = datetime.date.today().isoformat()

def slug(s):
    s = unicodedata.normalize("NFKD", s.replace("ß", "ss").replace("ä", "ae").replace("ö", "oe").replace("ü", "ue").replace("Ä", "Ae").replace("Ö", "Oe").replace("Ü", "Ue"))
    s = s.encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", "-", s).strip("-")[:60] or "verein"

req = urllib.request.Request(SUPA + "/rest/v1/rpc/public_club_directory", data=b"{}", method="POST",
                             headers={"apikey": KEY, "Content-Type": "application/json"})
clubs = json.load(urllib.request.urlopen(req, timeout=30))
e = html.escape
import os
os.makedirs(os.path.join(out, "verein"), exist_ok=True)

HEAD = """<!DOCTYPE html>
<html lang="de">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{desc}">
<link rel="canonical" href="{url}">
<meta name="theme-color" content="#04060b">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{desc}">
<meta property="og:type" content="website">
<meta property="og:url" content="{url}">
<link rel="stylesheet" href="{up}seite.css">
<script type="application/ld+json">{ld}</script>
</head>
<body>
<div class="top"><div class="wrap"><a href="{up}./">Fußball-Börse</a><a href="{up}vereine.html">Vereine</a><a href="{up}app/">App öffnen</a></div></div>
<main class="wrap">
"""
FOOT = """</main>
<footer><div class="wrap"><a href="{up}ratgeber.html">Ratgeber</a><a href="{up}anleitung.html">Anleitung</a><a href="{up}impressum.html">Impressum</a><a href="{up}datenschutz.html">Datenschutz</a><span>© Fußball-Börse Deutschland</span></div></footer>
</body>
</html>
"""
CTA = '<div class="cta"><h2>Dein Verein auch hier?</h2><p>Lege deinen Verein kostenlos an, stelle Spiele ein und werde von anderen Vereinen gefunden.</p><a class="btn" href="{up}app/">App im Browser öffnen</a><a class="btn" href="{up}./#download">Download</a></div>\n'

LIVE = """<h2>Aktuelle Gesuche</h2>
<div id="live" data-club="{cid}"><p>Lade aktuelle Gesuche …</p></div>
<noscript><p>Für die Liste wird JavaScript benötigt. Die Gesuche findest du auch in der App.</p></noscript>
<script>
(function(){
var L={opponent_needed:'Gegner gesucht',match_offered:'Spiel angeboten',reschedule_contact:'Spielverlegung'};
var box=document.getElementById('live');var cid=box.getAttribute('data-club');
var d=new Date();var today=d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0');
var u='__SUPA__/rest/v1/match_posts?select=kind,match_date,kickoff,venue_city,teams(name,age_group)&status=eq.open&club_id=eq.'+encodeURIComponent(cid)+'&match_date=gte.'+today+'&order=match_date&limit=20';
fetch(u,{headers:{apikey:'__KEY__'}}).then(function(r){if(!r.ok)throw 0;return r.json();}).then(function(rows){
box.textContent='';
if(!rows.length){var p=document.createElement('p');p.textContent='Im Moment ist kein Gesuch eingetragen.';box.appendChild(p);return;}
rows.forEach(function(x){var c=document.createElement('div');c.className='card';var b=document.createElement('b');b.textContent=L[x.kind]||'Gesuch';var p=document.createElement('p');
var t=x.match_date.split('-');p.textContent=t[2]+'.'+t[1]+'.'+t[0]+(x.kickoff?' · '+x.kickoff.slice(0,5)+' Uhr':'')+(x.teams?' · '+x.teams.name+' ('+x.teams.age_group+')':'')+(x.venue_city?' · '+x.venue_city:'');c.appendChild(b);c.appendChild(p);box.appendChild(c);});
}).catch(function(){box.textContent='Die aktuellen Gesuche findest du direkt in der App.';});
})();
</script>
""".replace("__SUPA__", SUPA).replace("__KEY__", KEY)

INFO = """<div id="info" data-club="{cid}"></div>
<script>
(function(){
var box=document.getElementById('info');var cid=box.getAttribute('data-club');
var H={apikey:'__KEY__','Content-Type':'application/json'};
function add(t,txt){var h=document.createElement('h2');h.textContent=t;box.appendChild(h);var p=document.createElement('p');p.textContent=txt;box.appendChild(p);}
fetch('__SUPA__/rest/v1/rpc/club_training_public',{method:'POST',headers:H,body:JSON.stringify({p_id:cid})}).then(function(r){return r.ok?r.json():null;}).then(function(t){if(typeof t==='string'&&t){add('Training und Infos',t);}}).catch(function(){});
fetch('__SUPA__/rest/v1/rpc/club_rating',{method:'POST',headers:H,body:JSON.stringify({p_club:cid})}).then(function(r){return r.ok?r.json():null;}).then(function(a){var x=a&&a[0];if(!x||!x.punctual)return;var h=document.createElement('h2');h.textContent='Bewertung durch andere Vereine';box.appendChild(h);var c=document.createElement('div');c.className='card';var b=document.createElement('b');b.textContent=(x.seal?'\ud83c\udfc5 Verl\u00e4sslicher Verein':'Bewertung');var p=document.createElement('p');p.textContent='P\u00fcnktlichkeit '+x.punctual+' von 5 \u00b7 Fairness '+x.fair+' von 5 \u00b7 Organisation '+x.organized+' von 5 \u00b7 '+x.n+' Bewertungen';c.appendChild(b);c.appendChild(p);box.appendChild(c);}).catch(function(){});
fetch('__SUPA__/rest/v1/results?select=played_on,league,home_team,away_team,goals_home,goals_away&club_id=eq.'+encodeURIComponent(cid)+'&order=played_on.desc&limit=8',{headers:H}).then(function(r){return r.ok?r.json():[];}).then(function(rows){
if(!rows||!rows.length)return;
var h=document.createElement('h2');h.textContent='Letzte Ergebnisse';box.appendChild(h);
rows.forEach(function(x){var c=document.createElement('div');c.className='card';var b=document.createElement('b');b.textContent=x.home_team+' '+x.goals_home+' : '+x.goals_away+' '+x.away_team;var p=document.createElement('p');var d=x.played_on.split('-');p.textContent=d[2]+'.'+d[1]+'.'+d[0]+(x.league?' · '+x.league:'');c.appendChild(b);c.appendChild(p);box.appendChild(c);});
}).catch(function(){});
})();
</script>
""".replace("__SUPA__", SUPA).replace("__KEY__", KEY)

urls = []
for c in clubs:
    name, city, land, sport = c["name"], c["city"], c["federal_state"], c.get("sport") or "Fußball"
    fn = "%s-%s.html" % (slug(name), c["id"][:8])
    url = BASE + "verein/" + fn
    title = "%s aus %s: Spiele und Testspiele | Fußball-Börse" % (name, city)
    desc = "%s (%s) aus %s, %s: aktuelle Spielgesuche und Testspiele in der Fußball-Börse." % (name, sport, city, land)
    ld = json.dumps({"@context": "https://schema.org", "@type": "SportsOrganization", "name": name, "sport": sport,
                     "address": {"@type": "PostalAddress", "addressLocality": city, "addressRegion": land, "addressCountry": "DE"}, "url": url}, ensure_ascii=False)
    body = HEAD.format(title=e(title), desc=e(desc), url=url, up="../", ld=ld.replace("</", "<\\/"))
    body += "<h1>%s</h1>\n<p class=\"lead\">%s aus %s in %s. Hier siehst du die aktuellen Gesuche des Vereins in der Fußball-Börse.</p>\n" % (e(name), e(sport), e(city), e(land))
    if c.get("agreed_matches"):
        body += "<p><b>%d vereinbarte Spiele</b> über die Fußball-Börse.</p>\n" % c["agreed_matches"]
    body += LIVE.replace('{cid}', c["id"])
    body += INFO.replace('{cid}', c["id"])
    body += "<p><a href=\"../testspiele-%s.html\">Mehr Testspiele in %s</a></p>\n" % (slug(land), e(land))
    body += CTA.format(up="../") + FOOT.format(up="../")
    open(os.path.join(out, "verein", fn), "w", encoding="utf-8").write(body)
    urls.append((fn, name, city, land, sport))

# Verzeichnis
by = {}
for fn, name, city, land, sport in urls:
    by.setdefault(land, []).append((name, city, sport, fn))
d = HEAD.format(title="Vereine in der Fußball-Börse | Fußball-Börse", desc="Alle Vereine, die in der Fußball-Börse Deutschland Spiele und Testspiele einstellen.", url=BASE + "vereine.html", up="",
                ld=json.dumps({"@context": "https://schema.org", "@type": "CollectionPage", "name": "Vereine in der Fußball-Börse", "url": BASE + "vereine.html"}))
d += "<h1>Vereine in der Fußball-Börse</h1>\n<p class=\"lead\">Diese Vereine stellen Spiele und Testspiele in der Fußball-Börse ein. Dein Verein fehlt? Lege ihn kostenlos in der App an.</p>\n"
for land in sorted(by):
    d += "<h2>%s</h2>\n<ul>\n" % e(land)
    for name, city, sport, fn in sorted(by[land]):
        d += "<li><a href=\"verein/%s\">%s</a>, %s (%s)</li>\n" % (fn, e(name), e(city), e(sport))
    d += "</ul>\n"
if not by:
    d += "<p>Noch keine Vereine eingetragen.</p>\n"
d += CTA.format(up="") + FOOT.format(up="")
open(os.path.join(out, "vereine.html"), "w", encoding="utf-8").write(d)

# Sitemap
sm = os.path.join(out, "sitemap.xml")
if os.path.exists(sm):
    s = open(sm, encoding="utf-8").read()
    add = "<url><loc>%svereine.html</loc><lastmod>%s</lastmod></url>\n" % (BASE, today)
    for fn, *_ in urls:
        add += "<url><loc>%sverein/%s</loc><lastmod>%s</lastmod></url>\n" % (BASE, fn, today)
    s = s.replace("</urlset>", add + "</urlset>")
    open(sm, "w", encoding="utf-8").write(s)
print("Vereinsseiten:", len(urls))
