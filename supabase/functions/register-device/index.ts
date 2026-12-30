// Edge Function: register-device
// Registers or refreshes an authenticated user's FCM push token in `user_devices`.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

interface RegisterDevicePayload {
  token?: string;
  platform?: 'android' | 'ios' | 'web';
  device_name?: string;
  action?: 'register' | 'remove';
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const authHeader = req.headers.get('Authorization') ?? '';
  const jwt = authHeader.replace(/^Bearer\s+/i, '');

  if (!supabaseUrl || !serviceKey || !jwt) {
    return new Response(JSON.stringify({ error: 'Unauthorized' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const admin = createClient(supabaseUrl, serviceKey);
  const { data: userData, error: userError } = await admin.auth.getUser(jwt);
  if (userError || !userData.user) {
    return new Response(JSON.stringify({ error: 'Invalid session' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const body = (await req.json().catch(() => ({}))) as RegisterDevicePayload;
  const token = (body.token ?? '').trim();
  if (!token) {
    return new Response(JSON.stringify({ error: 'Missing device token' }), {
      status: 400,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  if (body.action === 'remove') {
    await admin
      .from('user_devices')
      .delete()
      .eq('user_id', userData.user.id)
      .eq('push_token', token);
    return new Response(JSON.stringify({ status: 'removed' }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const { error } = await admin.from('user_devices').upsert(
    {
      user_id: userData.user.id,
      push_token: token,
      platform: body.platform ?? 'android',
      device_name: body.device_name ?? null,
      last_active_at: new Date().toISOString(),
    },
    { onConflict: 'push_token' },
  );

  if (error) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  return new Response(JSON.stringify({ status: 'registered' }), {
    status: 200,
    headers: { 'Content-Type': 'application/json' },
  });
});
