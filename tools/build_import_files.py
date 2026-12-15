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

    def multi_enemy(self, name, root_size, parts):
        """Een vijand van meerdere blokken (zoals een boss). Het HumanoidRootPart is onzichtbaar.
        Alle blokken zijn in het bestand vastgezet; de EnemyService last ze bij het spawnen
        aan het HumanoidRootPart, zodat ze meebewegen."""
        root_ref = self.referent()
        items = self.part("HumanoidRootPart", (0, root_size[1] / 2, 0), root_size, (255, 255, 255), transparency=1, referent=root_ref)
        for spec in parts:
            items += self.part(*spec[:4], **spec[4] if len(spec) > 4 else {})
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
            f"</Properties>{items}{humanoid}</Item>"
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
    ("PrismSentinel", (2.6, 4.2, 2.6), (150, 225, 245)),
    ("Mossmender", (3, 3.6, 3), (90, 140, 70)),
    ("VoidHatcher", (3.2, 3.2, 3.2), (120, 60, 170)),
    ("Voidling", (1.4, 1.6, 1.4), (70, 30, 110)),
    ("RuneboundColossus", (6.4, 9.6, 4.8), (55, 45, 75)),
]

# Boss Thornmaw (GDD hoofdstuk 10): een kruipende berg van zwarte doornen met een paars gloeiend hart.
# Voorkant = -Z. Ongeveer 9 studs breed en 8 hoog. Elke regel: naam, positie, grootte, kleur, opties.
THORN = (52, 42, 60)
THORN_DARK = (20, 15, 26)
MOSS = (88, 135, 58)
HEART = (190, 80, 255)
NEON = 288
THORNMAW_PARTS = [
    ("Body", (0, 2.4, 0.4), (8, 4.8, 7.5), THORN),
    ("Back", (0, 5.4, 1.2), (6.2, 2.6, 5.6), THORN, {"rotation": (8, 0, 0)}),
    ("Head", (0, 4.6, -3.4), (4.6, 3.2, 3), THORN),
    ("Jaw", (0, 3, -4.1), (3.8, 1, 2), THORN_DARK),
    ("Heart", (0, 1.45, -3.55), (1.7, 1.7, 0.6), HEART, {"material": NEON, "rotation": (0, 0, 45)}),
    ("VeinL", (-4.05, 2.6, -0.5), (0.2, 0.35, 5), HEART, {"material": NEON, "rotation": (0, 0, 20)}),
    ("VeinR", (4.05, 2.2, 0.8), (0.2, 0.35, 4.6), HEART, {"material": NEON, "rotation": (0, 0, -15)}),
    ("VeinTop", (0.8, 6.75, 1.4), (0.35, 0.2, 4), HEART, {"material": NEON, "rotation": (0, 20, 0)}),
    ("EyeL", (-1.1, 5.2, -4.95), (0.9, 0.45, 0.2), HEART, {"material": NEON}),
    ("EyeR", (1.1, 5.2, -4.95), (0.9, 0.45, 0.2), HEART, {"material": NEON}),
    ("MossA", (-1.8, 6.8, 0.8), (2.6, 0.6, 2.6), MOSS),
    ("MossB", (2.2, 6.6, 2.6), (2.2, 0.6, 2), MOSS),
    ("MossD", (0.4, 6.3, -3.2), (2.6, 0.5, 1.6), MOSS),
    ("MossC", (3.6, 3.6, -1), (0.6, 1.6, 2), MOSS),
    ("LegFL", (-3.4, 0.6, -2.6), (1.6, 1.2, 1.6), THORN_DARK),
    ("LegFR", (3.4, 0.6, -2.6), (1.6, 1.2, 1.6), THORN_DARK),
    ("LegBL", (-3.4, 0.6, 3.2), (1.6, 1.2, 1.6), THORN_DARK),
    ("LegBR", (3.4, 0.6, 3.2), (1.6, 1.2, 1.6), THORN_DARK),
]
# Doorns: lange dunne punten schuin uit de rug en de zijkanten.
for i, (x, y, z, rx, rz) in enumerate([
    (-1.5, 7.2, 0, -15, 20), (1.4, 7.3, 0.8, 10, -20), (0, 7.6, 2.4, 25, 0), (-2.6, 6.4, 2.6, 25, 35),
    (2.8, 6.3, -0.6, -10, -35), (-4.2, 4.6, 0.2, 0, 60), (4.3, 4.4, 1.6, 10, -60), (0, 6.8, -2.2, -30, 0),
    (-2.2, 6.6, -1.6, -25, 30), (2.0, 6.0, 3.6, 35, -25),
]):
    THORNMAW_PARTS.append((f"Thorn{i + 1}", (x, y, z), (0.45, 2.8, 0.45), THORN_DARK, {"rotation": (rx, 0, rz)}))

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

