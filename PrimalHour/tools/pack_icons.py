# pack_icons.py (v167): trims the renders from tools/blender/icon_studio.py, adds the ink outline and packs the sheets.
#   py pack_icons.py look <renders> <out.png> [Name ...]     contact sheet on UI blue, to judge by eye
#   py pack_icons.py pack <renders> <outdir>                 the sheets that Config/Icons.luau reads
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops, ImageEnhance

INK = (18, 16, 43)
SHEETS = {
    "UI": "Map Journal Armory Gear Garage Skills GeneLab Quests Store Settings Inventory Crafting Weapons Gadgets Consumables Backpacks Melee Guns Boss All Bone Leaf Ammonite Footprint Fern Coin Amber Heart Scrap Armor Egg Lock",
    "UI2": "Crown Gem Gift CoinStack Chest Lightning RedMoon Ticket Sparkle TwoX Magnet Blueprint Paw Loadouts ThumbsUp Check Close Clock Calendar Fire Skull Revive Bell Keyboard Info Warning Hourglass Speaker DinoHead Target Rocket Trophy",
    "Item": "Credits Amber Fossil Shard Hide Bone Scales AncientResin ApexTooth Scrap KingFang ColossusPlate EmberScale ShadowPelt LureCrystal IronShell MagmaHorn WraithVeil PrimalCore XP Egg DNA Sun Moon Dusk BloodMoon Dawn Backpack Heart Ammo Trophy Unknown",
    "Fish": "PebbleMinnow MudSkipper SpottedGar Armorfish Coelacanth GlowgillEel Dunkleosteus TitanSturgeon SoggyBoot EmberMinnow CinderEel MagmaPuffer ObsidianPike PhoenixKoi MeltedHelmet SunkenChest FishBone ShimmerScale RiverPearl LeviathanScale MoltenScale MagmaPearl ReedRod BoneRod ObsidianRod AmberRod LeviathanRod ReefRepeater RiptideRifle LeviathanRailgun Fishing LavaFishing",
    "Mine": "IronOre JadeShard Sapphire Amethyst Sunstone VoidCrystal Mining Pickaxe StonePick IronPick SapphirePick AmethystPick SunstonePick VoidPick FencePost Flashbang GeodeCarbine PrismScatter SunstoneSaber VoidheartRailgun MedSyringe Adrenaline AutoTurret OreCart IroncladVest JadeguardPlate GeodeCuirass SunforgedMail VoidcrystalAegis Nursery RiftPick EternityPick",
    "Skill": "WeaponDamage RangedDamage MeleeDamage WeakPointDamage ScopedDamage FireDamage ApexDamage UnawareDamage PetDamage SedationPower KillCredits CaptureCredits XPGain AmberYield MaxHealth HealthRegen DamageReduction SprintSpeed MaxStamina StaminaRegen ReviveSpeed BleedOutTime GadgetCooldown ScanRadius Stealth ConsumableHeal TurretPower UltCharge Ultimate",
    "Class": "Ranger FieldMedic Wrangler PaleoEngineer Tracker PyroVulcanist ApexHunter Chronoshifter Beastmaster RiftRod EternityRod WindupKey SpringCoil MammothTusk FrostFeather",
    "Own": "HideVest BonePlate ScaleMail ApexHarness TidescaleVest MagmafinPlate LeviathanScalemail ShadowWeave ColossusBulwark AbyssCarapace WraithShroud KingsMantle IronAegis ClockworkPlate BouncePadding WoollyCoat FrostfeatherMail WarlordPlate CinderMail PrimalWarplate ChronoVest ChronoPlate InfinityArmour Bandage MeatBait FernBundle SmokeBomb TarGrenade TripwireSnare FossilBrush NightVision MotionScanner ScentMask DinoCall GrappleHook FieldSatchel RangerPack ExpeditionPack HaulerFrame ChronosVault Nest EggCompsognathus EggGallimimus EggVelociraptor EggPachycephalosaurus EggTriceratops EggUtahraptor EggTyrannusRex NestCompsognathus NestGallimimus NestVelociraptor NestPachycephalosaurus NestTriceratops NestUtahraptor NestTyrannusRex AbBite AbShake AbRoar AbTail AbStomp AbCharge AbPounce AbSpit AbFly AbDive AbSnatch AbPack",
}


