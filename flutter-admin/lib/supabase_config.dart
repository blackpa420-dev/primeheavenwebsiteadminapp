// Prime Heaven Admin — Supabase connection.
// The publishable (anon) key is public by design: it only reaches what the
// database's Row Level Security allows. The project currently runs the
// no-auth policies (rls-noauth.sql), so anyone holding the app + this key
// can read/change shop data — the same exposure the web Admin App already
// has. NEVER put the secret (service_role) key here.
class SupabaseConfig {
  static const String url = 'https://hdozybedowpfjbwwyynk.supabase.co';
  static const String anonKey = 'sb_publishable_WBoHImuRdu-ARdDPxkzLIw_S0BNCcKB';
}
