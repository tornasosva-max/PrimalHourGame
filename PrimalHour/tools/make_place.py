"""
Builds a Roblox place file (.rbxlx) from the source tree, for the extra places of PRIMAL HOUR.

  py tools/make_place.py Lobby      -> places/Lobby.rbxlx
  py tools/make_place.py Survival   -> places/Survival.rbxlx

Open the file in Studio, then run in Edit mode:
  require(game.ServerStorage.Build.PlaceSetup).RunAsync()
which makes everything that is generated (dino models, lighting, materials, the lobby itself).

The same code runs in every place; ReplicatedStorage.PlaceKind says which one it is
(Shared.Modules.Place). A place without PlaceKind is the open world.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sync_server import ROOT, build_tree  # noqa: E402

KINDS = ("Lobby", "Survival")


def esc(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;")


class Writer:
    def __init__(self):
        self.out = ['<roblox version="4">']
        self.n = 0

    def open(self, cls, name, props=()):
        self.n += 1
        self.out.append(f'<Item class="{cls}" referent="R{self.n}"><Properties><string name="Name">{esc(name)}</string>')
        for tag, key, value in props:
            self.out.append(f'<{tag} name="{key}">{value}</{tag}>')
        self.out.append("</Properties>")

    def close(self):
        self.out.append("</Item>")

    def node(self, node):
        if node["class"] == "Folder":
            self.open("Folder", node["name"])
            for child in node["children"]:
                self.node(child)
        else:
            src = node["source"].replace("\r\n", "\n").replace("]]>", "]]]]><![CDATA[>")
            self.open(node["class"], node["name"], [("ProtectedString", "Source", f"<![CDATA[{src}]]>")])
        self.close()


def make(kind):
    tree = build_tree()
    w = Writer()
    streaming = "false" if kind == "Lobby" else "true"
    services = {
        "Workspace": [
            ("bool", "StreamingEnabled", streaming),
            ("int", "StreamingMinRadius", "160"),
            ("int", "StreamingTargetRadius", "448"),
            ("float", "FallenPartsDestroyHeight", "-300"),
        ],
        "Players": [("int", "MaxPlayersInternal", "24" if kind == "Lobby" else "5"), ("int", "PreferredPlayersInternal", "20" if kind == "Lobby" else "5")],
        "Lighting": [
            ("float", "Brightness", "3"),
            ("bool", "GlobalShadows", "true"),
            ("token", "LightingStyle", "1"),
            ("bool", "PrioritizeLightingQuality", "true"),
            ("token", "Technology", "4"),
            ("string", "TimeOfDay", "14:30:00"),
        ],
        "ReplicatedFirst": [],
        "ReplicatedStorage": [],
        "ServerScriptService": [],
        "ServerStorage": [],
        "StarterGui": [("token", "ScreenOrientation", "2")],
        "StarterPlayer": [("float", "CharacterJumpHeight", "7.2"), ("bool", "CharacterUseJumpPower", "false"), ("bool", "EnableMouseLockOption", "false")],
        "SoundService": [],
    }

    def mounts_under(path):
        return [m["node"] for m in tree["mounts"] if m["parent"] == path]

    for service, props in services.items():
        w.open(service, service, props)
        if service == "ReplicatedStorage":
            w.open("StringValue", "PlaceKind", [("string", "Value", kind)])
            w.close()
        for node in mounts_under([service]):
            w.node(node)
        if service == "StarterPlayer":
            w.open("StarterPlayerScripts", "StarterPlayerScripts")
            for node in mounts_under(["StarterPlayer", "StarterPlayerScripts"]):
                w.node(node)
            w.close()
        w.close()
    w.out.append("</roblox>")

    folder = os.path.join(ROOT, "places")
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, f"{kind}.rbxlx")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(w.out))
    print(f"{path}  {os.path.getsize(path) // 1024} KB  {w.n} instances")


if __name__ == "__main__":
    wanted = sys.argv[1:] or KINDS
    for k in wanted:
        if k not in KINDS:
            sys.exit(f"unknown place kind {k}: use one of {KINDS}")
        make(k)