# Lavahamer, naar Art/Guardians/Concept_Lavahamer.jpg: zware ridder met lava-scheuren en brandende hamer.
STONE = (78, 75, 82)
DARK = (40, 36, 40)
LAVA = (255, 110, 30)
EMBER = (255, 170, 60)
ROBE_BROWN = (95, 62, 42)
LAVAHAMER = [
    ("LeftBoot", (-0.65, 0.45, -0.1), (1.2, 0.9, 1.4), STONE),
    ("RightBoot", (0.65, 0.45, -0.1), (1.2, 0.9, 1.4), STONE),
    ("LeftLeg", (-0.6, 1.4, 0), (1.0, 1.0, 1.0), DARK),
    ("RightLeg", (0.6, 1.4, 0), (1.0, 1.0, 1.0), DARK),
    ("LeftLegCrack", (-0.6, 1.4, -0.51), (0.15, 0.8, 0.05), LAVA, {"material": NEON}),
    ("RightLegCrack", (0.6, 1.4, -0.51), (0.15, 0.8, 0.05), LAVA, {"material": NEON}),
    ("Skirt", (0, 2.05, 0), (2.4, 0.6, 1.5), ROBE_BROWN),
    ("SkirtFront", (0, 1.55, -0.72), (0.9, 0.8, 0.08), ROBE_BROWN),
    ("Torso", (0, 3.05, 0), (2.6, 1.6, 1.6), STONE),
    ("Belt", (0, 2.35, 0), (2.65, 0.3, 1.65), (60, 45, 35)),
    ("ChestCrackA", (-0.3, 3.15, -0.81), (1.1, 0.15, 0.05), LAVA, {"material": NEON, "rotation": (0, 0, 30)}),
    ("ChestCrackB", (0.35, 3.0, -0.81), (0.9, 0.15, 0.05), LAVA, {"material": NEON, "rotation": (0, 0, -35)}),
    ("ChestCrackC", (0, 2.75, -0.81), (0.15, 0.6, 0.05), LAVA, {"material": NEON}),
    ("LeftShoulder", (-1.6, 3.8, 0), (1.3, 0.9, 1.6), STONE),
    ("RightShoulder", (1.6, 3.8, 0), (1.3, 0.9, 1.6), STONE),
    ("LeftShoulderGlow", (-1.6, 3.8, -0.81), (1.0, 0.12, 0.05), LAVA, {"material": NEON}),
    ("RightShoulderGlow", (1.6, 3.8, -0.81), (1.0, 0.12, 0.05), LAVA, {"material": NEON}),
    ("LeftSpike", (-1.6, 4.45, 0), (0.35, 0.5, 0.35), STONE),
    ("RightSpike", (1.6, 4.45, 0), (0.35, 0.5, 0.35), STONE),
    ("LeftArm", (-1.55, 2.85, -0.4), (0.8, 1.4, 0.8), STONE),
    ("RightArm", (1.55, 2.85, -0.4), (0.8, 1.4, 0.8), STONE),
    ("LeftGauntlet", (-1.55, 2.2, -0.6), (0.95, 0.6, 0.95), DARK),
    ("RightGauntlet", (1.55, 2.2, -0.6), (0.95, 0.6, 0.95), DARK),
    ("Head", (0, 4.6, 0), (1.5, 1.4, 1.4), STONE),
    ("Visor", (0, 4.55, -0.71), (1.0, 0.65, 0.05), DARK),
    ("VisorGlow", (0, 4.62, -0.74), (0.8, 0.12, 0.04), LAVA, {"material": NEON}),
    ("VisorBarL", (-0.25, 4.45, -0.74), (0.1, 0.35, 0.04), LAVA, {"material": NEON}),
    ("VisorBarM", (0, 4.45, -0.74), (0.1, 0.35, 0.04), LAVA, {"material": NEON}),
    ("VisorBarR", (0.25, 4.45, -0.74), (0.1, 0.35, 0.04), LAVA, {"material": NEON}),
    ("Hood", (0, 4.9, 0.15), (1.8, 1.2, 1.6), (70, 60, 55)),
    ("HoodTop", (0, 5.5, 0.25), (1.2, 0.4, 1.1), (70, 60, 55)),
    ("Scarf", (0, 4.0, -0.1), (2.0, 0.35, 1.6), ROBE_BROWN),
    ("Cape", (0, 2.85, 0.88), (2.2, 2.8, 0.15), (90, 50, 35), {"rotation": (-8, 0, 0)}),
    ("CapeEmbers", (0, 1.45, 1.08), (2.0, 0.15, 0.12), LAVA, {"material": NEON, "rotation": (-8, 0, 0)}),
    ("Lantern", (-0.75, 3.35, -0.88), (0.45, 0.6, 0.4), (60, 50, 40)),
    ("LanternGlow", (-0.75, 3.35, -0.9), (0.3, 0.4, 0.42), EMBER, {"material": NEON}),
    # hamer schuin voor het lichaam
    ("HammerShaft", (0.4, 2.6, -1.15), (0.25, 4.2, 0.25), (80, 55, 40), {"rotation": (0, 0, -50)}),
    ("HammerPommel", (-1.22, 1.25, -1.15), (0.3, 0.3, 0.3), STONE, {"rotation": (0, 0, -50)}),
    ("HammerHead", (2.05, 4.0, -1.15), (1.6, 0.95, 0.95), STONE, {"rotation": (0, 0, -50)}),
    ("HammerCore", (2.05, 4.0, -1.64), (0.55, 0.55, 0.05), LAVA, {"material": NEON, "rotation": (0, 0, -50)}),
    ("HammerFlame", (2.5, 4.4, -1.15), (0.55, 0.7, 0.5), (255, 140, 40), {"material": NEON, "transparency": 0.2, "rotation": (0, 0, -50)}),
    ("Muzzle", (2.05, 4.0, -1.15), (0.2, 0.2, 0.2), (255, 255, 255), {"transparency": 1}),
]

