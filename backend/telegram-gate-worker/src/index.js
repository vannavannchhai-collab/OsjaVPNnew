/**
 * OsjaVPN Telegram Group Gate — Cloudflare Worker
 *
 * Security model:
 * - Telegram Bot Token never ships inside the APK/IPA. It stays in Worker secrets.
 * - Users prove ownership of their Telegram account via bot deep-link `/start osja_<nonce>`.
 * - Membership is verified via Telegram `getChatMember` and refreshed via `chat_member` webhook events.
 * - Session tokens are HMAC-SHA256 signed with expiry (7 days), and membership is re-checked on verify.
 */

const SESSION_TTL_MS = 7 * 24 * 60 * 60 * 1000; // 7 days
const NONCE_TTL_SECONDS = 1800; // 30 minutes
const MEMBER_CACHE_TTL_SECONDS = 300; // KV TTL
const MEMBER_CACHE_FRESH_MS = 60 * 1000; // 60s in-app freshness window

function randomHex(bytes) {
  const arr = new Uint8Array(bytes);
  crypto.getRandomValues(arr);
  return Array.from(arr, (b) => b.toString(16).padStart(2, '0')).join('');
}

function bytesToBase64Url(bytes) {
  let bin = '';
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

function base64UrlToBytes(str) {
  const pad = '='.repeat((4 - (str.length % 4)) % 4);
  const bin = atob(str.replace(/-/g, '+').replace(/_/g, '/') + pad);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function jsonResponse(data, status = 200, cors = false) {
  const headers = {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
  };
  if (cors) {
    headers['Access-Control-Allow-Origin'] = '*';
    headers['Access-Control-Allow-Methods'] = 'GET, POST, OPTIONS';
    headers['Access-Control-Allow-Headers'] = 'Content-Type';
  }
  return new Response(JSON.stringify(data), { status, headers });
}

async function hmacKey(secret) {
  return crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign', 'verify']
  );
}

async function signToken(payloadObj, secret) {
  const body = bytesToBase64Url(new TextEncoder().encode(JSON.stringify(payloadObj)));
  const key = await hmacKey(secret);
  const sig = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(body));
  return `${body}.${bytesToBase64Url(new Uint8Array(sig))}`;
}

async function verifyTokenSignature(token, secret) {
  if (typeof token !== 'string' || !token.includes('.')) return null;
  const parts = token.split('.');
  if (parts.length !== 2) return null;
  try {
    const key = await hmacKey(secret);
    const ok = await crypto.subtle.verify(
      'HMAC',
      key,
      base64UrlToBytes(parts[1]),
      new TextEncoder().encode(parts[0])
    );
    if (!ok) return null;
    const payload = JSON.parse(new TextDecoder().decode(base64UrlToBytes(parts[0])));
    if (!payload || !payload.uid || typeof payload.exp !== 'number') return null;
    if (Date.now() > payload.exp) return null;
    return payload;
  } catch {
    return null;
  }
}

function isActiveMemberStatus(status, isMemberFlag) {
  if (status === 'creator' || status === 'administrator' || status === 'member') return true;
  if (status === 'restricted') return !!isMemberFlag;
  return false;
}

function publicUser(u) {
  if (!u) return null;
  return {
    id: u.id,
    first_name: u.first_name || '',
    username: u.username || '',
  };
}

