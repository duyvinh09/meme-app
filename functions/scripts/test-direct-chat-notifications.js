const assert = require("node:assert/strict");
const { readFileSync } = require("node:fs");
const { createRequire } = require("node:module");
const { resolve } = require("node:path");
const test = require("node:test");
const { runInNewContext } = require("node:vm");

test("direct chat sends one push only when the recipient allows it", async () => {
  const participants = ["receiver", "sender"];
  let chat = { participants };
  const users = { sender: { name: "Sender" }, receiver: { fcmTokens: ["test-registration"] } };
  const deliveries = [];
  const admin = {
    initializeApp() {},
    firestore: () => ({
      collection: (collection) => ({
        doc: (id) => ({ get: async () => ({ data: () => collection === "chats" ? chat : users[id] }) }),
      }),
    }),
    messaging: () => ({ sendEachForMulticast: async (payload) => {
      deliveries.push(payload);
      return { responses: [{ success: true }] };
    } }),
  };
  const filename = resolve(__dirname, "../index.js");
  const load = createRequire(filename);
  const exports = {};
  runInNewContext(readFileSync(filename, "utf8"), {
    exports,
    require: (name) => name === "firebase-admin" ? admin : load(name),
  }, { filename });

  async function send(messageId) {
    const message = { senderId: "sender", receiverId: "receiver", text: "Test", type: "text" };
    await exports.onChatMessageCreated.run({ data: () => message }, {
      params: { chatId: "receiver_sender", messageId },
    });
  }

  await send("first");
  assert.equal(deliveries.length, 1);
  assert.equal(deliveries[0].data.messageId, "first");
  assert.equal(deliveries[0].data.receiverUid, "receiver");
  assert.equal(deliveries[0].android.notification.channelId, "chat_messages_channel_v4");
  assert.equal(deliveries[0].android.notification.sound, "meme_sound");
  assert.equal(deliveries[0].apns.payload.aps.sound, "default");

  chat = { participants, mutedBy: ["receiver"] };
  await send("legacy-mute");
  chat = { participants, mutedUntil: { receiver: null } };
  await send("indefinite-mute");
  chat = { participants, mutedUntil: { receiver: { toMillis: () => Date.now() + 60000 } } };
  await send("timed-mute");
  chat = { participants: ["somebody-else", "sender"] };
  await send("not-a-member");
  assert.equal(deliveries.length, 1);

  chat = { participants, mutedBy: ["receiver"], mutedUntil: { receiver: { toMillis: () => Date.now() - 1 } } };
  await send("expired-mute");
  chat = { participants };
  await send("unmuted");
  assert.deepEqual(deliveries.map((push) => push.data.messageId), ["first", "expired-mute", "unmuted"]);
});
