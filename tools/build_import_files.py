"""
Maakt importbestanden (.rbxmx) voor Roblox Studio uit de scripts in Roblox/.

Gebruik (vanuit de hoofdmap van de repository):
    python3 tools/build_import_files.py

Resultaat in Roblox/Import/:
    ReplicatedStorage.rbxmx          -> in Studio invoegen in ReplicatedStorage (map Modules met alle modules)
    ServerScriptService.rbxmx        -> in Studio invoegen in ServerScriptService
    TestSetup/EnemyTemplates.rbxmx   -> in Studio invoegen in ReplicatedStorage (tijdelijke blokvijanden)
    TestSetup/Waypoints.rbxmx        -> in Studio invoegen in Workspace (testpad)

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


    # ---- Onderdelen voor de testopstelling -------------------------------

    def part(self, name, position, size, rgb, transparency=0.0, material=272, referent=None):
        x, y, z = position
        sx, sy, sz = size
        r, g, b = rgb
        color = (0xFF << 24) | (r << 16) | (g << 8) | b
        return (
            f'<Item class="Part" referent="{referent or self.referent()}"><Properties>'
            f'<string name="Name">{name}</string>'
            f'<bool name="Anchored">true</bool>'
            f'<bool name="CanCollide">false</bool>'
            f'<CoordinateFrame name="CFrame"><X>{x}</X><Y>{y}</Y><Z>{z}</Z>'
            f"<R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12>"
            f"<R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>"
            f'<Vector3 name="size"><X>{sx}</X><Y>{sy}</Y><Z>{sz}</Z></Vector3>'
            f'<Color3uint8 name="Color3uint8">{color}</Color3uint8>'
            f'<float name="Transparency">{transparency}</float>'
            f'<token name="Material">{material}</token>'
            f"</Properties></Item>"
        )

    def placeholder_enemy(self, name, size, rgb):
        """Eén blok als HumanoidRootPart, met een Humanoid. Tijdelijk, tot de echte modellen er zijn."""
        root_ref = self.referent()
        root = self.part("HumanoidRootPart", (0, size[1] / 2, 0), size, rgb, referent=root_ref)
        humanoid = (
            f'<Item class="Humanoid" referent="{self.referent()}"><Properties>'
            f'<string name="Name">Humanoid</string>'
            f'<bool name="RequiresNeck">false</bool>'
            f"</Properties></Item>"
        )
        return (
            f'<Item class="Model" referent="{self.referent()}"><Properties>'
            f'<string name="Name">{name}</string>'
            f'<Ref name="PrimaryPart">{root_ref}</Ref>'
            f"</Properties>{root}{humanoid}</Item>"
        )


def write(filename: str, body_builder):
    builder = Builder()
    body = body_builder(builder)
    xml = f'<roblox version="4">{body}</roblox>\n'
    ET.fromstring(xml)  # controle: geldige XML
    target = OUT / filename
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(xml, encoding="utf-8")
    print(f"Geschreven: {target}")


# Testpad over de standaard grondplaat (bovenkant op Y = 0): 6 punten, 360 studs.
TEST_WAYPOINTS = [(-60, -40), (-60, 40), (0, 40), (0, -40), (60, -40), (60, 40)]

# Tijdelijke blokvijanden: naam (gelijk aan ModelName in WaveConfig), grootte, kleur.
TEST_ENEMIES = [
    ("CinderRunner", (2, 3, 2), (255, 130, 40)),
    ("EmberFiend", (2.5, 3.5, 2.5), (200, 45, 45)),
    ("ObsidianBrute", (4, 6, 3), (70, 60, 90)),
]


if __name__ == "__main__":
    modules = ROBLOX / "ReplicatedStorage" / "Modules"
    sss = ROBLOX / "ServerScriptService"
    write("ReplicatedStorage.rbxmx", lambda b: b.folder(modules))
    write("ServerScriptService.rbxmx", lambda b: "".join(b.item(p) for p in sorted(sss.iterdir())))

    def waypoints(b):
        parts = "".join(
            b.part(str(i), (x, 0.5, z), (2, 1, 2), (60, 220, 120), transparency=0.3, material=288)
            for i, (x, z) in enumerate(TEST_WAYPOINTS, start=1)
        )
        return f'<Item class="Folder" referent="{b.referent()}"><Properties><string name="Name">Waypoints</string></Properties>{parts}</Item>'

    def enemy_templates(b):
        models = "".join(b.placeholder_enemy(*enemy) for enemy in TEST_ENEMIES)
        return f'<Item class="Folder" referent="{b.referent()}"><Properties><string name="Name">EnemyTemplates</string></Properties>{models}</Item>'

    write("TestSetup/Waypoints.rbxmx", waypoints)
    write("TestSetup/EnemyTemplates.rbxmx", enemy_templates)
