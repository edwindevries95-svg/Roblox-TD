"""
Maakt importbestanden (.rbxmx) voor Roblox Studio uit de scripts in Roblox/.

Gebruik (vanuit de hoofdmap van de repository):
    python3 tools/build_import_files.py

Resultaat in Roblox/Import/:
    ReplicatedStorage_Modules.rbxmx  -> in Studio invoegen in ReplicatedStorage > Modules
    ServerScriptService.rbxmx        -> in Studio invoegen in ServerScriptService

Draai dit script opnieuw na iedere wijziging aan een .lua-bestand,
zodat de importbestanden altijd gelijk zijn aan de code.
"""

import pathlib
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parent.parent
ROBLOX = ROOT / "Roblox"
OUT = ROBLOX / "Import"


def class_for(path: pathlib.Path) -> str:
    name = path.name
    if name.endswith(".server.lua"):
        return "Script"
    if name.endswith(".client.lua"):
        return "LocalScript"
    return "ModuleScript"


def instance_name(path: pathlib.Path) -> str:
    name = path.name
    for suffix in (".server.lua", ".client.lua", ".lua"):
        if name.endswith(suffix):
            return name[: -len(suffix)]
    return name


class Builder:
    def __init__(self):
        self.counter = 0

    def referent(self) -> str:
        self.counter += 1
        return f"RBX{self.counter:08d}"

    def folder(self, directory: pathlib.Path) -> str:
        children = "".join(self.item(child) for child in sorted(directory.iterdir()))
        return (
            f'<Item class="Folder" referent="{self.referent()}"><Properties>'
            f"<string name=\"Name\">{directory.name}</string></Properties>{children}</Item>"
        )

    def script(self, path: pathlib.Path) -> str:
        source = path.read_text(encoding="utf-8")
        if "]]>" in source:
            raise SystemExit(f"{path} bevat ']]>' en kan niet in CDATA")
        return (
            f'<Item class="{class_for(path)}" referent="{self.referent()}"><Properties>'
            f'<string name="Name">{instance_name(path)}</string>'
            f'<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>'
            f"</Properties></Item>"
        )

    def item(self, path: pathlib.Path) -> str:
        if path.is_dir():
            return self.folder(path)
        if path.suffix == ".lua":
            return self.script(path)
        return ""  # README's en andere bestanden horen niet in Studio


def write(filename: str, paths):
    builder = Builder()
    body = "".join(builder.item(path) for path in paths)
    xml = f'<roblox version="4">{body}</roblox>\n'
    ET.fromstring(xml)  # controle: geldige XML
    OUT.mkdir(exist_ok=True)
    (OUT / filename).write_text(xml, encoding="utf-8")
    print(f"Geschreven: {OUT / filename}")


if __name__ == "__main__":
    modules = ROBLOX / "ReplicatedStorage" / "Modules"
    sss = ROBLOX / "ServerScriptService"
    write("ReplicatedStorage_Modules.rbxmx", sorted(modules.iterdir()))
    write("ServerScriptService.rbxmx", sorted(sss.iterdir()))
