const assert = require("node:assert/strict");
const { mkdtempSync, rmdirSync, unlinkSync, writeFileSync } = require("node:fs");
const { tmpdir } = require("node:os");
const { join } = require("node:path");
const test = require("node:test");

test("caption callable validates input, rotates credentials and respects shared limits", async (t) => {
  const originalFetch = global.fetch;
  const originalNow = Date.now;
  const envNames = Object.keys(process.env).filter((name) => /^GROQ_API_KEY_\d+$/.test(name));
  const previousKeys = envNames.map((name) => process.env[name]);
  const previousFile = process.env.GROQ_API_KEYS_FILE;
  const directory = mkdtempSync(join(tmpdir(), "meme-caption-"));
  const configFile = join(directory, ".env.json");
  t.after(() => {
    global.fetch = originalFetch;
    Date.now = originalNow;
    envNames.forEach((name, index) => { process.env[name] = previousKeys[index]; });
    if (previousFile === undefined) delete process.env.GROQ_API_KEYS_FILE;
    else process.env.GROQ_API_KEYS_FILE = previousFile;
    unlinkSync(configFile);
    rmdirSync(directory);
  });
  const keys = ["fixture-revoked", "fixture-primary", "fixture-secondary"];
  envNames.forEach((name) => { delete process.env[name]; });
  writeFileSync(configFile, "\uFEFF" + JSON.stringify({
    GROQ_API_KEYS: [` ${keys[0]} `, "", ...keys],
  }));
  process.env.GROQ_API_KEYS_FILE = configFile;
  const render = require("../index").suggestCaption.run;
  const payload = {
    image: Buffer.from([255, 216, 255, 0, 255, 217]).toString("base64"),
    draft: "Cà phê buổi sáng",
    category: "Ăn uống",
    examples: ["Coffee is therapy"],
    recent: ["Nạp năng lượng"],
    language: "vi",
  };
  let now = 100000;
  Date.now = () => now;
  let uid = 0;
  const run = (data = payload) => render(data, { auth: { uid: `user-${++uid}` } });
  const reply = (content) => Response.json({ choices: [{ message: { content } }] });
  const calls = [];
  let respond = () => { throw new Error("Unexpected call"); };
  global.fetch = async (url, options) => {
    assert.equal(url, "https://api.groq.com/openai/v1/chat/completions");
    const key = options.headers.Authorization.slice("Bearer ".length);
    calls.push(key);
    return respond(key, JSON.parse(options.body));
  };

  const failed = { status: "failed" };
  const unavailable = { status: "pool_unavailable" };
  const generated = (caption) => ({ status: "generated", caption });
  await assert.rejects(render(payload, {}), { code: "unauthenticated" });
  assert.deepEqual(await run({ image: "invalid" }), failed);
  assert.deepEqual(await run({}), failed);
  assert.deepEqual(calls, []);

  respond = (key, body) => {
    assert.equal(body.model, "qwen/qwen3.8-27b");
    assert.deepEqual(JSON.parse(body.messages[1].content[0].text), {
      category: payload.category, draft: payload.draft,
      recent: payload.recent, examples: payload.examples,
    });
    assert.equal(body.messages[1].content[1].image_url.url, `data:image/jpeg;base64,${payload.image}`);
    return key === keys[0] ? Response.json({}, { status: 401 }) : reply("Cà phê bật công tắc ngày mới");
  };
  assert.deepEqual(await run(), generated("Cà phê bật công tắc ngày mới"));
  assert.deepEqual(calls.splice(0), keys.slice(0, 2));

  respond = (key) => {
    if (key === keys[2]) throw new TypeError("offline");
    return reply("Sáng nay chạy bằng cà phê");
  };
  assert.deepEqual(await run(), generated("Sáng nay chạy bằng cà phê"));
  assert.deepEqual(calls.splice(0), [keys[2], keys[1]]);
  respond = () => Response.json({}, { status: 503 });
  assert.deepEqual(await run(), failed);
  assert.deepEqual(calls.splice(0), [keys[2], keys[1]]);

  respond = () => reply("Nạp năng lượng!");
  assert.deepEqual(await run(), failed);
  assert.deepEqual(calls.splice(0), [keys[2], keys[1]]);

  respond = (_, body) => {
    assert.equal(body.messages[1].content.length, 1);
    assert.equal(JSON.parse(body.messages[1].content[0].text).draft, "");
    return reply("Ăn ngon là vui rồi");
  };
  assert.deepEqual(await run({ category: "Ăn uống" }), generated("Ăn ngon là vui rồi"));
  assert.deepEqual(calls.splice(0), [keys[2]]);

  respond = () => Response.json({}, { status: 429, headers: { "retry-after": "30" } });
  assert.deepEqual(await run(), unavailable);
  assert.deepEqual(await run(), unavailable);
  assert.deepEqual(calls.splice(0), [keys[1]]);
  now += 31000;

  respond = () => Response.json({ error: { code: "blocked_api_access" } }, { status: 400 });
  assert.deepEqual(await run(), unavailable);
  assert.deepEqual(calls.splice(0), [keys[1]]);
  now += 61000;

  respond = () => Response.json({}, { status: 401 });
  assert.deepEqual(await run(), unavailable);
  assert.deepEqual(calls.splice(0), keys.slice(1));

  now += 301000;
  respond = (_, body) => {
    const parts = body.messages[1].content;
    assert.equal(parts.length, 1);
    assert.deepEqual(JSON.parse(parts[0].text), {
      category: "", draft: payload.draft, recent: [], examples: [],
    });
    return reply("Buổi sáng có cà phê là vào guồng");
  };
  assert.deepEqual(await run({ draft: payload.draft }), generated("Buổi sáng có cà phê là vào guồng"));
  assert.deepEqual(calls, [keys[0]]);
});
