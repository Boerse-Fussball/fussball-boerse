#!/usr/bin/env python3
"""Holt aktuelle Fußball-Schlagzeilen (nur Titel und Link) aus öffentlichen RSS-Feeds und schreibt news.json."""
import json, re, sys, html, urllib.request, xml.etree.ElementTree as ET
from datetime import datetime, timezone

FEEDS = [
    ("Sportschau", "https://www.sportschau.de/fussball/index~rss2.xml"),
    ("kicker", "https://newsfeed.kicker.de/news/fussball"),
    ("Tagesschau", "https://www.tagesschau.de/sport/index~rss2.xml"),
]
out_dir = sys.argv[1] if len(sys.argv) > 1 else "_site"
per = 6
items = []
for name, url in FEEDS:
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 FussballBoerseNews"})
        data = urllib.request.urlopen(req, timeout=20).read()
        root = ET.fromstring(data)
        n = 0
        for it in root.iter("item"):
            t = html.unescape((it.findtext("title") or "").strip())
            l = (it.findtext("link") or "").strip()
            if not t or not l.startswith("http"):
                continue
            if name == "Tagesschau" and not re.search(r"fu(ß|ss)ball|bundesliga|dfb|liga|champions|premier", t, re.I):
                continue
            items.append({"t": t[:140], "l": l, "s": name})
            n += 1
            if n >= per:
                break
        print(name, n)
    except Exception as e:
        print("Fehler", name, e)
# Quellen abwechselnd mischen
by = {}
for i in items:
    by.setdefault(i["s"], []).append(i)
mixed = []
while any(by.values()):
    for k in list(by):
        if by[k]:
            mixed.append(by[k].pop(0))
if not mixed:
    sys.exit("keine Nachrichten gefunden")
with open(f"{out_dir}/news.json", "w", encoding="utf-8") as f:
    json.dump({"updated": datetime.now(timezone.utc).isoformat(), "items": mixed[:14]}, f, ensure_ascii=False)
print("news.json mit", len(mixed[:14]), "Meldungen")
