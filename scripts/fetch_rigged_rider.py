#!/usr/bin/env python3
"""Fetch the licensed Poly Molly Dispatch Rider character through its public MCP API."""
import json, os, re, sys, urllib.request

ENDPOINT = "https://polymolly.dev/mcp"
HEADERS = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}

def rpc(method, params=None, ident=1):
    payload = json.dumps({"jsonrpc":"2.0","id":ident,"method":method,"params":params or {}}).encode()
    req = urllib.request.Request(ENDPOINT, data=payload, headers=HEADERS, method="POST")
    with urllib.request.urlopen(req, timeout=90) as res:
        raw = res.read().decode("utf-8")
    # Streamable HTTP servers may return a JSON body or an SSE data frame.
    for line in raw.splitlines():
        if line.startswith("data:"):
            line = line[5:].strip()
            if line:
                try: return json.loads(line)
                except json.JSONDecodeError: pass
    return json.loads(raw)

def unpack(obj):
    if isinstance(obj, dict):
        if "content" in obj and isinstance(obj["content"], list):
            for item in obj["content"]:
                if isinstance(item, dict) and isinstance(item.get("text"), str):
                    try: return json.loads(item["text"])
                    except json.JSONDecodeError: pass
        return obj.get("structuredContent", obj.get("result", obj))
    return obj

def walk(obj):
    if isinstance(obj, dict):
        yield obj
        for v in obj.values(): yield from walk(v)
    elif isinstance(obj, list):
        for v in obj: yield from walk(v)

def schema_for(tools, name):
    for t in tools:
        if t.get("name") == name:
            return t.get("inputSchema") or t.get("input_schema") or {"type":"object","properties":{}}
    raise RuntimeError("Poly Molly MCP tool missing: " + name)

def invoke(name, args, ident):
    result = rpc("tools/call", {"name":name, "arguments":args}, ident)
    if result.get("error"): raise RuntimeError(json.dumps(result["error"]))
    return unpack(result)

def choose_args(schema, character=None, query=None):
    props = schema.get("properties", {})
    required = set(schema.get("required", []))
    args = {}
    for key, spec in props.items():
        low = key.lower()
        val = None
        if any(x in low for x in ("query","search","filter")):
            val = query or "dispatch rider"
        elif "format" in low or low in ("output","engine"):
            enum = spec.get("enum", [])
            val = "godot" if "godot" in enum else ("glb" if "glb" in enum else (enum[0] if enum else "glb"))
        elif "animation" in low or low in ("clips","motions"):
            val = ["Drive Low", "Sit Low", "Idle"]
        elif character is not None and any(x in low for x in ("character","asset","slug","id")):
            for ck in ("id","character_id","slug","key","name"):
                if ck in character and character[ck] is not None:
                    val = character[ck]; break
            if val is None: val = character
        elif low in ("limit","count","per_page","page_size"):
            val = 50
        elif low in ("settings","config","options"):
            val = character.get("settings", {}) if isinstance(character, dict) else {}
        elif "quality" in low:
            val = "standard"
        elif spec.get("type") == "boolean":
            val = False
        elif "default" in spec:
            val = spec["default"]
        elif spec.get("enum"):
            val = spec["enum"][0]
        if val is not None:
            args[key] = val
    missing = required - set(args)
    if missing:
        raise RuntimeError("Cannot safely fill required fields for schema: " + ", ".join(sorted(missing)))
    return args

def main():
    tools = rpc("tools/list", {}).get("result", {}).get("tools", [])
    names = {t.get("name") for t in tools}
    if "list_characters" not in names or "build_character" not in names:
        raise RuntimeError("Poly Molly MCP does not expose expected character tools")
    listing = invoke("list_characters", choose_args(schema_for(tools,"list_characters"), query="dispatch rider"), 2)
    candidates = [x for x in walk(listing) if isinstance(x.get("name"), str) and "dispatch rider" in x["name"].lower()]
    if not candidates:
        # Some catalog responses use a title field.
        candidates = [x for x in walk(listing) if isinstance(x.get("title"), str) and "dispatch rider" in x["title"].lower()]
    if not candidates:
        raise RuntimeError("Dispatch rider was not returned by Poly Molly list_characters")
    character = candidates[0]
    build_schema = schema_for(tools,"build_character")
    args = choose_args(build_schema, character=character)
    built = invoke("build_character", args, 3)
    urls = []
    for obj in walk(built):
        for key, value in obj.items():
            if isinstance(value, str) and value.startswith("https://") and (".glb" in value.lower() or "download" in key.lower() or "url" in key.lower()):
                urls.append(value)
    if not urls:
        # Tool may return the URL as plain text.
        for obj in walk(built):
            if isinstance(obj, str):
                urls += re.findall(r'https://[^\\s"<>]+', obj)
    url = next((u for u in urls if ".glb" in u.lower()), urls[0] if urls else None)
    if not url:
        raise RuntimeError("build_character returned no GLB download URL: " + json.dumps(built)[:3000])
    os.makedirs("godot/assets/rider", exist_ok=True)
    req = urllib.request.Request(url, headers={"User-Agent":"DZ-MOTO-VERSE-build/1.0"})
    with urllib.request.urlopen(req, timeout=120) as res:
        data = res.read()
    if len(data) < 1000 or data[:4] != b"glTF":
        raise RuntimeError("Downloaded rider file is not a valid GLB")
    with open("godot/assets/rider/rider-rigged.glb","wb") as f: f.write(data)
    print(f"Installed Poly Molly Dispatch Rider GLB ({len(data)} bytes); animations/rig included.")
if __name__ == "__main__":
    main()
