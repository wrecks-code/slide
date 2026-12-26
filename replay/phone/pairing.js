"use strict";
/* How a phone and Slide Replay on the PC meet, the same as the class Pairing in the file slide-replay. A page can't reach the PC, so the phone leaves
   one message at a public mailbox, which hands it to whoever asks for the same place right then. Place and key both come out of the code. The mailbox
   belongs to somebody else: it sees neither code nor contents, and nothing it says is shown. */
const MAILBOX = "ppng.io", CODE = /^[2-9A-HJKMNP-Z]{10}$/;

const toBase64 = bytes => btoa(String.fromCharCode(...new Uint8Array(bytes))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");

/* What stands behind the # of a scanned link: the code and the mailbox of that PC. */
function scanned(hash) {
  const [code, host = MAILBOX] = decodeURIComponent(hash.slice(1)).split("@");
  return CODE.test(code) && /^[a-z0-9.-]+(:\d+)?$/i.test(host) ? {code, host, at: Date.now()} : null;
}

/* The key a PC signs its messages to this phone with. The phone makes it, so the PC has nothing to say before. */
async function newKey() {
  const pair = await crypto.subtle.generateKey({name: "ECDSA", namedCurve: "P-256"}, true, ["sign", "verify"]);
  return {open: toBase64(await crypto.subtle.exportKey("raw", pair.publicKey)), secret: (await crypto.subtle.exportKey("jwk", pair.privateKey)).d};
}

/* The place at the mailbox and the sealed message. Slow, so that nobody who sees both can find the code by trying them all. */
async function sealed(code, message) {
  const utf8 = new TextEncoder(), hmac = {name: "HMAC", hash: "SHA-256"};
  const start = await crypto.subtle.importKey("raw", utf8.encode(code), "PBKDF2", false, ["deriveBits"]);
  const slow = await crypto.subtle.deriveBits({name: "PBKDF2", hash: "SHA-256", salt: utf8.encode("slide-companion"), iterations: 1e6}, start, 256);
  const root = await crypto.subtle.importKey("raw", slow, hmac, false, ["sign"]), part = name => crypto.subtle.sign("HMAC", root, utf8.encode(name));
  const place = [...new Uint8Array(await part("place"))].map(byte => byte.toString(16).padStart(2, "0")).join("").slice(0, 32);
  const key = await crypto.subtle.importKey("raw", await part("key"), "AES-GCM", false, ["encrypt"]), nonce = crypto.getRandomValues(new Uint8Array(12));
  const locked = await crypto.subtle.encrypt({name: "AES-GCM", iv: nonce}, key, utf8.encode(JSON.stringify(message)));
  return {place, text: toBase64(new Uint8Array([...nonce, ...new Uint8Array(locked)]))};
}

/* Leaves the text at the mailbox: "taken" once somebody picked it up, "waiting" if nobody did in time, "down" if the mailbox doesn't answer. */
async function leave(host, place, text, patience) {
  const stop = new AbortController(), late = setTimeout(() => stop.abort(), patience);
  let answers = false;
  try {
    const answer = await fetch(`https://${host}/${place}`, {method: "POST", body: text, signal: stop.signal, credentials: "omit", referrerPolicy: "no-referrer", redirect: "error", cache: "no-store"});
    if (!answer.ok) return "down";
    answers = true;
    // It answers right away and hangs up when the text was handed on.
    for (const reader = answer.body.getReader(); !(await reader.read()).done;);
    return "taken";
  } catch { return answers ? "waiting" : "down"; } finally { clearTimeout(late); }
}
