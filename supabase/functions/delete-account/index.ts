// Edge Function scaffold: delete-account
// Handles cascading user cleanup and auth.admin.deleteUser() (Phase 6).
Deno.serve(async (_req) => {
  return new Response(
    JSON.stringify({ status: 'not_implemented', function: 'delete-account' }),
    { status: 501, headers: { 'Content-Type': 'application/json' } },
  );
});
