// Edge Function scaffold: send-push-notification
// Dispatches FCM push notifications using server-side secrets (Phase 6).
Deno.serve(async (_req) => {
  return new Response(
    JSON.stringify({
      status: 'not_implemented',
      function: 'send-push-notification',
    }),
    { status: 501, headers: { 'Content-Type': 'application/json' } },
  );
});
