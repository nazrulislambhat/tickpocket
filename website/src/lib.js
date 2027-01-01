// Public client values: the database only lets this key add an address, never read one.
const SUPABASE_URL = import.meta.env.VITE_SUPABASE_URL ?? 'https://zubloqneuqllntpllfod.supabase.co';
const SUPABASE_KEY =
  import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY ?? 'sb_publishable_4lO2zHdQQW02DZOZOJlmUA_HxXKsZ8O';

export const SITE_URL = 'https://tickpocket.com';

export const looksLikeEmail = (value) => /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(value.trim());

/** Saves an address for the one launch email. Joining twice gives the same answer. */
export async function joinLaunchList(email) {
  const response = await fetch(`${SUPABASE_URL}/rest/v1/rpc/join_launch_list`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', apikey: SUPABASE_KEY },
    body: JSON.stringify({ address: email.trim() }),
    signal: AbortSignal.timeout(12000),
  });
  if (!response.ok) throw new Error(`Launch list answered ${response.status}`);
}
