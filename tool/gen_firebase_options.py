#!/usr/bin/env python3
"""Erzeugt lib/firebase_options.dart aus dem Geheimnis GOOGLE_SERVICES_JSON (Umgebungsvariable GSJ).
Ohne Geheimnis bleibt die Datei unveraendert und Push ist aus."""
import json, os, sys

raw = os.environ.get("GSJ", "").strip()
if not raw:
    print("Kein Firebase-Schluessel hinterlegt, Push bleibt aus.")
    sys.exit(0)
j = json.loads(raw)
c = j["client"][0]
vals = {
    "apiKey": c["api_key"][0]["current_key"],
    "appId": c["client_info"]["mobilesdk_app_id"],
    "messagingSenderId": j["project_info"]["project_number"],
    "projectId": j["project_info"]["project_id"],
}
src = "import 'package:firebase_core/firebase_core.dart';\n\nFirebaseOptions? get pushOptions => const FirebaseOptions(\n"
for k, v in vals.items():
    src += "      %s: '%s',\n" % (k, v)
src += "    );\n"
open("lib/firebase_options.dart", "w", encoding="utf-8").write(src)
print("Firebase-Optionen fuer Projekt", vals["projectId"], "geschrieben.")