# Kristalmagiër, naar Art/Guardians/Concept_Kristalmagier.jpg: paarse mantel, kristalstaf, runencirkel.
ROBE = (72, 45, 112)
ROBE_DARK = (50, 32, 80)
TRIM = (190, 150, 70)
BLUE = (120, 170, 255)
KRISTALMAGIER = [
    ("TileA", (-0.78, 0.15, -0.78), (1.5, 0.3, 1.5), (125, 122, 116)),
    ("TileB", (0.78, 0.15, -0.78), (1.5, 0.3, 1.5), (110, 108, 104)),
    ("TileC", (-0.78, 0.15, 0.78), (1.5, 0.3, 1.5), (110, 108, 104)),
    ("TileD", (0.78, 0.15, 0.78), (1.5, 0.3, 1.5), (125, 122, 116)),
    ("LeftBoot", (-0.45, 0.55, -0.35), (0.7, 0.5, 0.8), (80, 55, 40)),
    ("RightBoot", (0.45, 0.55, -0.35), (0.7, 0.5, 0.8), (80, 55, 40)),
    ("RobeLower", (0, 1.4, 0), (2.0, 1.6, 1.6), ROBE),
    ("RobeFront", (0, 1.4, -0.81), (0.8, 1.5, 0.05), ROBE_DARK),
    ("RobeTrim", (0, 0.65, 0), (2.05, 0.12, 1.65), TRIM),
    ("Torso", (0, 2.9, 0), (1.8, 1.4, 1.2), ROBE),
    ("Belt", (0, 2.2, 0), (1.85, 0.3, 1.25), (80, 55, 40)),
    ("BeltGem", (0, 2.2, -0.64), (0.3, 0.3, 0.06), BLUE, {"material": NEON}),
    ("LeftShoulder", (-1.1, 3.5, 0), (0.8, 0.45, 1.0), (70, 70, 80)),
    ("RightShoulder", (1.1, 3.5, 0), (0.8, 0.45, 1.0), (70, 70, 80)),
    ("LeftShoulderGem", (-1.1, 3.5, -0.52), (0.22, 0.22, 0.05), BLUE, {"material": NEON}),
    ("RightShoulderGem", (1.1, 3.5, -0.52), (0.22, 0.22, 0.05), BLUE, {"material": NEON}),
    ("LeftArm", (-1.15, 2.9, -0.1), (0.6, 1.3, 0.6), ROBE),
    ("RightArm", (1.45, 3.05, -0.35), (1.3, 0.55, 0.55), ROBE),
    ("RightHand", (2.2, 3.05, -0.35), (0.3, 0.45, 0.45), (225, 190, 150)),
    ("Head", (0, 4.3, 0), (1.5, 1.4, 1.4), (40, 38, 48)),
    ("Mask", (0, 4.25, -0.71), (1.1, 0.8, 0.05), (150, 150, 160)),
    ("LeftEye", (-0.28, 4.38, -0.75), (0.3, 0.14, 0.04), BLUE, {"material": NEON}),
    ("RightEye", (0.28, 4.38, -0.75), (0.3, 0.14, 0.04), BLUE, {"material": NEON}),
    ("Hood", (0, 4.65, 0.12), (1.75, 1.25, 1.55), ROBE_DARK),
    ("HoodTop", (0, 5.25, 0.25), (1.2, 0.45, 1.1), ROBE_DARK),
    ("HoodTrimLeft", (-0.83, 4.55, -0.6), (0.1, 1.2, 0.1), TRIM),
    ("HoodTrimRight", (0.83, 4.55, -0.6), (0.1, 1.2, 0.1), TRIM),
    ("Scarf", (0, 3.7, -0.05), (1.6, 0.3, 1.3), ROBE_DARK),
    ("Cape", (0, 2.65, 0.72), (1.8, 2.8, 0.12), ROBE_DARK, {"rotation": (-6, 0, 0)}),
    # kristalstaf in de linkerhand
    ("Staff", (-1.2, 2.6, -0.35), (0.22, 4.6, 0.22), (95, 65, 40)),
    ("StaffForkLeft", (-1.35, 5.0, -0.35), (0.15, 0.6, 0.15), (95, 65, 40), {"rotation": (0, 0, 20)}),
    ("StaffForkRight", (-1.05, 5.0, -0.35), (0.15, 0.6, 0.15), (95, 65, 40), {"rotation": (0, 0, -20)}),
    ("Crystal", (-1.2, 5.4, -0.35), (0.5, 0.8, 0.5), BLUE, {"material": NEON, "rotation": (0, 45, 0)}),
    ("Muzzle", (-1.2, 5.4, -0.35), (0.2, 0.2, 0.2), (255, 255, 255), {"transparency": 1}),
]
# runencirkel voor de rechterhand: acht korte staafjes in een achthoek
import math as _math
for _k in range(8):
    _a = _math.radians(_k * 45)
    KRISTALMAGIER.append((
        f"Rune{_k + 1}",
        (round(2.95 + 0.75 * _math.cos(_a), 3), round(3.05 + 0.75 * _math.sin(_a), 3), -0.5),
        (0.6, 0.08, 0.05), BLUE,
        {"material": NEON, "transparency": 0.2, "rotation": (0, 0, _k * 45 + 90)},
    ))

