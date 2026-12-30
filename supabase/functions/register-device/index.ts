// Edge Function scaffold: register-device
// Registers or rotates a user's push notification token (Phase 6).
Deno.serve(async (_req) => {
  return new Response(
    JSON.stringify({ status: 'not_implemented', function: 'register-device' }),
    { status: 501, headers: { 'Content-Type': 'application/json' } },
  );
});
