// Empfängt Stripe-Ereignisse und verlängert nach erfolgreicher Zahlung die Mitgliedschaft.
// Muss ohne JWT-Prüfung bereitgestellt werden (Stripe sendet kein Supabase-Token):
//   supabase functions deploy stripe-webhook --no-verify-jwt
import Stripe from "npm:stripe@17";
import { createClient } from "npm:@supabase/supabase-js@2";

const stripe = new Stripe(Deno.env.get("STRIPE_SECRET_KEY")!);
const cryptoProvider = Stripe.createSubtleCryptoProvider();
const webhookSecret = Deno.env.get("STRIPE_WEBHOOK_SECRET")!;

const supabase = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

async function bookPayment(session: Stripe.Checkout.Session): Promise<void> {
  const clubId = session.client_reference_id ?? session.metadata?.club_id;
  if (!clubId) throw new Error("Zahlung ohne Vereins-ID.");

  const { error } = await supabase.rpc("apply_club_payment", {
    target_club: clubId,
    session_id: session.id,
    paid_amount: session.amount_total ?? 0,
    paid_currency: session.currency ?? "eur",
  });
  if (error) throw new Error(error.message);
}

Deno.serve(async (req: Request): Promise<Response> => {
  const signature = req.headers.get("stripe-signature");
  if (!signature) return new Response("Signatur fehlt.", { status: 400 });

  const body = await req.text();
  let event: Stripe.Event;
  try {
    event = await stripe.webhooks.constructEventAsync(body, signature, webhookSecret, undefined, cryptoProvider);
  } catch {
    return new Response("Ungültige Signatur.", { status: 400 });
  }

  try {
    if (event.type === "checkout.session.completed") {
      const session = event.data.object as Stripe.Checkout.Session;
      // Bei SEPA-Lastschrift ist die Zahlung hier noch nicht eingegangen.
      if (session.payment_status === "paid") await bookPayment(session);
    } else if (event.type === "checkout.session.async_payment_succeeded") {
      await bookPayment(event.data.object as Stripe.Checkout.Session);
    }
  } catch (e) {
    console.error("Buchung fehlgeschlagen:", e);
    return new Response("Buchung fehlgeschlagen.", { status: 500 }); // Stripe wiederholt die Zustellung.
  }

  return new Response("ok", { status: 200 });
});
