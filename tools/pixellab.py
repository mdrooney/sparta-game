#!/usr/bin/env python3
"""Appelle un outil du serveur MCP de PixelLab. La clé est ajoutée par le proxy de l'environnement, ou lue dans PIXELLAB_API_TOKEN.

  tools/pixellab.py --list [filtre]
  tools/pixellab.py --schema outil
  tools/pixellab.py outil '{"json": "arguments"}'
"""
import json, os, sys, urllib.request

URL = "https://api.pixellab.ai/mcp"
session = None


def rpc(method, params=None, note=False):
    global session
    body = {"jsonrpc": "2.0", "method": method, "params": params or {}}
    if not note:
        body["id"] = 1
    headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream",
               "Authorization": "Bearer " + os.environ.get("PIXELLAB_API_TOKEN", "set-by-environment")}
    if session:
        headers["Mcp-Session-Id"] = session
    req = urllib.request.Request(URL, json.dumps(body).encode(), headers)
    with urllib.request.urlopen(req, timeout=180) as r:
        session = r.headers.get("Mcp-Session-Id", session)
        text = r.read().decode()
    if note or not text.strip():
        return None
    if text.lstrip().startswith("{"):
        out = json.loads(text)
    else:
        out = [json.loads(l[5:]) for l in text.splitlines() if l.startswith("data:")][-1]
    if "error" in out:
        sys.exit("erreur : " + json.dumps(out["error"], ensure_ascii=False))
    return out["result"]


def main():
    rpc("initialize", {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "asset-tool", "version": "1"}})
    rpc("notifications/initialized", note=True)
    a = sys.argv[1:]
    if a[0] in ("--list", "--schema"):
        for t in rpc("tools/list")["tools"]:
            if a[0] == "--schema" and t["name"] == a[1]:
                print(t.get("description", ""), "\n", json.dumps(t["inputSchema"], indent=1, ensure_ascii=False))
            elif a[0] == "--list" and (len(a) < 2 or a[1] in t["name"]):
                print(t["name"], "—", t.get("description", "").strip().split("\n")[0][:150])
        return
    res = rpc("tools/call", {"name": a[0], "arguments": json.loads(a[1]) if len(a) > 1 else {}})
    for c in res.get("content", []):
        print(c["text"] if c.get("type") == "text" else "[%s %s]" % (c.get("type"), c.get("mimeType", "")))


main()