# Gehoornde Ridder, naar Art/Guardians/Concept_Gehoornde_Ridder.jpg: hoorns, rode pluim, gloeiend zwaard, schild.
STEEL = (58, 58, 66)
GOLD2 = (205, 160, 60)
RED = (170, 30, 30)
GEHOORNDE_RIDDER = [
    ("LeftBoot", (-0.55, 0.45, -0.1), (1.0, 0.9, 1.3), STEEL),
    ("RightBoot", (0.55, 0.45, -0.1), (1.0, 0.9, 1.3), STEEL),
    ("LeftBootTrim", (-0.55, 0.93, -0.1), (1.05, 0.1, 1.35), GOLD2),
    ("RightBootTrim", (0.55, 0.93, -0.1), (1.05, 0.1, 1.35), GOLD2),
    ("LeftLeg", (-0.5, 1.45, 0), (0.9, 1.1, 0.9), STEEL),
    ("RightLeg", (0.5, 1.45, 0), (0.9, 1.1, 0.9), STEEL),
    ("LeftKnee", (-0.5, 1.5, -0.47), (0.6, 0.5, 0.08), GOLD2),
    ("RightKnee", (0.5, 1.5, -0.47), (0.6, 0.5, 0.08), GOLD2),
    ("Tabard", (0, 1.75, -0.72), (0.8, 1.2, 0.06), RED),
    ("Belt", (0, 2.3, 0), (2.2, 0.35, 1.4), (70, 50, 35)),
    ("Buckle", (0, 2.3, -0.72), (0.45, 0.4, 0.06), GOLD2),
    ("Torso", (0, 3.1, 0), (2.2, 1.5, 1.35), STEEL),
    ("ChestRim", (0, 3.15, -0.69), (1.6, 1.1, 0.05), GOLD2),
    ("ChestPlate", (0, 3.15, -0.72), (1.4, 0.9, 0.05), STEEL),
    ("ChestCrack", (0, 3.15, -0.75), (0.12, 0.7, 0.03), LAVA, {"material": NEON}),
    ("LeftShoulder", (-1.45, 3.75, 0), (1.2, 0.8, 1.4), STEEL),
    ("RightShoulder", (1.45, 3.75, 0), (1.2, 0.8, 1.4), STEEL),
    ("LeftShoulderRim", (-1.45, 3.38, 0), (1.25, 0.15, 1.45), GOLD2),
    ("RightShoulderRim", (1.45, 3.38, 0), (1.25, 0.15, 1.45), GOLD2),
    ("LeftSpike", (-1.45, 4.3, 0), (0.3, 0.5, 0.3), STEEL),
    ("RightSpike", (1.45, 4.3, 0), (0.3, 0.5, 0.3), STEEL),
    ("LeftArm", (-1.45, 2.85, -0.2), (0.75, 1.3, 0.75), STEEL),
    ("RightArm", (1.45, 2.85, -0.5), (0.75, 0.75, 1.3), STEEL),
    ("RightGauntlet", (1.45, 2.85, -1.1), (0.85, 0.85, 0.4), GOLD2),
    # zwaard in de rechterhand, punt omhoog
    ("SwordGrip", (1.45, 2.7, -1.35), (0.22, 0.8, 0.22), (60, 40, 30)),
    ("SwordPommel", (1.45, 2.25, -1.35), (0.3, 0.3, 0.3), GOLD2),
    ("Crossguard", (1.45, 3.15, -1.35), (1.1, 0.22, 0.3), GOLD2),
    ("Blade", (1.45, 4.7, -1.35), (0.55, 2.9, 0.15), (185, 185, 195)),
    ("BladeGlow", (1.45, 4.7, -1.35), (0.18, 2.7, 0.17), LAVA, {"material": NEON}),
    ("Muzzle", (1.45, 4.7, -1.35), (0.2, 0.2, 0.2), (255, 255, 255), {"transparency": 1}),
    # schild aan de linkerkant
    ("ShieldRim", (-1.65, 2.75, -0.92), (2.0, 2.6, 0.15), GOLD2),
    ("Shield", (-1.65, 2.75, -1.0), (1.8, 2.4, 0.2), STEEL),
    ("ShieldPoint", (-1.65, 1.45, -0.98), (0.9, 0.9, 0.2), STEEL, {"rotation": (0, 0, 45)}),
    ("EmblemStem", (-1.65, 2.6, -1.12), (0.22, 1.1, 0.05), LAVA, {"material": NEON}),
    ("EmblemLeft", (-1.9, 3.3, -1.12), (0.2, 0.7, 0.05), LAVA, {"material": NEON, "rotation": (0, 0, 35)}),
    ("EmblemRight", (-1.4, 3.3, -1.12), (0.2, 0.7, 0.05), LAVA, {"material": NEON, "rotation": (0, 0, -35)}),
    # helm met hoorns en pluim
    ("Helmet", (0, 4.5, 0), (1.5, 1.5, 1.5), STEEL),
    ("FacePlate", (0, 4.45, -0.76), (1.1, 1.1, 0.05), GOLD2),
    ("Visor", (0, 4.55, -0.79), (0.85, 0.25, 0.04), (20, 18, 22)),
    ("LeftEye", (-0.22, 4.55, -0.81), (0.28, 0.14, 0.03), LAVA, {"material": NEON}),
    ("RightEye", (0.22, 4.55, -0.81), (0.28, 0.14, 0.03), LAVA, {"material": NEON}),
    ("LeftHornBase", (-0.9, 5.05, 0), (0.35, 0.6, 0.35), (205, 195, 165), {"rotation": (0, 0, 35)}),
    ("LeftHornTip", (-1.12, 5.55, 0), (0.22, 0.55, 0.22), (205, 195, 165), {"rotation": (0, 0, 12)}),
    ("RightHornBase", (0.9, 5.05, 0), (0.35, 0.6, 0.35), (205, 195, 165), {"rotation": (0, 0, -35)}),
    ("RightHornTip", (1.12, 5.55, 0), (0.22, 0.55, 0.22), (205, 195, 165), {"rotation": (0, 0, -12)}),
    ("Plume", (0, 5.45, 0.3), (0.35, 0.7, 1.3), RED),
    ("PlumeTail", (0, 4.95, 1.05), (0.3, 1.0, 0.5), RED, {"rotation": (-30, 0, 0)}),
    ("Cape", (0, 2.85, 0.8), (2.0, 2.9, 0.12), (110, 25, 25), {"rotation": (-6, 0, 0)}),
]

