// Erstellt eine Stripe-Checkout-Sitzung für den Jahresbeitrag eines Vereins.
// Aufruf aus der App (angemeldet): supabase.functions.invoke('create-checkout', body: {'club_id': '...'})
import Stripe from "npm:stripe@17";
import { createClient } from "npm:@supabase/supabase-js@2";

const stripe = new Stripe(Deno.env.get("STRIPE_SECRET_KEY")!);

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "POST") return json({ error: "Nur POST erlaubt." }, 405);

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) return json({ error: "Nicht angemeldet." }, 401);

  let clubId = "";
  try {
    const payload = await req.json();
    clubId = String(payload.club_id ?? "");
  } catch {
    return json({ error: "Ungültige Anfrage." }, 400);
  }
  if (!/^[0-9a-f-]{36}$/i.test(clubId)) return json({ error: "Ungültige Vereins-ID." }, 400);

  // Aufruf mit dem Token des Nutzers: Die Datenbankregeln gelten für ihn.
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: authHeader } } },
  );

  const { data: userData, error: userError } = await supabase.auth.getUser();
  if (userError || !userData.user) return json({ error: "Nicht angemeldet." }, 401);

  const { data: isManager, error: managerError } = await supabase.rpc("is_club_manager", {
    target_club: clubId,
  });
  if (managerError || isManager !== true) {
    return json({ error: "Nur Inhaber oder Manager des Vereins dürfen den Beitrag zahlen." }, 403);
  }

  const { data: club, error: clubError } = await supabase
    .from("clubs")
    .select("id, status")
    .eq("id", clubId)
    .single();
  if (clubError || !club || club.status !== "approved") {
    return json({ error: "Der Verein ist noch nicht freigegeben." }, 409);
  }

  const session = await stripe.checkout.sessions.create({
    mode: "payment",
    line_items: [{ price: Deno.env.get("STRIPE_PRICE_ID")!, quantity: 1 }],
    client_reference_id: clubId,
    metadata: { club_id: clubId },
    invoice_creation: { enabled: true },
    success_url: Deno.env.get("CHECKOUT_SUCCESS_URL")!,
    cancel_url: Deno.env.get("CHECKOUT_CANCEL_URL")!,
  });

  return json({ url: session.url });
});
