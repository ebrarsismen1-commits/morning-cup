// Hesap silme: Apple bağlantısını iptal eder, sonra Supabase kullanıcısını ve ona bağlı her şeyi siler.
//
// App Store kuralı 5.1.1(v): Apple ile giriş yapan bir hesap silinirken Apple'ın verdiği belirteç
// Apple'ın REST API'siyle iptal edilmelidir. Uygulama silmeden hemen önce okuru Apple ile yeniden
// doğrular ve aldığı tek kullanımlık `authorizationCode`'u buraya gönderir. Fonksiyon kodu Apple'da
// belirtece çevirir, belirteci iptal eder ve ancak bundan sonra hesabı siler. Uzun ömürlü Apple
// belirteci hiçbir yerde saklanmaz.
//
// Gizli değerler (supabase secrets set ...):
//   APPLE_TEAM_ID      Apple Developer ekip kimliği
//   APPLE_KEY_ID       "Sign in with Apple" yetkili anahtarın kimliği
//   APPLE_PRIVATE_KEY  O anahtarın .p8 dosyasının içeriği
//   APPLE_BUNDLE_ID    com.ebrarsismen.MorningCup
// SUPABASE_URL ve SUPABASE_SERVICE_ROLE_KEY Supabase tarafından sağlanır.

import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { importPKCS8, SignJWT } from "npm:jose@5.9.6";

const APPLE = "https://appleid.apple.com";

function json(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function env(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`${name} tanımlı değil`);
  return value;
}

/// Apple'a kimliğimizi kanıtlayan, 5 dakika geçerli ES256 imzalı JWT.
async function appleClientSecret(): Promise<string> {
  const key = await importPKCS8(env("APPLE_PRIVATE_KEY"), "ES256");
  return await new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: env("APPLE_KEY_ID") })
    .setIssuer(env("APPLE_TEAM_ID"))
    .setSubject(env("APPLE_BUNDLE_ID"))
    .setAudience(APPLE)
    .setIssuedAt()
    .setExpirationTime("5m")
    .sign(key);
}

async function appleForm(path: string, body: Record<string, string>): Promise<Response> {
  return await fetch(`${APPLE}${path}`, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams(body),
  });
}

/// Tek kullanımlık kodu belirtece çevirir ve belirteci iptal eder. Hata yoksa `null` döner.
async function revokeAppleToken(authorizationCode: string): Promise<string | null> {
  const clientId = env("APPLE_BUNDLE_ID");
  const clientSecret = await appleClientSecret();

  const tokenResponse = await appleForm("/auth/token", {
    client_id: clientId,
    client_secret: clientSecret,
    code: authorizationCode,
    grant_type: "authorization_code",
  });
  if (!tokenResponse.ok) return `apple_token_exchange_failed_${tokenResponse.status}`;
  const tokens = await tokenResponse.json();
  const token = tokens.refresh_token ?? tokens.access_token;
  if (!token) return "apple_token_missing";

  const revokeResponse = await appleForm("/auth/revoke", {
    client_id: clientId,
    client_secret: clientSecret,
    token,
    token_type_hint: tokens.refresh_token ? "refresh_token" : "access_token",
  });
  return revokeResponse.ok ? null : `apple_revoke_failed_${revokeResponse.status}`;
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const jwt = request.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!jwt) return json({ error: "unauthorized" }, 401);

  const admin = createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"), {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: { user }, error: userError } = await admin.auth.getUser(jwt);
  if (userError || !user) return json({ error: "unauthorized" }, 401);

  const signedInWithApple = (user.identities ?? []).some((identity) => identity.provider === "apple");
  if (signedInWithApple) {
    const { authorizationCode } = await request.json().catch(() => ({}));
    if (typeof authorizationCode !== "string" || !authorizationCode) {
      return json({ error: "authorization_code_required" }, 400);
    }
    // İptal başarısızsa hesap silinmez; okur tekrar deneyebilir.
    const revokeError = await revokeAppleToken(authorizationCode);
    if (revokeError) return json({ error: revokeError }, 502);
  }

  // auth.users silinince reader_state ve events zincirleme silinir.
  const { error: deleteError } = await admin.auth.admin.deleteUser(user.id);
  if (deleteError) return json({ error: "delete_failed" }, 500);
  return json({ deleted: true }, 200);
});