# ---------------------------------------------------------------------------
# De 10 nieuwe Guardians (GDD hoofdstuk 6). Eenvoudige blokmodellen tot de echte modellen er zijn.
# figure() maakt een basis-lijf; per Guardian komen er kenmerkende onderdelen bij.
# ---------------------------------------------------------------------------
def figure(body, legs, head, eye, scale=1.0, wide=1.0):
    def p(x, y, z):
        return (round(x * scale * wide, 3), round(y * scale, 3), round(z * scale, 3))

    def sz(x, y, z):
        return (round(x * scale * wide, 3), round(y * scale, 3), round(z * scale, 3))

    return [
        ("LeftBoot", p(-0.5, 0.4, -0.1), sz(0.9, 0.8, 1.2), legs),
        ("RightBoot", p(0.5, 0.4, -0.1), sz(0.9, 0.8, 1.2), legs),
        ("LeftLeg", p(-0.45, 1.25, 0), sz(0.8, 1.0, 0.8), legs),
        ("RightLeg", p(0.45, 1.25, 0), sz(0.8, 1.0, 0.8), legs),
        ("Torso", p(0, 2.55, 0), sz(1.9, 1.7, 1.1), body),
        ("LeftArm", p(-1.25, 2.6, 0), sz(0.6, 1.5, 0.6), body),
        ("RightArm", p(1.25, 2.6, 0), sz(0.6, 1.5, 0.6), body),
        ("Head", p(0, 4.0, 0), sz(1.35, 1.3, 1.3), head),
        ("LeftEye", p(-0.3, 4.05, -0.66), sz(0.3, 0.15, 0.06), eye, {"material": NEON}),
        ("RightEye", p(0.3, 4.05, -0.66), sz(0.3, 0.15, 0.06), eye, {"material": NEON}),
    ]


def muzzle(x, y, z):
    return ("Muzzle", (x, y, z), (0.2, 0.2, 0.2), (255, 255, 255), {"transparency": 1})


COPPER = (180, 110, 60)
SPARK = (120, 200, 255)
SPARKWRIGHT = figure((90, 75, 60), (60, 50, 45), (225, 190, 150), SPARK) + [
    ("Goggles", (0, 4.25, -0.68), (1.2, 0.35, 0.1), COPPER),
    ("GoggleLensL", (-0.3, 4.25, -0.74), (0.3, 0.25, 0.05), SPARK, {"material": NEON}),
    ("GoggleLensR", (0.3, 4.25, -0.74), (0.3, 0.25, 0.05), SPARK, {"material": NEON}),
    ("Apron", (0, 2.2, -0.58), (1.5, 1.6, 0.06), (120, 85, 55)),
    ("Backpack", (0, 2.8, 0.85), (1.4, 1.6, 0.7), COPPER),
    ("Coil1", (0, 3.85, 0.85), (0.9, 0.15, 0.9), SPARK, {"material": NEON}),
    ("Coil2", (0, 4.15, 0.85), (0.6, 0.15, 0.6), SPARK, {"material": NEON}),
    ("Staff", (1.35, 2.9, -0.55), (0.2, 3.4, 0.2), COPPER),
    ("StaffRing", (1.35, 4.5, -0.55), (0.6, 0.12, 0.6), COPPER),
    ("StaffOrb", (1.35, 4.85, -0.55), (0.55, 0.55, 0.55), SPARK, {"material": NEON}),
    muzzle(1.35, 4.85, -0.55),
]

MOSS = (80, 140, 70)
SHELL = (95, 120, 70)
FRUIT = (255, 210, 90)
MOSSBACK_TENDER = figure((120, 150, 95), (90, 110, 70), (140, 170, 110), (255, 230, 140), scale=0.9, wide=1.2) + [
    ("Shell", (0, 2.7, 0.75), (2.6, 2.2, 1.0), SHELL),
    ("ShellTop", (0, 3.6, 0.55), (2.0, 0.6, 1.2), MOSS, {"material": 1280}),
    ("ShellRidge", (0, 2.7, 1.28), (0.3, 2.0, 0.1), (70, 90, 55)),
    ("Sprout", (0.45, 4.15, 0.55), (0.15, 0.6, 0.15), (60, 150, 60)),
    ("Leaf", (0.65, 4.4, 0.55), (0.6, 0.08, 0.35), (90, 190, 80), {"rotation": (0, 0, 20)}),
    ("Fruit1", (-0.5, 4.05, 0.5), (0.45, 0.45, 0.45), FRUIT, {"material": NEON}),
    ("Fruit2", (0.1, 4.0, 0.85), (0.35, 0.35, 0.35), FRUIT, {"material": NEON}),
    ("Basket", (-1.4, 1.9, -0.4), (0.8, 0.6, 0.8), (150, 110, 60)),
    ("BasketFruit", (-1.4, 2.3, -0.4), (0.5, 0.3, 0.5), FRUIT, {"material": NEON}),
    muzzle(0, 4.4, 0),
]

