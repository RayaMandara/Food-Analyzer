import { createClient, SupabaseClient, User } from 'npm:@supabase/supabase-js@2';

// Service-role client (bypasses RLS — we always filter by user_id explicitly).
export const supabaseAdmin: SupabaseClient = createClient(
  Deno.env.get('SUPABASE_URL') ?? '',
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
);

/// Resolves the authenticated user from the request's Authorization header.
export async function getUser(req: Request): Promise<User | null> {
  const auth = req.headers.get('Authorization');
  if (!auth) return null;
  const token = auth.replace(/^Bearer\s+/i, '');
  const { data, error } = await supabaseAdmin.auth.getUser(token);
  if (error) return null;
  return data.user;
}
