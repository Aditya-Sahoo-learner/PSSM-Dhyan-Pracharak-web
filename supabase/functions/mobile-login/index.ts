// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - SECURE MOBILE + PASSWORD LOGIN EDGE FUNCTION
// ==============================================================================
// Resolves a registered mobile number to its account email server-side using
// the Supabase service role key, signs in with Supabase Auth using the anon key,
// and returns ONLY the resulting auth session or a generic invalid-credentials
// error (preventing phone-to-email enumeration).
// ==============================================================================

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function normalizeDigits(raw: string): string {
  const digits = raw.replace(/\D/g, '');
  if (digits.length > 10 && digits.startsWith('91')) {
    return digits.slice(digits.length - 10);
  }
  return digits.length > 10 ? digits.slice(digits.length - 10) : digits;
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  if (req.method !== 'POST') {
    return new Response(
      JSON.stringify({ error: 'Method not allowed' }),
      { status: 405, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
    );
  }

  try {
    const { phone, password } = await req.json();
    const rawPhone = typeof phone === 'string' ? phone.trim() : '';
    const rawPassword = typeof password === 'string' ? password : '';

    const normalized = normalizeDigits(rawPhone);
    if (normalized.length < 10 || rawPassword.length === 0) {
      return new Response(
        JSON.stringify({ error: 'Invalid login credentials' }),
        { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
    const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';

    if (!supabaseUrl || !serviceRoleKey || !anonKey) {
      return new Response(
        JSON.stringify({ error: 'Authentication service is not configured' }),
        { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    // Look up matching profile server-side; never return email to the caller
    const { data: profiles, error: lookupError } = await adminClient
      .from('profiles')
      .select('email, phone')
      .not('phone', 'is', null)
      .ilike('phone', `%${normalized}`)
      .limit(5);

    if (lookupError || !profiles || profiles.length === 0) {
      return new Response(
        JSON.stringify({ error: 'Invalid login credentials' }),
        { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const matchedProfile = profiles.find(
      (p) => typeof p.phone === 'string' && normalizeDigits(p.phone) === normalized && typeof p.email === 'string' && p.email.includes('@'),
    );

    if (!matchedProfile?.email) {
      return new Response(
        JSON.stringify({ error: 'Invalid login credentials' }),
        { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const authClient = createClient(supabaseUrl, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: authData, error: signInError } = await authClient.auth.signInWithPassword({
      email: matchedProfile.email.trim().toLowerCase(),
      password: rawPassword,
    });

    if (signInError || !authData.session) {
      return new Response(
        JSON.stringify({ error: 'Invalid login credentials' }),
        { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    return new Response(
      JSON.stringify({
        session: {
          access_token: authData.session.access_token,
          refresh_token: authData.session.refresh_token,
          expires_in: authData.session.expires_in,
          token_type: authData.session.token_type,
        },
      }),
      { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
    );
  } catch {
    return new Response(
      JSON.stringify({ error: 'Invalid login credentials' }),
      { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
    );
  }
});