TROLL = (110, 125, 100)
CRYSTAL_GREEN = (140, 220, 120)
BRAKKA = figure(TROLL, (85, 95, 80), (120, 135, 110), (255, 200, 80), scale=1.25, wide=1.1) + [
    ("TuskL", (-0.35, 4.75, -0.85), (0.15, 0.45, 0.15), (235, 230, 210)),
    ("TuskR", (0.35, 4.75, -0.85), (0.15, 0.45, 0.15), (235, 230, 210)),
    ("Loincloth", (0, 2.1, -0.72), (1.3, 1.1, 0.08), (110, 80, 50)),
    ("BackRock1", (-0.5, 4.0, 0.8), (0.8, 1.0, 0.6), (120, 115, 110), {"rotation": (20, 0, 15)}),
    ("BackRock2", (0.5, 3.6, 0.85), (0.7, 0.9, 0.6), (120, 115, 110), {"rotation": (15, 0, -20)}),
    ("LeftFist", (-1.75, 1.6, -0.3), (1.2, 1.2, 1.2), CRYSTAL_GREEN, {"material": NEON, "transparency": 0.15}),
    ("RightFist", (1.75, 1.6, -0.3), (1.2, 1.2, 1.2), CRYSTAL_GREEN, {"material": NEON, "transparency": 0.15}),
    muzzle(1.75, 1.6, -0.3),
]

ICE = (170, 230, 255)
LYRA = figure((200, 215, 235), (120, 135, 160), (235, 220, 205), ICE) + [
    ("Hood", (0, 4.3, 0.12), (1.6, 1.2, 1.55), (215, 230, 245)),
    ("HoodRim", (0, 4.6, -0.6), (1.4, 0.15, 0.1), ICE, {"material": NEON}),
    ("Cape", (0, 2.4, 0.65), (1.8, 2.8, 0.12), (150, 185, 225), {"rotation": (-6, 0, 0)}),
    ("Scarf", (0, 3.35, -0.1), (1.7, 0.3, 1.25), ICE),
    ("BowUpper", (-1.25, 3.9, -1.0), (0.2, 2.1, 0.2), (220, 235, 250), {"rotation": (20, 0, 0)}),
    ("BowLower", (-1.25, 1.5, -1.0), (0.2, 2.1, 0.2), (220, 235, 250), {"rotation": (-20, 0, 0)}),
    ("BowGem", (-1.25, 2.7, -1.35), (0.35, 0.35, 0.35), ICE, {"material": NEON}),
    ("BowString", (-1.25, 2.7, -0.6), (0.05, 4.2, 0.05), ICE, {"material": NEON}),
    ("Arrow", (-1.25, 2.7, -1.3), (0.1, 0.1, 2.2), ICE, {"material": NEON}),
    muzzle(-1.25, 2.7, -2.5),
]

HEX = (170, 80, 255)
HEXA = figure((60, 40, 80), (45, 30, 60), (225, 200, 220), HEX) + [
    ("Robe", (0, 1.3, 0), (2.0, 2.0, 1.4), (70, 45, 95)),
    ("RobeTrim", (0, 0.35, 0), (2.05, 0.15, 1.45), HEX, {"material": NEON}),
    ("HatBrim", (0, 4.7, 0), (2.2, 0.15, 2.2), (40, 25, 55)),
    ("HatCone", (0, 5.35, 0.1), (1.1, 1.2, 1.1), (40, 25, 55), {"rotation": (-10, 0, 0)}),
    ("HatTip", (0, 6.0, 0.35), (0.5, 0.6, 0.5), (40, 25, 55), {"rotation": (-25, 0, 0)}),
    ("HatBand", (0, 4.85, 0), (1.25, 0.15, 1.25), HEX, {"material": NEON}),
    ("Orb", (1.4, 3.8, -0.9), (0.8, 0.8, 0.8), HEX, {"material": NEON, "transparency": 0.1}),
    ("OrbRing", (1.4, 3.8, -0.9), (1.3, 0.08, 1.3), (230, 180, 255), {"material": NEON, "rotation": (30, 0, 20)}),
    muzzle(1.4, 3.8, -0.9),
]

HOLY = (255, 230, 150)
WHITE = (240, 238, 230)
SERAPHINE = figure(WHITE, (200, 195, 185), (240, 220, 200), HOLY) + [
    ("Dress", (0, 1.3, 0), (2.0, 2.0, 1.4), WHITE),
    ("DressTrim", (0, 0.35, 0), (2.05, 0.15, 1.45), (220, 180, 90)),
    ("Hair", (0, 4.3, 0.25), (1.45, 1.1, 1.2), (250, 225, 160)),
    ("WingL", (-1.5, 3.3, 0.9), (2.2, 2.8, 0.12), (255, 250, 235), {"rotation": (0, -25, 20), "transparency": 0.1}),
    ("WingR", (1.5, 3.3, 0.9), (2.2, 2.8, 0.12), (255, 250, 235), {"rotation": (0, 25, -20), "transparency": 0.1}),
    ("HaloFront", (0, 5.05, -0.55), (1.2, 0.1, 0.1), HOLY, {"material": NEON}),
    ("HaloBack", (0, 5.05, 0.55), (1.2, 0.1, 0.1), HOLY, {"material": NEON}),
    ("HaloLeft", (-0.55, 5.05, 0), (0.1, 0.1, 1.2), HOLY, {"material": NEON}),
    ("HaloRight", (0.55, 5.05, 0), (0.1, 0.1, 1.2), HOLY, {"material": NEON}),
    ("Staff", (1.4, 2.8, -0.4), (0.18, 3.6, 0.18), (220, 180, 90)),
    ("StaffStar", (1.4, 4.75, -0.4), (0.6, 0.6, 0.6), HOLY, {"material": NEON, "rotation": (45, 0, 45)}),
    muzzle(0, 3.0, -0.7),
]