SAME = dict(Credits="Coin", FieldMedic="Consumables", RedMoon="BloodMoon", Inventory="Chest", MaxHealth="Heart", GadgetCooldown="Clock",
            FireDamage="Fire", ReviveSpeed="Revive", Chronoshifter="Hourglass", BleedOutTime="Hourglass", WeakPointDamage="Target",
            PetDamage="Paw", KillCredits="CoinStack", XPGain="XP", AmberYield="Amber", MaxStamina="Lightning", MeleeDamage="Melee",
            RangedDamage="Ammo", TurretPower="AutoTurret")


def grow(alpha, r):
    """fatten a mask by r pixels, round and smooth"""
    a = alpha.filter(ImageFilter.GaussianBlur(r * 0.72))
    return a.point(lambda v: max(0, min(255, int((v - 14) * 7))))


def finish(im, cell=256, pad=7, ink=9):
    """trim, fit, outline: ink all round, thicker below like a sticker with weight"""
    im = im.convert("RGBA")
    a = im.getchannel("A").point(lambda v: 0 if v < 10 else v)
    im.putalpha(a)
    box = a.getbbox()
    im = im.crop(box)
    room = cell - 2 * (pad + ink)
    k = room / max(im.size)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    im = ImageEnhance.Color(im).enhance(1.12)
    im = ImageEnhance.Contrast(im).enhance(1.06)
    big = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    big.paste(im, ((cell - im.width) // 2, (cell - im.height) // 2 - 2))
    a = big.getchannel("A")
    line = grow(a, ink)
    line = ImageChops.lighter(line, ImageChops.offset(line, 0, 4))
    out = Image.new("RGBA", (cell, cell), (*INK, 0))
    out.putalpha(line)
    out.alpha_composite(big)
    return out


def bleed(im):
    """give see-through pixels the ink colour, so Roblox's scaling never draws a pale rim"""
    n = np.array(im)
    n[n[..., 3] == 0, :3] = INK
    return Image.fromarray(n)


def load(d, n):
    p = os.path.join(d, n + ".png")
    return Image.open(p) if os.path.exists(p) else None


mode, src, out, *names = sys.argv[1:]
if mode == "look":
    names = names or sorted(f[:-4] for f in os.listdir(src) if f.endswith(".png"))
    W = 10
    c = 132
    rows = -(-len(names) // W)
    sh = Image.new("RGBA", (W * c, rows * (c + 14)), (43, 74, 214, 255))
    d = ImageDraw.Draw(sh)
    for i, n in enumerate(names):
        x, y = (i % W) * c, (i // W) * (c + 14)
        r = load(src, n)
        if r:
            ic = finish(r)
            sh.alpha_composite(ic.resize((116, 116), Image.LANCZOS), (x + 4, y + 4))
            sh.alpha_composite(ic.resize((28, 28), Image.LANCZOS), (x + 103, y + 92))
        d.text((x + 4, y + c - 6), n, fill="white")
    sh.convert("RGB").save(out)
else:
    # every picture once, 36 to a sheet (6 x 6 cells of 170 px on 1024), + the name lists for Config/Icons.luau
    os.makedirs(out, exist_ok=True)
    order = []
    for ns in SHEETS.values():
        order += [n for n in ns.split() if n not in order and n not in SAME]
    lua = []
    for s in range(0, len(order), 36):
        sh = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
        part = order[s:s + 36]
        for i, n in enumerate(part):
            r = load(src, n)
            if not r:
                print("missing", n)
                continue
            sh.paste(finish(r).resize((170, 170), Image.LANCZOS), ((i % 6) * 170, (i // 6) * 170))
        bleed(sh).save(os.path.join(out, f"icons{s // 36 + 1}.png"))
        lua.append(" ".join(part))
    open(os.path.join(out, "order.txt"), "w").write("\n".join(lua))
    print(len(order), "pictures on", len(lua), "sheets")
