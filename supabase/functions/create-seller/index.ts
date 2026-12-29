// Edge Function create-seller: a administradora cadastra um vendedor novo.
//
// Por que existe: criar usuário no Supabase Auth exige a chave service_role,
// que NUNCA pode estar no app. Ela só existe aqui, no servidor, como variável
// de ambiente que o próprio Supabase injeta (SUPABASE_SERVICE_ROLE_KEY).
//
// O que faz, nesta ordem:
// 1. Lê o JWT de quem chamou (cabeçalho Authorization) e confere no Auth.
// 2. Confere em public.profiles que quem chamou é administradora ATIVA. O
//    papel vem só de profiles, nunca do user_metadata.
// 3. Valida nome, e-mail e senha inicial.
// 4. Cria o usuário no Auth (e-mail já confirmado) e o perfil 'seller'.
//    Se o perfil falhar, apaga o usuário criado (nada fica pela metade).
//
// Nunca registra senha nem token em log.
//
// Corpo (JSON): { "name": "...", "email": "...", "password": "..." }
// Respostas: 201 { id } | 400 | 401 | 403 | 409 (e-mail já existe) | 500

import { createClient } from "jsr:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function reply(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return reply(405, { error: "Use POST." });
  }

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) {
    return reply(500, { error: "Função sem configuração do servidor." });
  }

  // 1. Quem está chamando?
  const jwt = (req.headers.get("Authorization") ?? "")
    .replace(/^Bearer\s+/i, "")
    .trim();
  if (!jwt) {
    return reply(401, { error: "Entre no app antes de cadastrar." });
  }

  const admin = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: caller, error: callerError } = await admin.auth.getUser(jwt);
  if (callerError || !caller?.user) {
    return reply(401, { error: "Sessão inválida. Entre de novo." });
  }

  // 2. É administradora ativa?
  const { data: profile, error: profileError } = await admin
    .from("profiles")
    .select("role, active, deleted_at")
    .eq("id", caller.user.id)
    .maybeSingle();
  if (profileError) {
    return reply(500, { error: "Não foi possível conferir o perfil." });
  }
  if (
    !profile || profile.role !== "admin" || profile.active !== true ||
    profile.deleted_at !== null
  ) {
    return reply(403, { error: "Só a administradora cadastra vendedores." });
  }

  // 3. Dados do vendedor novo.
  let body: { name?: unknown; email?: unknown; password?: unknown };
  try {
    body = await req.json();
  } catch {
    return reply(400, { error: "Corpo inválido." });
  }
  const name = typeof body.name === "string" ? body.name.trim() : "";
  const email = typeof body.email === "string"
    ? body.email.trim().toLowerCase()
    : "";
  const password = typeof body.password === "string" ? body.password : "";
  if (name.length < 2 || name.length > 80) {
    return reply(400, { error: "Informe o nome (2 a 80 letras)." });
  }
  if (!emailPattern.test(email) || email.length > 254) {
    return reply(400, { error: "E-mail inválido." });
  }
  if (password.length < 8 || password.length > 72) {
    return reply(400, { error: "A senha inicial precisa de 8 a 72 caracteres." });
  }

  // 4. Usuário e perfil.
  const { data: created, error: createError } = await admin.auth.admin
    .createUser({ email, password, email_confirm: true });
  if (createError || !created?.user) {
    const exists = createError?.status === 422 ||
      /already|registered|exists/i.test(createError?.message ?? "");
    return exists
      ? reply(409, { error: "Já existe um usuário com este e-mail." })
      : reply(500, { error: "Não foi possível criar o usuário." });
  }

  const userId = created.user.id;
  const { error: insertError } = await admin
    .from("profiles")
    .insert({ id: userId, name, role: "seller", email });
  if (insertError) {
    await admin.auth.admin.deleteUser(userId);
    return reply(500, { error: "Não foi possível criar o perfil. Nada foi gravado." });
  }

  return reply(201, { id: userId });
});