MAGMA = (255, 90, 20)
IGNAR = figure((90, 45, 35), (55, 40, 35), (200, 140, 110), MAGMA, scale=0.9, wide=1.3) + [
    ("Beard", (0, 3.2, -0.62), (1.3, 1.0, 0.25), (180, 60, 25)),
    ("Helmet", (0, 4.2, 0), (1.75, 0.5, 1.7), (70, 65, 70)),
    ("Belly", (0, 2.3, -0.6), (1.6, 0.9, 0.1), (70, 65, 70)),
    ("Cannon", (1.5, 3.4, 0.1), (1.0, 1.0, 2.6), (60, 55, 60), {"rotation": (35, 0, 0)}),
    ("CannonRing", (1.5, 4.05, -0.85), (1.25, 1.25, 0.3), (180, 120, 60), {"rotation": (35, 0, 0)}),
    ("CannonGlow", (1.5, 4.15, -1.0), (0.7, 0.7, 0.1), MAGMA, {"material": NEON, "rotation": (35, 0, 0)}),
    ("Tank", (0, 2.7, 0.85), (1.2, 1.6, 0.7), (70, 65, 70)),
    ("TankGlow", (0, 2.7, 1.22), (0.6, 1.1, 0.05), MAGMA, {"material": NEON}),
    muzzle(1.5, 4.2, -1.05),
]

VOID = (200, 120, 255)
VESPER = figure((35, 28, 45), (25, 20, 32), (200, 190, 200), VOID) + [
    ("Hood", (0, 4.3, 0.12), (1.6, 1.2, 1.55), (30, 24, 40)),
    ("Mask", (0, 3.85, -0.68), (1.1, 0.5, 0.06), (50, 40, 60)),
    ("Cape", (0, 2.3, 0.65), (1.9, 3.0, 0.12), (45, 25, 70), {"rotation": (-10, 0, 0)}),
    ("Sash", (0, 2.1, -0.57), (1.95, 0.3, 0.06), VOID, {"material": NEON}),
    ("BladeL", (-1.3, 2.2, -1.1), (0.12, 0.3, 2.0), VOID, {"material": NEON, "rotation": (-25, 0, 0)}),
    ("BladeR", (1.3, 2.2, -1.1), (0.12, 0.3, 2.0), VOID, {"material": NEON, "rotation": (-25, 0, 0)}),
    ("HiltL", (-1.3, 1.85, -0.2), (0.25, 0.25, 0.5), (60, 50, 70)),
    ("HiltR", (1.3, 1.85, -0.2), (0.25, 0.25, 0.5), (60, 50, 70)),
    muzzle(1.3, 2.6, -2.0),
]

BARK = (95, 70, 45)
LEAF = (90, 220, 110)
SYLVARAN = figure(BARK, (75, 55, 35), (110, 85, 55), LEAF, scale=1.2) + [
    ("Moss", (0, 3.4, -0.1), (2.0, 0.5, 1.3), (70, 130, 60), {"material": 1280}),
    ("Crown", (0, 5.6, 0), (2.4, 1.4, 2.4), (60, 160, 70), {"material": 1280}),
    ("CrownGlow", (0, 6.35, 0), (1.4, 0.5, 1.4), LEAF, {"material": NEON, "transparency": 0.2}),
    ("AntlerL", (-0.9, 6.1, 0), (0.2, 1.4, 0.2), (190, 170, 130), {"rotation": (0, 0, 30)}),
    ("AntlerR", (0.9, 6.1, 0), (0.2, 1.4, 0.2), (190, 170, 130), {"rotation": (0, 0, -30)}),
    ("RootL", (-0.9, 0.2, -0.6), (0.4, 0.4, 1.4), BARK, {"rotation": (0, 30, 0)}),
    ("RootR", (0.9, 0.2, -0.6), (0.4, 0.4, 1.4), BARK, {"rotation": (0, -30, 0)}),
    ("HeartGem", (0, 3.0, -0.68), (0.5, 0.5, 0.1), LEAF, {"material": NEON}),
    muzzle(0, 5.0, 0),
]

SUN = (255, 220, 120)
KAEL = figure((215, 180, 90), (150, 120, 60), (240, 215, 190), SUN, scale=1.15) + [
    ("Chestplate", (0, 3.0, -0.66), (1.8, 1.4, 0.1), (240, 210, 120)),
    ("Core", (0, 3.0, -0.73), (0.6, 0.6, 0.06), SUN, {"material": NEON}),
    ("ShoulderL", (-1.45, 3.75, 0), (1.0, 0.55, 1.2), (240, 210, 120)),
    ("ShoulderR", (1.45, 3.75, 0), (1.0, 0.55, 1.2), (240, 210, 120)),
    ("Cape", (0, 2.6, 0.75), (2.2, 3.4, 0.12), (170, 30, 50), {"rotation": (-6, 0, 0)}),
    ("CrownShard1", (-0.55, 5.4, 0), (0.25, 0.6, 0.25), SUN, {"material": NEON, "rotation": (0, 0, 20)}),
    ("CrownShard2", (0, 5.6, 0), (0.25, 0.8, 0.25), SUN, {"material": NEON}),
    ("CrownShard3", (0.55, 5.4, 0), (0.25, 0.6, 0.25), SUN, {"material": NEON, "rotation": (0, 0, -20)}),
    ("SwordGrip", (1.45, 2.4, -0.9), (0.25, 0.8, 0.25), (80, 50, 30)),
    ("SwordGuard", (1.45, 2.9, -0.9), (1.2, 0.22, 0.3), (240, 210, 120)),
    ("SwordBlade", (1.45, 4.6, -0.9), (0.5, 3.2, 0.15), SUN, {"material": NEON}),
    muzzle(1.45, 4.6, -0.9),
]

