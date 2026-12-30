// Edge Function: send-push-notification
// Receives a Supabase Database Webhook for INSERT on `public.notifications`
// and dispatches FCM HTTP v1 push notifications to the recipient's devices.
//
// Required secrets:
// - SUPABASE_URL
// - SUPABASE_SERVICE_ROLE_KEY
// - FCM_SERVICE_ACCOUNT_JSON (Firebase service account JSON string)
// - PUSH_WEBHOOK_SECRET (optional shared header secret `x-webhook-secret`)
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

interface NotificationRow {
  id: string;
  recipient_id: string;
  type: 'message' | 'contact' | 'group' | 'reaction';
  payload?: Record<string, unknown>;
}

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

function base64UrlEncode(data: Uint8Array | string): string {
  const bytes = typeof data === 'string' ? new TextEncoder().encode(data) : data;
  let binary = '';
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const cleaned = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, '')
    .replace(/-----END PRIVATE KEY-----/, '')
    .replace(/\s+/g, '');
  const binary = atob(cleaned);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes.buffer;
}

async function getFcmAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claim = base64UrlEncode(
    JSON.stringify({
      iss: sa.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    }),
  );
  const unsigned = `${header}.${claim}`;
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToArrayBuffer(sa.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign(
      'RSASSA-PKCS1-v1_5',
      key,
      new TextEncoder().encode(unsigned),
    ),
  );
  const assertion = `${unsigned}.${base64UrlEncode(sig)}`;

  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  if (!res.ok) {
    throw new Error(`FCM OAuth failed: ${res.status}`);
  }
  const json = (await res.json()) as { access_token: string };
  return json.access_token;
}

function buildContent(record: NotificationRow): {
  title: string;
  body: string;
  route: string;
} {
  const p = record.payload ?? {};
  const convId = typeof p.conversation_id === 'string' ? p.conversation_id : '';
  switch (record.type) {
    case 'message':
      return {
        title: String(p.title ?? p.sender_name ?? 'New message'),
        body: `${p.sender_name ?? 'Someone'}: ${p.preview ?? 'Sent a note'}`,
        route: convId ? `/conversations/${convId}` : '/notifications',
      };
    case 'contact':
      return {
        title: 'New friend request',
        body: `${p.requester_name ?? 'Someone'} wants to connect with you`,
        route: '/notifications',
      };
    case 'group':
      return {
        title: 'Added to a circle',
        body: `${p.actor_name ?? 'A friend'} added you to ${p.title ?? 'a circle'}`,
        route: convId ? `/conversations/${convId}` : '/notifications',
      };
    default:
      return {
        title: 'New activity',
        body: 'Open yappp to check your latest update.',
        route: '/notifications',
      };
  }
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const webhookSecret = Deno.env.get('PUSH_WEBHOOK_SECRET');
  if (webhookSecret && req.headers.get('x-webhook-secret') !== webhookSecret) {
    return new Response(JSON.stringify({ error: 'Forbidden' }), {
      status: 403,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const saRaw = Deno.env.get('FCM_SERVICE_ACCOUNT_JSON');
  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  if (!saRaw || !supabaseUrl || !serviceKey) {
    return new Response(
      JSON.stringify({ status: 'skipped', reason: 'missing_secrets' }),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }

  const payload = (await req.json().catch(() => ({}))) as {
    record?: NotificationRow;
  };
  const record = payload.record;
  if (!record?.recipient_id) {
    return new Response(JSON.stringify({ error: 'Missing record' }), {
      status: 400,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const admin = createClient(supabaseUrl, serviceKey);
  const { data: devices } = await admin
    .from('user_devices')
    .select('push_token')
    .eq('user_id', record.recipient_id);

  const tokens = (devices ?? [])
    .map((d) => String(d.push_token ?? ''))
    .filter(Boolean);
  if (tokens.length === 0) {
    return new Response(JSON.stringify({ status: 'no_devices' }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const sa = JSON.parse(saRaw) as ServiceAccount;
  const accessToken = await getFcmAccessToken(sa);
  const content = buildContent(record);
  const fcmUrl = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;

  const staleTokens: string[] = [];
  let sent = 0;

  for (const token of tokens) {
    const res = await fetch(fcmUrl, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        message: {
          token,
          notification: {
            title: content.title,
            body: content.body,
          },
          data: {
            type: record.type,
            notification_id: record.id,
            route: content.route,
          },
          android: {
            priority: 'HIGH',
            notification: {
              channel_id: 'yappp_messages',
            },
          },
        },
      }),
    });

    if (res.ok) {
      sent++;
    } else if (res.status === 404 || res.status === 410) {
      staleTokens.push(token);
    }
  }

  if (staleTokens.length > 0) {
    await admin.from('user_devices').delete().in('push_token', staleTokens);
  }

  return new Response(
    JSON.stringify({ status: 'sent', sent, pruned: staleTokens.length }),
    { status: 200, headers: { 'Content-Type': 'application/json' } },
  );
});
