"""
Maakt importbestanden (.rbxmx) voor Roblox Studio uit de scripts in Roblox/.

Gebruik (vanuit de hoofdmap van de repository):
    python3 tools/build_import_files.py

Resultaat in Roblox/Import/:
    ReplicatedStorage.rbxmx          -> in Studio invoegen in ReplicatedStorage (map Modules met alle modules)
    ServerScriptService.rbxmx        -> in Studio invoegen in ServerScriptService
    TestSetup/EnemyTemplates.rbxmx   -> in Studio invoegen in ReplicatedStorage (tijdelijke blokvijanden)
    TestSetup/Waypoints.rbxmx        -> in Studio invoegen in Workspace (testpad)
    StarterPlayerScripts.rbxmx       -> in Studio invoegen in StarterPlayer > StarterPlayerScripts
    TestSetup/GuardianTemplates.rbxmx -> in Studio invoegen in ReplicatedStorage (tijdelijke Guardian-modellen)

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

    def part(self, name, position, size, rgb, transparency=0.0, material=272, referent=None, rotation=(0, 0, 0)):
        x, y, z = position
        sx, sy, sz = size
        r, g, b = rgb
        color = (0xFF << 24) | (r << 16) | (g << 8) | b
        m = rotation_matrix(*rotation)
        rot = "".join(f"<R{i}{j}>{round(m[i][j], 6)}</R{i}{j}>" for i in range(3) for j in range(3))
        return (
            f'<Item class="Part" referent="{referent or self.referent()}"><Properties>'
            f'<string name="Name">{name}</string>'
            f'<bool name="Anchored">true</bool>'
            f'<bool name="CanCollide">false</bool>'
            f'<CoordinateFrame name="CFrame"><X>{x}</X><Y>{y}</Y><Z>{z}</Z>{rot}</CoordinateFrame>'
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


    def guardian_model(self, name, parts):
        """Een Guardian van losse blokken. Alle parts zijn anchored (een Guardian beweegt niet zelf).
        Root = onzichtbaar draaipunt op de grond (PrimaryPart). Muzzle = onzichtbaar punt waar pijlen vandaan komen."""
        root_ref = self.referent()
        items = self.part("Root", (0, 0.1, 0), (2, 0.2, 2), (255, 255, 255), transparency=1, referent=root_ref)
        for spec in parts:
            items += self.part(*spec[:4], **spec[4] if len(spec) > 4 else {})
        return (
            f'<Item class="Model" referent="{self.referent()}"><Properties>'
            f'<string name="Name">{name}</string>'
            f'<Ref name="PrimaryPart">{root_ref}</Ref>'
            f"</Properties>{items}</Item>"
        )


def rotation_matrix(rx_deg, ry_deg, rz_deg):
    """Draaiing als in Roblox CFrame.Angles(rx, ry, rz): eerst Z, dan Y, dan X."""
    import math

    def mul(a, b):
        return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]

    x, y, z = (math.radians(v) for v in (rx_deg, ry_deg, rz_deg))
    rx = [[1, 0, 0], [0, math.cos(x), -math.sin(x)], [0, math.sin(x), math.cos(x)]]
    ry = [[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]]
    rz = [[math.cos(z), -math.sin(z), 0], [math.sin(z), math.cos(z), 0], [0, 0, 1]]
    return mul(mul(rx, ry), rz)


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

# Tijdelijk model van de Boogschutter, naar de concept-art in Art/Guardians/Concept_Boogschutter.jpg.
# Elke regel: naam, positie (x, y, z), grootte (x, y, z), kleur (r, g, b), extra opties.
# De voorkant van het model is -Z (de kijkrichting in Roblox). Hoogte ongeveer 5,6 studs.
NEON = 288
ARMOR = (52, 50, 60)
CLOTH = (70, 45, 100)
CAPE = (85, 55, 125)
LEATHER = (105, 72, 45)
BOOT = (78, 55, 40)
METAL = (190, 178, 145)
GOLD = (200, 160, 70)
GLOW = (200, 100, 255)
BOOGSCHUTTER = [
    # benen en laarzen
    ("LeftBoot", (-0.5, 0.45, -0.1), (0.9, 0.7, 1.2), BOOT),
    ("RightBoot", (0.5, 0.45, -0.1), (0.9, 0.7, 1.2), BOOT),
    ("LeftLeg", (-0.45, 1.25, 0), (0.75, 1.0, 0.75), ARMOR),
    ("RightLeg", (0.45, 1.25, 0), (0.75, 1.0, 0.75), ARMOR),
    ("LeftKnee", (-0.45, 1.2, -0.4), (0.55, 0.45, 0.15), (120, 120, 130)),
    ("RightKnee", (0.45, 1.2, -0.4), (0.55, 0.45, 0.15), (120, 120, 130)),
    # romp, tuniek en riemen
    ("Tunic", (0, 1.95, 0), (1.9, 0.6, 1.15), CLOTH),
    ("TunicFront", (0, 1.55, -0.55), (0.7, 0.5, 0.08), CLOTH),
    ("Torso", (0, 2.85, 0), (1.9, 1.3, 1.05), ARMOR),
    ("Belt", (0, 2.25, 0), (1.95, 0.25, 1.1), LEATHER),
    ("BeltBuckle", (0, 2.25, -0.56), (0.35, 0.3, 0.06), GOLD),
    ("ChestStrap", (0, 2.85, -0.53), (0.25, 1.4, 0.06), LEATHER, {"rotation": (0, 0, 35)}),
    ("Pouch", (0.75, 2.05, -0.45), (0.45, 0.45, 0.3), LEATHER),
    # schouders en armen
    ("LeftShoulder", (-1.15, 3.45, 0), (0.85, 0.5, 1.0), METAL),
    ("RightShoulder", (1.15, 3.45, 0), (0.85, 0.5, 1.0), METAL),
    ("LeftSpike", (-1.15, 3.8, 0), (0.25, 0.35, 0.25), METAL),
    ("RightSpike", (1.15, 3.8, 0), (0.25, 0.35, 0.25), METAL),
    ("LeftArm", (-1.15, 3.0, -0.75), (0.55, 0.55, 1.5), ARMOR),
    ("LeftBracer", (-1.15, 3.0, -1.2), (0.65, 0.65, 0.5), LEATHER),
    ("RightArm", (1.05, 2.95, -0.35), (0.55, 0.55, 1.1), ARMOR),
    ("RightBracer", (1.05, 2.95, -0.75), (0.65, 0.65, 0.45), LEATHER),
    # hoofd: masker, kap en ogen
    ("Head", (0, 4.4, 0), (1.6, 1.5, 1.5), (40, 38, 48)),
    ("Mask", (0, 4.25, -0.76), (1.2, 0.9, 0.06), (95, 95, 105)),
    ("LeftEye", (-0.32, 4.5, -0.8), (0.34, 0.16, 0.06), GLOW, {"material": NEON}),
    ("RightEye", (0.32, 4.5, -0.8), (0.34, 0.16, 0.06), GLOW, {"material": NEON}),
    ("Hood", (0, 4.75, 0.12), (1.85, 1.3, 1.6), (50, 38, 70)),
    ("HoodTop", (0, 5.35, 0.25), (1.3, 0.5, 1.2), (50, 38, 70)),
    ("Scarf", (0, 3.65, -0.1), (1.7, 0.35, 1.3), CAPE),
    # cape
    ("Cape", (0, 2.6, 0.62), (1.8, 2.6, 0.15), CAPE, {"rotation": (-8, 0, 0)}),
    ("CapeTail", (0, 1.15, 0.82), (1.5, 0.5, 0.12), CAPE, {"rotation": (-8, 0, 0)}),
    # pijlkoker met gloeiende veren
    ("Quiver", (0.55, 3.5, 0.75), (0.5, 1.5, 0.5), LEATHER, {"rotation": (0, 0, -20)}),
    ("QuiverRim", (0.77, 4.15, 0.75), (0.58, 0.15, 0.58), GOLD, {"rotation": (0, 0, -20)}),
    ("Feathers", (0.85, 4.45, 0.75), (0.35, 0.5, 0.35), GLOW, {"material": NEON, "rotation": (0, 0, -20)}),
    # boog in de linkerhand, aan de voorkant
    ("BowGrip", (-1.15, 3.0, -1.6), (0.3, 0.8, 0.3), LEATHER),
    ("BowUpper", (-1.15, 4.15, -1.38), (0.22, 1.7, 0.22), LEATHER, {"rotation": (22, 0, 0)}),
    ("BowLower", (-1.15, 1.85, -1.38), (0.22, 1.7, 0.22), LEATHER, {"rotation": (-22, 0, 0)}),
    ("BowRuneUpper", (-1.15, 3.75, -1.48), (0.3, 0.45, 0.3), GLOW, {"material": NEON, "rotation": (22, 0, 0)}),
    ("BowRuneLower", (-1.15, 2.25, -1.48), (0.3, 0.45, 0.3), GLOW, {"material": NEON, "rotation": (-22, 0, 0)}),
    ("BowTipUpper", (-1.15, 4.95, -1.05), (0.25, 0.3, 0.25), GOLD),
    ("BowTipLower", (-1.15, 1.05, -1.05), (0.25, 0.3, 0.25), GOLD),
    ("BowString", (-1.15, 3.0, -1.05), (0.05, 3.9, 0.05), GLOW, {"material": NEON}),
    # pijl op de boog
    ("Arrow", (-1.15, 3.0, -1.55), (0.1, 0.1, 1.9), GLOW, {"material": NEON}),
    ("ArrowTip", (-1.15, 3.0, -2.55), (0.25, 0.25, 0.25), GLOW, {"material": NEON, "rotation": (45, 0, 0)}),
    # onzichtbaar punt waar de pijlen vandaan komen
    ("Muzzle", (-1.15, 3.0, -2.7), (0.2, 0.2, 0.2), (255, 255, 255), {"transparency": 1}),
]

TEST_GUARDIANS = [("Boogschutter", BOOGSCHUTTER)]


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

    sp = ROBLOX / "StarterPlayer" / "StarterPlayerScripts"
    write("StarterPlayerScripts.rbxmx", lambda b: "".join(b.item(p) for p in sorted(sp.iterdir())))

    def guardian_templates(b):
        models = "".join(b.guardian_model(name, parts) for name, parts in TEST_GUARDIANS)
        return f'<Item class="Folder" referent="{b.referent()}"><Properties><string name="Name">GuardianTemplates</string></Properties>{models}</Item>'

    write("TestSetup/GuardianTemplates.rbxmx", guardian_templates)
    write("TestSetup/Waypoints.rbxmx", waypoints)
    write("TestSetup/EnemyTemplates.rbxmx", enemy_templates)
