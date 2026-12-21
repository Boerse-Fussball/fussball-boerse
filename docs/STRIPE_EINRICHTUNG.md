# Stripe einrichten: Jahresbeitrag 10 € pro Verein

Status: Die Datenbank (Migrationen 0005 und 0006) ist getestet. Die beiden Server-Funktionen in `supabase/functions/` bestehen die Typprüfung, wurden aber noch nicht mit einem echten Stripe-Konto ausprobiert. Der Bezahlen-Button in der App fehlt noch; er braucht zuerst die Anmeldung.

## Voraussetzungen

- Supabase-Projekt, in dem die SQL-Dateien 0001 bis 0006 der Reihe nach ausgeführt wurden
- Supabase CLI (auf einem Computer) und ein Stripe-Konto

## Schritte

1. **Preis in Stripe anlegen:** Produkt „Jahresbeitrag Fußball-Börse“, Preis 10,00 EUR, einmalig. Ob 10 € brutto oder netto gelten und ob Umsatzsteuer anfällt (Kleinunternehmerregelung), klärst du mit deinem Steuerberater. Die Preis-ID (`price_...`) notieren.
2. **Zahlungsarten aktivieren** (Stripe-Dashboard, Zahlungsmethoden): Karte, SEPA-Lastschrift und bei Bedarf PayPal.
3. **Webhook anlegen** (Stripe-Dashboard, Entwickler, Webhooks): Adresse `https://<PROJEKT>.supabase.co/functions/v1/stripe-webhook`, Ereignisse `checkout.session.completed` und `checkout.session.async_payment_succeeded`. Das Signing-Secret (`whsec_...`) notieren.
4. **Geheimnisse setzen** (`SUPABASE_URL`, `SUPABASE_ANON_KEY` und `SUPABASE_SERVICE_ROLE_KEY` stellt Supabase selbst bereit):

   ```bash
   supabase secrets set STRIPE_SECRET_KEY=sk_test_... STRIPE_PRICE_ID=price_... STRIPE_WEBHOOK_SECRET=whsec_... CHECKOUT_SUCCESS_URL=https://... CHECKOUT_CANCEL_URL=https://...
   ```

5. **Funktionen bereitstellen:**

   ```bash
   supabase functions deploy create-checkout
   supabase functions deploy stripe-webhook --no-verify-jwt
   ```

6. **Erst mit Testschlüsseln prüfen** (`sk_test_...`, Testkarte 4242 4242 4242 4242). Danach auf Live-Schlüssel wechseln.

## Bezahlpflicht ein- und ausschalten

Im Supabase SQL Editor gibt es kein Admin-Token. Die Funktionen `admin_set_billing` usw. funktionieren dort nicht. Im SQL Editor die Tabelle direkt ändern:

```sql
-- einschalten
update public.platform_settings set billing_enabled = true, billing_started_at = coalesce(billing_started_at, now()) where id;
-- ausschalten
update public.platform_settings set billing_enabled = false where id;
```

Ebenso beim Freigeben von Vereinen im SQL Editor: `update public.clubs set status = 'approved' where id = '...';` (der Gratiszeitraum startet automatisch).

## Hinweise

- Pro Zahlung verlängert sich die Mitgliedschaft um 12 Monate. Wer im Gratisjahr zahlt, bekommt das Jahr zusätzlich ab Ende des Gratiszeitraums. Mehrfache Webhook-Zustellungen buchen nicht doppelt.
- Es gibt keine automatische Verlängerung. Eine Erinnerung vor Ablauf kann später ergänzt werden.
- Play Store: Für digitale Leistungen in der App verlangt Google grundsätzlich die eigene Zahlung (Play Billing). Vor einer Veröffentlichung die aktuellen Richtlinien prüfen.
- Rechtlich nötig: AGB, Widerrufsbelehrung, Datenschutzerklärung, Impressum, Rechnungsstellung.