async function tgCall(env, method, payload) {
  const resp = await fetch(`https://api.telegram.org/bot${env.TELEGRAM_BOT_TOKEN}/${method}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });
  const data = await resp.json().catch(() => ({ ok: false }));
  if (!resp.ok || !data.ok) {
    const err = new Error(data.description || `Telegram ${method} HTTP ${resp.status}`);
    err.telegramStatus = resp.status;
    err.errorCode = data.error_code;
    throw err;
  }
  return data.result;
}

async function getMembership(env, userId) {
  try {
    const member = await tgCall(env, 'getChatMember', {
      chat_id: env.TELEGRAM_GROUP_ID,
      user_id: Number(userId),
    });
    return isActiveMemberStatus(member.status, member.is_member);
  } catch (e) {
    if (e.errorCode === 400) return false;
    throw e;
  }
}

async function setCachedMembership(env, userId, isMember) {
  if (!env.OSJA_KV) return;
  await env.OSJA_KV.put(
    `member:${userId}`,
    JSON.stringify({ isMember, checkedAt: Date.now() }),
    { expirationTtl: MEMBER_CACHE_TTL_SECONDS }
  );
}

async function loadNonceEntry(env, nonce) {
  if (!env.OSJA_KV) return null;
  if (!nonce || typeof nonce !== 'string' || !/^[A-Za-z0-9_-]{6,64}$/.test(nonce)) return null;
  return env.OSJA_KV.get(`nonce:${nonce}`, { type: 'json' });
}

async function saveNonceEntry(env, nonce, entry) {
  if (!env.OSJA_KV) return;
  await env.OSJA_KV.put(`nonce:${nonce}`, JSON.stringify(entry), {
    expirationTtl: NONCE_TTL_SECONDS,
  });
}

async function issueSession(env, user) {
  if (!env.SESSION_SECRET) {
    throw new Error('MISSING_SESSION_SECRET');
  }
  return signToken(
    {
      uid: Number(user.id),
      firstName: user.first_name || '',
      username: user.username || '',
      exp: Date.now() + SESSION_TTL_MS,
    },
    env.SESSION_SECRET
  );
}

async function buildPollResponse(env, nonce, entry) {
  if (entry.status === 'ok' && entry.user) {
    if (!entry.token) {
      entry.token = await issueSession(env, entry.user);
      await saveNonceEntry(env, nonce, entry);
    }
    return {
      ok: true,
      status: 'ok',
      token: entry.token,
      user: publicUser(entry.user),
    };
  }
  if (entry.status === 'not_member') {
    return {
      ok: true,
      status: 'not_member',
      user: publicUser(entry.user),
    };
  }
  return { ok: true, status: 'pending' };
}

function kvKeyMatches(entry, key) {
  return typeof key === 'string' && entry && entry.pollKey && entry.pollKey === key;
}

async function handleWebhook(request, env) {
  const expectedSecret = env.WEBHOOK_SECRET || '';
  if (!expectedSecret || request.headers.get('X-Telegram-Bot-Api-Secret-Token') !== expectedSecret) {
    return jsonResponse({ ok: false, error: 'UNAUTHORIZED' }, 401);
  }

  const update = await request.json().catch(() => null);
  if (!update || typeof update !== 'object') {
    return jsonResponse({ ok: true });
  }

  // 1. Instant revocation when a user leaves/is kicked from the group.
  const chatMemberUpdate = update.chat_member;
  if (chatMemberUpdate && String(chatMemberUpdate.chat?.id) === String(env.TELEGRAM_GROUP_ID)) {
    const um = chatMemberUpdate.new_chat_member;
    if (um?.user?.id) {
      const active = isActiveMemberStatus(um.status, um.is_member);
      await setCachedMembership(env, um.user.id, active);
    }
    return jsonResponse({ ok: true });
  }

  const message = update.message;
  if (!message || typeof message.text !== 'string') {
    return jsonResponse({ ok: true });
  }

  const text = message.text.trim();
  if (!text.startsWith('/start')) {
    return jsonResponse({ ok: true });
  }

  const from = message.from;
  if (!from?.id) return jsonResponse({ ok: true });

  // ចាប់ osja_<nonce> ឱ្យបានទោះមាន @botname ឬដកឃ្លាលើសក៏ដោយ
  const startMatch = text.match(/^\/start(?:@[A-Za-z0-9_]+)?(?:\s+(.+))?$/s);
  const payloadArg = startMatch?.[1]?.trim() || '';
  const match = payloadArg.match(/^osja_([A-Za-z0-9_-]+)/);
  const nonce = match ? match[1] : null;
  const groupUrl = env.TELEGRAM_GROUP_URL || 'https://t.me/';

  let isMember = false;
  try {
    isMember = await getMembership(env, from.id);
  } catch (e) {
    try {
      await tgCall(env, 'sendMessage', {
        chat_id: from.id,
        text: `មានបញ្ហាក្នុងការផ្ទៀងផ្ទាត់គ្រុប Telegram (${e.message})។ សូមពិនិត្យថា Bot ត្រូវបានដាក់ជា Admin ក្នុងគ្រុប និង TELEGRAM_GROUP_ID ត្រឹមត្រូវ។`,
      });
    } catch {}
    return jsonResponse({ ok: true });
  }

  await setCachedMembership(env, from.id, isMember);

  let nonceSaved = false;
  if (nonce) {
    const entry = await loadNonceEntry(env, nonce);
    if (entry) {
      entry.status = isMember ? 'ok' : 'not_member';
      entry.user = { id: from.id, first_name: from.first_name || '', username: from.username || '' };
      entry.lastChecked = Date.now();
      entry.token = null;
      await saveNonceEntry(env, nonce, entry);
      nonceSaved = true;
    }
  }

  try {
    if (isMember) {
      const note = !nonce
        ? '\n\n⚠️ មិនមានកូដភ្ជាប់ App (osja_...) ទេ។ សូមចុច "បើក Bot ផ្ទៀងផ្ទាត់" ចេញពីកម្មវិធី OsjaVPN ផ្ទាល់ រួចចុច START។'
        : !nonceSaved
        ? '\n\n⚠️ កូដ Session ផុតកំណត់ ឬរកមិនឃើញក្នុង Server។ សូមត្រឡប់ទៅ App ចុច "បើក Bot ផ្ទៀងផ្ទាត់" ម្ដងទៀត។'
        : '\n\nសូមត្រលប់ទៅកម្មវិធី OsjaVPN វាបើកដំណើរការដោយស្វ័យប្រវត្តិ។ បើមិនទាន់បើក សូមចុច "ពិនិត្យឡើងវិញឥឡូវនេះ"។';

      await tgCall(env, 'sendMessage', {
        chat_id: from.id,
        text: `✅ សូមអបអរ! អ្នកបានចូលគ្រុប OsjaVPN រួចរាល់។${note}`,
      });
    } else {
      await tgCall(env, 'sendMessage', {
        chat_id: from.id,
        text: '⚠️ អ្នកមិនទាន់ចូលគ្រុប Telegram របស់ OsjaVPN នៅឡើយទេ។\n\nសូមចុចចូលគ្រុបតាមប៊ូតុងខាងក្រោម រួចត្រឡប់មកកម្មវិធី ហើយចុច "ពិនិត្យឡើងវិញឥឡូវនេះ" ឬចុច START ម្ដងទៀតនៅទីនេះ។',
        reply_markup: {
          inline_keyboard: [[{ text: 'ចូលគ្រុប Telegram', url: groupUrl }]],
        },
      });
    }
  } catch {
    // Ignore reply errors (e.g. user blocked bot); nonce status already saved.
  }

  return jsonResponse({ ok: true });
}

export default {
  async fetch(request, env) {
    try {
      const url = new URL(request.url);
      const path = url.pathname;
      const isApi = path.startsWith('/api/');

      if (request.method === 'OPTIONS' && isApi) {
        return jsonResponse({ ok: true }, 204, true);
      }

      if (request.method === 'GET' && (path === '/' || path === '/api/health')) {
        return jsonResponse(
          {
            ok: true,
            service: 'OsjaVPN Gate',
            botUsername: env.BOT_USERNAME || '',
            hasKV: !!env.OSJA_KV,
            hasBotToken: !!env.TELEGRAM_BOT_TOKEN,
            hasWebhookSecret: !!env.WEBHOOK_SECRET,
            hasGroupId: !!env.TELEGRAM_GROUP_ID,
            hasSessionSecret: !!env.SESSION_SECRET,
          },
          200,
          true
        );
      }

      if (request.method === 'POST' && path === '/api/auth/start') {
        if (!env.OSJA_KV) {
          return jsonResponse({ ok: false, error: 'MISSING_OSJA_KV_BINDING' }, 500, true);
        }
        const nonce = randomHex(16);
        const pollKey = randomHex(24);
        await env.OSJA_KV.put(
          `nonce:${nonce}`,
          JSON.stringify({
            pollKey,
            status: 'started',
            user: null,
            token: null,
            createdAt: Date.now(),
            lastChecked: 0,
          }),
          { expirationTtl: NONCE_TTL_SECONDS }
        );
        const botUser = (env.BOT_USERNAME || '').replace(/^@/, '');
        return jsonResponse(
          {
            ok: true,
            nonce,
            pollKey,
            verifyUrl: `https://t.me/${botUser}?start=osja_${nonce}`,
            groupUrl: env.TELEGRAM_GROUP_URL || '',
          },
          200,
          true
        );
      }

      if (request.method === 'GET' && path === '/api/auth/poll') {
        const nonce = url.searchParams.get('nonce') || '';
        const key = url.searchParams.get('key') || '';
        const live = url.searchParams.get('live') === '1';

        const entry = await loadNonceEntry(env, nonce);
        if (!entry) return jsonResponse({ ok: false, status: 'expired' }, 404, true);
        if (!kvKeyMatches(entry, key)) {
          return jsonResponse({ ok: false, error: 'FORBIDDEN' }, 403, true);
        }

        if (live && entry.user?.id && Date.now() - (entry.lastChecked || 0) > 5000) {
          try {
            const memberNow = await getMembership(env, entry.user.id);
            entry.status = memberNow ? 'ok' : 'not_member';
            entry.lastChecked = Date.now();
            if (!memberNow) entry.token = null;
            await saveNonceEntry(env, nonce, entry);
          } catch {}
        }

        const out = await buildPollResponse(env, nonce, entry);
        return jsonResponse(out, 200, true);
      }

      if (request.method === 'POST' && path === '/api/auth/check-now') {
        const body = await request.json().catch(() => ({}));
        const entry = await loadNonceEntry(env, body.nonce || '');
        if (!entry) return jsonResponse({ ok: false, status: 'expired' }, 404, true);
        if (!kvKeyMatches(entry, body.key)) {
          return jsonResponse({ ok: false, error: 'FORBIDDEN' }, 403, true);
        }

        if (entry.user?.id) {
          try {
            const memberNow = await getMembership(env, entry.user.id);
            entry.status = memberNow ? 'ok' : 'not_member';
            entry.lastChecked = Date.now();
            if (!memberNow) entry.token = null;
            await saveNonceEntry(env, body.nonce, entry);
            await setCachedMembership(env, entry.user.id, memberNow);
          } catch (e) {
            return jsonResponse({ ok: false, error: 'TELEGRAM_UNREACHABLE', detail: e.message }, 503, true);
          }
        }

        const out = await buildPollResponse(env, body.nonce, entry);
        return jsonResponse(out, 200, true);
      }

      if (request.method === 'POST' && path === '/api/auth/verify') {
        const body = await request.json().catch(() => ({}));
        const payload = await verifyTokenSignature(body.token || '', env.SESSION_SECRET);
        if (!payload) {
          return jsonResponse({ ok: false, error: 'INVALID_OR_EXPIRED_TOKEN' }, 401, true);
        }

        let member = null;
        const cachedRaw = env.OSJA_KV
          ? await env.OSJA_KV.get(`member:${payload.uid}`, { type: 'json' })
          : null;
        if (cachedRaw && Date.now() - cachedRaw.checkedAt < MEMBER_CACHE_FRESH_MS) {
          member = cachedRaw.isMember;
        } else {
          try {
            member = await getMembership(env, payload.uid);
            await setCachedMembership(env, payload.uid, member);
          } catch {
            return jsonResponse({ ok: false, error: 'TELEGRAM_UNREACHABLE' }, 503, true);
          }
        }

        if (!member) {
          return jsonResponse({ ok: false, error: 'NOT_GROUP_MEMBER' }, 403, true);
        }

        const user = { id: payload.uid, first_name: payload.firstName, username: payload.username };
        const freshToken = await issueSession(env, user);
        return jsonResponse({ ok: true, token: freshToken, user: publicUser(user) }, 200, true);
      }

      if (request.method === 'POST' && path === '/webhook/telegram') {
        return handleWebhook(request, env);
      }

      return jsonResponse({ ok: false, error: 'NOT_FOUND' }, 404, isApi);
    } catch (err) {
      return jsonResponse({ ok: false, error: 'INTERNAL_ERROR', detail: String(err?.message || err) }, 500);
    }
  },
};