SPORE = (140, 255, 90)
CAP = (110, 85, 170)
WOOD = (95, 70, 50)
BRONZE = (150, 110, 60)
GRIMSPORE = figure(WOOD, (70, 50, 35), (45, 35, 55), (205, 160, 255)) + [
    ("Robe", (0, 1.4, 0.05), (2.0, 1.9, 1.35), (75, 55, 70)),
    ("RobeTrim", (0, 0.5, 0.05), (2.05, 0.15, 1.4), SPORE, {"material": NEON, "transparency": 0.2}),
    ("Hood", (0, 4.15, 0.12), (1.6, 1.3, 1.55), (70, 50, 75)),
    ("BeakMask", (0, 3.8, -0.95), (0.35, 0.3, 0.75), BRONZE),
    ("Belt", (0, 2.0, -0.6), (1.95, 0.3, 0.08), (110, 80, 50)),
    ("BeltGem", (0, 2.0, -0.66), (0.35, 0.35, 0.06), BRONZE),
    ("CapUnder", (0, 4.85, 0), (2.7, 0.12, 2.7), SPORE, {"material": NEON, "transparency": 0.1}),
    ("CapBrim", (0, 5.05, 0), (3.0, 0.35, 3.0), CAP),
    ("CapTop", (0, 5.45, 0), (2.2, 0.55, 2.2), CAP),
    ("CapDome", (0, 5.8, 0), (1.3, 0.3, 1.3), CAP),
    ("CapSpot1", (-0.7, 5.75, -0.4), (0.35, 0.1, 0.35), SPORE, {"material": NEON}),
    ("CapSpot2", (0.6, 5.75, 0.3), (0.3, 0.1, 0.3), SPORE, {"material": NEON}),
    ("CapSpot3", (0.1, 5.98, -0.1), (0.3, 0.1, 0.3), SPORE, {"material": NEON}),
    ("ShoulderL", (-1.3, 3.55, 0), (1.0, 0.5, 1.1), (120, 95, 65)),
    ("ShoulderR", (1.3, 3.55, 0), (1.0, 0.5, 1.1), (120, 95, 65)),
    ("ShroomStemL", (-1.45, 3.95, 0.2), (0.15, 0.35, 0.15), (225, 215, 200)),
    ("ShroomCapL", (-1.45, 4.15, 0.2), (0.5, 0.15, 0.5), CAP),
    ("ShroomStemR", (1.4, 3.95, 0.25), (0.15, 0.3, 0.15), (225, 215, 200)),
    ("ShroomCapR", (1.4, 4.12, 0.25), (0.45, 0.15, 0.45), CAP),
    ("ScytheStaff", (-1.4, 2.8, -0.45), (0.22, 4.4, 0.22), WOOD),
    ("ScytheBlade", (-2.0, 4.85, -0.45), (1.5, 0.22, 0.15), (150, 150, 160), {"rotation": (0, 0, -25)}),
    ("ScytheSlime", (-2.35, 4.55, -0.45), (0.25, 0.5, 0.12), SPORE, {"material": NEON, "transparency": 0.15}),
    ("Lantern", (-0.75, 1.75, -0.7), (0.4, 0.55, 0.4), SPORE, {"material": NEON, "transparency": 0.1}),
    ("LanternCap", (-0.75, 2.07, -0.7), (0.5, 0.1, 0.5), BRONZE),
    ("Potion1", (0.55, 1.75, -0.7), (0.35, 0.4, 0.35), SPORE, {"material": NEON, "transparency": 0.2}),
    ("Potion2", (0.9, 1.7, -0.55), (0.3, 0.35, 0.3), SPORE, {"material": NEON, "transparency": 0.2}),
    ("Jug", (1.45, 2.1, -0.7), (0.8, 0.8, 0.8), (110, 75, 45)),
    ("JugSlime", (1.45, 1.25, -0.85), (0.3, 1.0, 0.3), SPORE, {"material": NEON, "transparency": 0.25}),
    ("SlimePuddle", (1.45, 0.08, -0.9), (1.2, 0.1, 1.2), SPORE, {"material": NEON, "transparency": 0.35}),
    muzzle(1.45, 2.5, -0.7),
]

TEST_GUARDIANS = [
    ("Boogschutter", BOOGSCHUTTER),
    ("Kristalmagier", KRISTALMAGIER),
    ("Lavahamer", LAVAHAMER),
    ("GehoorndeRidder", GEHOORNDE_RIDDER),
    ("Sparkwright", SPARKWRIGHT),
    ("MossbackTender", MOSSBACK_TENDER),
    ("Brakka", BRAKKA),
    ("Lyra", LYRA),
    ("Hexa", HEXA),
    ("Seraphine", SERAPHINE),
    ("Ignar", IGNAR),
    ("Grimspore", GRIMSPORE),
    ("Vesper", VESPER),
    ("Sylvaran", SYLVARAN),
    ("Kael", KAEL),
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
        models += b.multi_enemy("Thornmaw", (7, 7, 7), THORNMAW_PARTS)
        return f'<Item class="Folder" referent="{b.referent()}"><Properties><string name="Name">EnemyTemplates</string></Properties>{models}</Item>'

    sp = ROBLOX / "StarterPlayer" / "StarterPlayerScripts"
    write("StarterPlayerScripts.rbxmx", lambda b: "".join(b.item(p) for p in sorted(sp.iterdir())))

    def guardian_templates(b):
        models = "".join(b.guardian_model(name, parts) for name, parts in TEST_GUARDIANS)
        return f'<Item class="Folder" referent="{b.referent()}"><Properties><string name="Name">GuardianTemplates</string></Properties>{models}</Item>'

    write("TestSetup/GuardianTemplates.rbxmx", guardian_templates)
    write("TestSetup/Waypoints.rbxmx", waypoints)
    write("TestSetup/EnemyTemplates.rbxmx", enemy_templates)
