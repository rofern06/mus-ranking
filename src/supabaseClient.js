// Minimal Supabase client factory (issue #1/#2 groundwork).
// Configuration comes from environment variables only — never hard-code the
// project URL or keys in this repo. See .env.example and docs/supabase-setup.md.
//
// The @supabase/supabase-js dependency is added with the app shell
// (issue #2/#3); this factory receives the library's createClient so the
// data layer stays testable without installing anything yet.

export function readSupabaseConfig(env) {
  const url = env?.VITE_SUPABASE_URL;
  const anonKey = env?.VITE_SUPABASE_ANON_KEY;
  if (!url || !anonKey) {
    throw new Error(
      'Missing VITE_SUPABASE_URL / VITE_SUPABASE_ANON_KEY. ' +
        'Copy .env.example to .env and fill it from Project Settings → API.',
    );
  }
  return { url, anonKey };
}

export function createSupabaseClient(createClient, env) {
  const { url, anonKey } = readSupabaseConfig(env);
  return createClient(url, anonKey, {
    auth: { persistSession: true, detectSessionInUrl: true },
  });
}
