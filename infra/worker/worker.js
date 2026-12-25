// Cloudflare Worker — free redirector (100k req/day, no card).
// Hides the origin (codespace / tunnel) behind Cloudflare egress, which also fixes the datacenter
// reputation problem of the free runners.
//
// Two modes, set by the MODE var:
//   proxy : GET /<scheme>://<target>/<path>   -> fetch and return, rewriting nothing that matters
//   c2    : every request is passed through to UPSTREAM (sliver/tunnel), headers preserved
//
// Deploy (free account, one `wrangler login`):
//   cd infra/worker && npx wrangler deploy --var MODE:proxy --var UPSTREAM:https://example.lhr.life
export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (env.MODE === "c2") {
      return pass(request, env, url);
    }

    // proxy mode: /https://target/path
    const target = url.pathname.replace(/^\//, "") + url.search;
    if (!/^https?:\/\//.test(target)) {
      return json({ usage: "GET /<scheme>://host/path", mode: env.MODE, upstream: env.UPSTREAM || null });
    }
    return pass(request, env, new URL(target));
  },
};

async function pass(request, env, url) {
  const upstream = env.MODE === "c2" ? new URL(env.UPSTREAM + url.pathname + url.search) : url;
  const headers = new Headers(request.headers);
  headers.set("Host", upstream.host);
  headers.delete("cf-connecting-ip");
  headers.delete("cf-ray");
  headers.delete("x-forwarded-for");

  const init = {
    method: request.method,
    headers,
    body: ["GET", "HEAD"].includes(request.method) ? undefined : request.body,
    redirect: "manual",
  };
  if (init.body) init.duplex = "half";

  let res;
  try {
    res = await fetch(upstream.toString(), init);
  } catch (e) {
    return json({ error: String(e), upstream: upstream.toString() }, 502);
  }

  const out = new Headers(res.headers);
  out.delete("content-security-policy");
  out.delete("set-cookie2");
  out.set("server", "cloudflare");
  return new Response(res.body, { status: res.status, statusText: res.statusText, headers: out });
}

function json(o, status = 200) {
  return new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json", "access-control-allow-origin": "*" } });
}
