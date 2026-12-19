import { createClient } from '@supabase/supabase-js';

const configuredUrl = String(import.meta.env.VITE_SUPABASE_URL || '').trim().replace(/\/+$/, '');
const configuredKey = String(import.meta.env.VITE_SUPABASE_ANON_KEY || '').trim();

function isValidSupabaseUrl(value: string): boolean {
  try {
    const url = new URL(value);
    return (
      url.protocol === 'https:' &&
      (url.hostname.endsWith('.supabase.co') || url.hostname.endsWith('.supabase.in'))
    );
  } catch {
    return false;
  }
}

function isValidSupabaseKey(value: string): boolean {
  return (
    value.startsWith('sb_publishable_') ||
    value.startsWith('sb_secret_') ||
    value.startsWith('eyJ')
  );
}

export const supabaseUrl = configuredUrl;
export const supabaseAnonKey = configuredKey;

export const databaseConfigurationError = !configuredUrl
  ? 'VITE_SUPABASE_URL est absent.'
  : !isValidSupabaseUrl(configuredUrl)
    ? 'VITE_SUPABASE_URL doit être une URL HTTPS Supabase valide.'
    : !configuredKey
      ? 'VITE_SUPABASE_ANON_KEY est absent.'
      : !isValidSupabaseKey(configuredKey)
        ? 'VITE_SUPABASE_ANON_KEY doit être une clé publique Supabase valide.'
        : null;

export const isSupabaseConfigured = databaseConfigurationError === null;

export const supabase = isSupabaseConfigured
  ? createClient(supabaseUrl, supabaseAnonKey, {
      auth: {
        persistSession: true,
        autoRefreshToken: true,
        detectSessionInUrl: true,
      },
    })
  : null;

export function createEphemeralSupabaseClient() {
  if (!isSupabaseConfigured) return null;
  return createClient(supabaseUrl, supabaseAnonKey, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
      detectSessionInUrl: false,
    },
  });
}

export function supabaseRestUrl(path: string): string {
  if (!supabaseUrl) {
    throw new Error(databaseConfigurationError || 'Supabase non configuré.');
  }
  const normalizedPath = path.startsWith('/') ? path : `/${path}`;
  return `${supabaseUrl}${normalizedPath}`;
}

export function supabaseHeaders(accessToken?: string | null): Record<string, string> {
  return {
    apikey: supabaseAnonKey,
    Authorization: `Bearer ${accessToken || supabaseAnonKey}`,
  };
}

export async function getSupabaseAccessToken(): Promise<string | null> {
  if (!supabase) return null;
  try {
    const { data } = await supabase.auth.getSession();
    return data.session?.access_token || null;
  } catch {
    return null;
  }
}
