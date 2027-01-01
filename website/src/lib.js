// Public client values: the database only answers the few requests below with this key.
const SUPABASE_URL = import.meta.env.VITE_SUPABASE_URL ?? 'https://zubloqneuqllntpllfod.supabase.co';
const SUPABASE_KEY =
  import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY ?? 'sb_publishable_4lO2zHdQQW02DZOZOJlmUA_HxXKsZ8O';

export const SITE_URL = 'https://tickpocket.com';

async function call(name, body) {
  const response = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${name}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', apikey: SUPABASE_KEY },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(12000),
  });
  if (!response.ok) throw new Error(`${name} answered ${response.status}`);
  const text = await response.text();
  return text ? JSON.parse(text) : null;
}

export const looksLikeEmail = (value) => /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(value.trim());

/** Saves an address for the one launch email. Joining twice gives the same answer. */
export const joinLaunchList = (email) => call('join_launch_list', { address: email.trim() });

const VOTER = 'tickpocket-voter';
let voter;

/** A random number kept in this browser, so one browser has one vote per idea. */
function voterId({ create }) {
  if (voter) return voter;
  try {
    voter = localStorage.getItem(VOTER) ?? undefined;
  } catch {
    // Storage is blocked. The number then lasts until the page closes.
  }
  if (!voter && create) {
    voter = crypto.randomUUID();
    try {
      localStorage.setItem(VOTER, voter);
    } catch {
      // As above.
    }
  }
  return voter ?? null;
}

export const listIdeas = () => call('list_ideas', { voter_id: voterId({ create: false }) });
export const voteIdea = (idea, wanted) =>
  call('vote_idea', { idea, voter_id: voterId({ create: true }), wanted });
export const suggestIdea = (title, details) =>
  call('suggest_idea', { idea_title: title, idea_details: details });
