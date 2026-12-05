"""
Mini Rojo-style sync server for PRIMAL HOUR.

Reads default.project.json, walks each "$path" folder and serves the whole
tree as JSON at http://127.0.0.1:34872/tree. A Studio-side snippet
(tools/sync.luau) fetches it and rebuilds the scripts in the open place.

File rules (same as Rojo):
  name.server.luau -> Script
  name.client.luau -> LocalScript
  name.luau        -> ModuleScript
  folder           -> Folder

Run:  py tools/sync_server.py
"""

import json
import os
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = 34872
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def classify(filename):
    for suffix, cls in ((".server.luau", "Script"), (".client.luau", "LocalScript"), (".luau", "ModuleScript")):
        if filename.endswith(suffix):
            return filename[: -len(suffix)], cls
    return None, None


def walk(path):
    """Return a node dict for a filesystem path."""
    name = os.path.basename(path)
    if os.path.isdir(path):
        children = []
        for entry in sorted(os.listdir(path)):
            if entry.startswith("."):
                continue
            child = walk(os.path.join(path, entry))
            if child:
                children.append(child)
        return {"name": name, "class": "Folder", "children": children}
    inst_name, cls = classify(name)
    if not cls:
        return None
    with open(path, "r", encoding="utf-8") as f:
        source = f.read()
    return {"name": inst_name, "class": cls, "source": source}


def build_tree():
    with open(os.path.join(ROOT, "default.project.json"), "r", encoding="utf-8") as f:
        project = json.load(f)
    mounts = []

    def visit(node, ancestry):
        for key, value in node.items():
            if key.startswith("$") or not isinstance(value, dict):
                continue
            if "$path" in value:
                fs_node = walk(os.path.join(ROOT, value["$path"]))
                fs_node["name"] = key
                mounts.append({"parent": ancestry, "node": fs_node})
            else:
                visit(value, ancestry + [key])

    visit(project["tree"], [])
    return {"project": project.get("name", "Project"), "mounts": mounts}


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.split("?")[0] != "/tree":
            self.send_response(404)
            self.end_headers()
            return
        try:
            body = json.dumps(build_tree()).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        except Exception as e:  # report problems to Studio instead of crashing
            msg = str(e).encode("utf-8")
            self.send_response(500)
            self.end_headers()
            self.wfile.write(msg)

    def log_message(self, fmt, *args):
        sys.stdout.write("[sync] " + (fmt % args) + "\n")


if __name__ == "__main__":
    print(f"[sync] Serving {ROOT} on http://127.0.0.1:{PORT}/tree")
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
