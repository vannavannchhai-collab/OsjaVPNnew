import { test, beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import worker from '../src/index.js';

class MemoryKV {
  constructor() {
    this.store = new Map();
  }
  async get(key, opts) {
    const raw = this.store.get(key);
    if (!raw) return null;
    const data = JSON.parse(raw.value);
    if (opts?.type === 'json') return data;
    return raw.value;
  }
  async put(key, value) {
    this.store.set(key, { value });
  }
  async delete(key) {
    this.store.delete(key);
  }
}

const env = {
  TELEGRAM_BOT_TOKEN: '12345:TEST_BOT_TOKEN',
  WEBHOOK_SECRET: 'webhook-secret-xyz',
  SESSION_SECRET: 'session-secret-abc-987',
  BOT_USERNAME: 'OsjaVPNTestBot',
  TELEGRAM_GROUP_ID: '-100999',
  TELEGRAM_GROUP_URL: 'https://t.me/test_group_invite',
  OSJA_KV: new MemoryKV(),
};

let isMember = false;
const sentMessages = [];
const originalFetch = globalThis.fetch;

beforeEach(() => {
  env.OSJA_KV = new MemoryKV();
  isMember = false;
  sentMessages.length = 0;
  globalThis.fetch = async (url, init) => {
    assert.ok(String(url).startsWith('https://api.telegram.org/bot12345:TEST_BOT_TOKEN/'));
    const method = String(url).split('/').pop();
    const body = JSON.parse(init.body);
    if (method === 'getChatMember') {
      return new Response(
        JSON.stringify({
          ok: true,
          result: isMember
            ? { status: 'member', user: { id: body.user_id } }
            : { status: 'left', user: { id: body.user_id } },
        }),
        { status: 200, headers: { 'Content-Type': 'application/json' } }
      );
    }
    if (method === 'sendMessage') {
      sentMessages.push(body);
      return new Response(JSON.stringify({ ok: true, result: { message_id: 1 } }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      });
    }
    return new Response(JSON.stringify({ ok: false }), { status: 404 });
  };
});

afterEach(() => {
  globalThis.fetch = originalFetch;
});

function apiReq(path, method = 'GET', body) {
  return new Request(`https://gate.workers.dev${path}`, {
    method,
    headers: body ? { 'Content-Type': 'application/json' } : {},
    body: body ? JSON.stringify(body) : undefined,
  });
}

async function sendWebhook(payload, secret = 'webhook-secret-xyz') {
  return worker.fetch(
    new Request('https://gate.workers.dev/webhook/telegram', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Telegram-Bot-Api-Secret-Token': secret },
      body: JSON.stringify(payload),
    }),
    env
  );
}

function startMsg(nonce, userId = 555) {
  return {
    update_id: Math.floor(Math.random() * 100000),
    message: {
      message_id: 1,
      from: { id: userId, first_name: 'Dara', username: 'dara_kh' },
      chat: { id: userId, type: 'private' },
      text: `/start osja_${nonce}`,
    },
  };
}

test('Full Telegram group membership gate flow', async (t) => {
  await t.test('1. start creates nonce and bot deep link', async () => {
    const res = await worker.fetch(apiReq('/api/auth/start', 'POST'), env);
    assert.equal(res.status, 200);
    const data = await res.json();
    assert.equal(data.ok, true);
    assert.ok(data.verifyUrl.includes('https://t.me/OsjaVPNTestBot?start=osja_'));
  });

  await t.test('2. forged webhook without secret is rejected', async () => {
    const res = await sendWebhook(startMsg('forged123'), 'wrong-secret');
    assert.equal(res.status, 401);
  });

  await t.test('3. non-member cannot get session token', async () => {
    const s = await (await worker.fetch(apiReq('/api/auth/start', 'POST'), env)).json();
    await sendWebhook(startMsg(s.nonce));
    assert.ok(sentMessages.length > 0);
    assert.ok(sentMessages[0].reply_markup, 'non-member should get join group button');

    const poll = await (
      await worker.fetch(apiReq(`/api/auth/poll?nonce=${s.nonce}&key=${s.pollKey}`), env)
    ).json();
    assert.equal(poll.status, 'not_member');
    assert.equal(poll.token, undefined);

    // Wrong pollKey rejected (token cannot be stolen by another app instance).
    const wrongKey = await worker.fetch(apiReq(`/api/auth/poll?nonce=${s.nonce}&key=wrong`), env);
    assert.equal(wrongKey.status, 403);
  });

  await t.test('4. user joins group -> bot /start -> poll returns signed token', async () => {
    const s = await (await worker.fetch(apiReq('/api/auth/start', 'POST'), env)).json();
    // User sends /start while not member
    await sendWebhook(startMsg(s.nonce, 777));
    // User joins group, and presses /start again (or app triggers live check)
    isMember = true;
    await sendWebhook(startMsg(s.nonce, 777));

    const poll = await (
      await worker.fetch(apiReq(`/api/auth/poll?nonce=${s.nonce}&key=${s.pollKey}`), env)
    ).json();
    assert.equal(poll.status, 'ok');
    assert.ok(poll.token.includes('.'));
    assert.equal(poll.user.username, 'dara_kh');

    // Token verifies while still member.
    const v1 = await (await worker.fetch(apiReq('/api/auth/verify', 'POST', { token: poll.token }), env)).json();
    assert.equal(v1.ok, true);

    // User leaves group -> webhook chat_member updates cache immediately + verify fails.
    await sendWebhook({
      update_id: 999,
      chat_member: {
        chat: { id: -100999 },
        new_chat_member: { status: 'left', user: { id: 777 } },
      },
    });
    // Force cache miss by deleting KV entry so verify does a live Telegram call.
    await env.OSJA_KV.delete('member:777');
    isMember = false;
    const v2Res = await worker.fetch(apiReq('/api/auth/verify', 'POST', { token: v1.token }), env);
    assert.equal(v2Res.status, 403);
  });

  await t.test('5. live check in poll unlocks user after joining without pressing /start twice', async () => {
    const s = await (await worker.fetch(apiReq('/api/auth/start', 'POST'), env)).json();
    // User sends /start first while NOT member -> entry records user info.
    await sendWebhook(startMsg(s.nonce, 888));
    let poll = await (
      await worker.fetch(apiReq(`/api/auth/poll?nonce=${s.nonce}&key=${s.pollKey}`), env)
    ).json();
    assert.equal(poll.status, 'not_member');

    // Now user joins group inside Telegram.
    // a) Manual "Check Now" immediately verifies membership with zero delay.
    isMember = true;
    let check = await (
      await worker.fetch(apiReq('/api/auth/check-now', 'POST', { nonce: s.nonce, key: s.pollKey }), env)
    ).json();
    assert.equal(check.status, 'ok');
    assert.ok(check.token);

    // b) Also test background live=1 auto-poll after throttle window using a fresh user.
    isMember = false;
    const s2 = await (await worker.fetch(apiReq('/api/auth/start', 'POST'), env)).json();
    await sendWebhook(startMsg(s2.nonce, 999));
    isMember = true;
    const realNow = Date.now;
    Date.now = () => realNow() + 6000;
    try {
      const autoPoll = await (
        await worker.fetch(apiReq(`/api/auth/poll?nonce=${s2.nonce}&key=${s2.pollKey}&live=1`), env)
      ).json();
      assert.equal(autoPoll.status, 'ok');
      assert.ok(autoPoll.token);
    } finally {
      Date.now = realNow;
    }
  });
});
