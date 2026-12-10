/* Equipamentos Play — site. Serve o app (pasta app/) direto do repositório PRIVADO triagemos-dados,
   com a chave aberta pelo código de acesso. Nada do app fica público no GitHub Pages. */
const VERSAO = "eqp-1";
const REPO = "marquesestevam10-eng/triagemos-dados";
let TOK = null;
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", e => e.waitUntil((async () => {
  for (const k of await caches.keys()) if (k.startsWith("eqp-") && k !== VERSAO && k !== "eqp-blobs") await caches.delete(k);
  await self.clients.claim();
})()));
self.addEventListener("message", e => { if (e.data && "tok" in e.data) { TOK = e.data.tok; idb("set", e.data.tok); if (!e.data.tok) { caches.delete(VERSAO); caches.delete("eqp-blobs"); } } });
function idb(op, v) {
  return new Promise(res => {
    const r = indexedDB.open("eqpsite", 1);
    r.onupgradeneeded = () => r.result.createObjectStore("k");
    r.onsuccess = () => { const t = r.result.transaction("k", op === "set" ? "readwrite" : "readonly").objectStore("k");
      const q = op === "set" ? t.put(v, "tok") : t.get("tok"); q.onsuccess = () => res(q.result || null); q.onerror = () => res(null); };
    r.onerror = () => res(null);
  });
}
self.addEventListener("fetch", e => {
  const u = new URL(e.request.url), base = new URL("app/", self.registration.scope);
  if (u.origin !== base.origin || !u.pathname.startsWith(base.pathname)) return;
  e.respondWith(servir(decodeURIComponent(u.pathname.slice(base.pathname.length))));
});
async function servir(rel) {
  if (!TOK) TOK = await idb("get");
  if (!TOK) return Response.redirect(self.registration.scope, 302);
  let caminho, cacheNome = VERSAO, rede = false, tipo = "text/html; charset=utf-8";
  if (rel === "" || rel === "index.html") { caminho = "ferramentas/ui/app.html"; rel = "index.html"; rede = true; }
  else if (rel.startsWith("_blob/")) { caminho = "ferramentas/blobs/" + rel.slice(6).replace(/[^A-Za-z0-9_-]/g, "") + ".jpg"; cacheNome = "eqp-blobs"; tipo = "image/jpeg"; }
  else return new Response("não encontrado", { status: 404 });
  const chave = self.registration.scope + "app/" + rel, cache = await caches.open(cacheNome);
  if (!rede) { const c = await cache.match(chave); if (c) return c; }
  try {
    const r = await fetch("https://api.github.com/repos/" + REPO + "/contents/" + caminho + (rede ? "?t=" + Date.now() : ""),
      { headers: { Authorization: "token " + TOK, Accept: "application/vnd.github.raw" }, cache: "no-store" });
    if (r.status === 401) { TOK = null; await idb("set", null); return Response.redirect(self.registration.scope + "?sair=1", 302); }
    if (!r.ok) return new Response("não encontrado", { status: 404 });
    const resp = new Response(await r.blob(), { status: 200, headers: { "Content-Type": tipo } });
    await cache.put(chave, resp.clone());
    return resp;
  } catch (err) {
    const c = await cache.match(chave); if (c) return c;      // sem internet: a última versão aberta
    return new Response("<meta charset=utf-8><body style='font:18px system-ui;padding:30px'>📶 Sem internet. Abra de novo quando tiver sinal.", { status: 503, headers: { "Content-Type": "text/html; charset=utf-8" } });
  }
}
