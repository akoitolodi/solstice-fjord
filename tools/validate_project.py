#!/usr/bin/env python3
"""
validate_project.py
Comprehensive regression-proof validator for SolsticeFjord.rbxlx, Luau contracts,
upright Cylinder geometry, zero sphere-tree foliage, FillBlock safety, ScrollingFrame ZIndex, and Rojo config.
"""

from __future__ import annotations

import json
import math
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Dict, List, Set

ROOT_DIR = Path(__file__).resolve().parent.parent
RBXLX_PATH = ROOT_DIR / "SolsticeFjord.rbxlx"
ROJO_PATH = ROOT_DIR / "default.project.json"
SRC_DIR = ROOT_DIR / "src"

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_rbxlx  # noqa: E402

VALID_MATERIALS = set(build_rbxlx.MATERIALS.values())


class ValidationError(Exception):
    pass


def check_orthonormal(cf_el: ET.Element, ctx: str):
    vals = {child.tag: float(child.text or "0") for child in cf_el}
    r00, r01, r02 = vals["R00"], vals["R01"], vals["R02"]
    r10, r11, r12 = vals["R10"], vals["R11"], vals["R12"]
    r20, r21, r22 = vals["R20"], vals["R21"], vals["R22"]

    c0 = (r00, r10, r20)
    c1 = (r01, r11, r21)
    c2 = (r02, r12, r22)

    def dot(a, b):
        return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]

    for idx, c in enumerate((c0, c1, c2)):
        norm = math.sqrt(dot(c, c))
        if abs(norm - 1.0) > 1e-3:
            raise ValidationError(f"{ctx}: CFrame column {idx} not unit length ({norm})")
    if abs(dot(c0, c1)) > 1e-3 or abs(dot(c1, c2)) > 1e-3 or abs(dot(c0, c2)) > 1e-3:
        raise ValidationError(f"{ctx}: CFrame columns not orthogonal")
    det = (
        r00 * (r11 * r22 - r12 * r21)
        - r01 * (r10 * r22 - r12 * r20)
        + r02 * (r10 * r21 - r11 * r20)
    )
    if abs(det - 1.0) > 1e-3:
        raise ValidationError(f"{ctx}: CFrame determinant != +1 ({det})")


def get_item_name(item: ET.Element) -> str:
    props = item.find("Properties")
    if props is not None:
        el = props.find("./string[@name='Name']")
        if el is not None and el.text is not None:
            return el.text
    return ""


def find_child_by_name(parent: ET.Element, name: str) -> ET.Element | None:
    for child in parent.findall("./Item"):
        if get_item_name(child) == name:
            return child
    return None


def find_children_by_class(parent: ET.Element, cls: str) -> List[ET.Element]:
    return [c for c in parent.findall("./Item") if c.attrib.get("class") == cls]


def validate_rbxlx() -> ET.Element:
    if not RBXLX_PATH.exists():
        raise ValidationError(f"Missing {RBXLX_PATH}")

    tree = ET.parse(RBXLX_PATH)
    root = tree.getroot()
    if root.tag != "roblox" or root.attrib.get("version") != "4":
        raise ValidationError("Invalid root <roblox version='4'>")

    referents: Set[str] = set()
    all_items = root.findall(".//Item")
    for item in all_items:
        ref = item.attrib.get("referent")
        if not ref:
            raise ValidationError(f"Item {item.attrib.get('class')} missing referent")
        if ref in referents:
            raise ValidationError(f"Duplicate referent {ref}")
        referents.add(ref)

    ws = root.find("./Item[@class='Workspace']")
    if ws is None:
        raise ValidationError("Missing Workspace service")
    cam_ref_el = ws.find("./Properties/Ref[@name='CurrentCamera']")
    if cam_ref_el is None or cam_ref_el.text not in referents:
        raise ValidationError("Workspace.CurrentCamera Ref invalid or missing")

    terrain = ws.find("./Item[@class='Terrain']")
    if terrain is None:
        raise ValidationError("Missing Workspace.Terrain")
    if terrain.find("./Item[@class='Clouds']") is None:
        raise ValidationError("Terrain missing Clouds child instance")

    ms = root.find("./Item[@class='MaterialService']")
    if ms is None:
        raise ValidationError("Missing MaterialService")
    u22 = ms.find("./Properties/bool[@name='Use2022Materials']")
    if u22 is None or u22.text != "true":
        raise ValidationError("MaterialService.Use2022Materials must be true")

    lighting = root.find("./Item[@class='Lighting']")
    if lighting is None:
        raise ValidationError("Missing Lighting")
    ls = lighting.find("./Properties/token[@name='LightingStyle']")
    if ls is None or ls.text != "0":
        raise ValidationError("Lighting.LightingStyle must be 0 (Realistic)")

    ss = root.find("./Item[@class='SoundService']")
    if ss is None:
        raise ValidationError("Missing SoundService")
    ar = ss.find("./Properties/token[@name='AmbientReverb']")
    if ar is None or ar.text != "16":
        raise ValidationError("SoundService.AmbientReverb must be 16 (Forest)")

    sp = root.find("./Item[@class='StarterPlayer']")
    if sp is None:
        raise ValidationError("Missing StarterPlayer")
    cm = sp.find("./Properties/token[@name='CameraMode']")
    if cm is None or cm.text != "0":
        raise ValidationError("StarterPlayer.CameraMode must be 0 (Classic)")

    part_count = 0
    script_count = 0
    cylinder_count = 0
    light_count = 0
    for item in all_items:
        cls = item.attrib.get("class", "")
        props = item.find("Properties")
        iname = get_item_name(item) or cls

        if props is not None:
            for cf in props.findall("./CoordinateFrame"):
                check_orthonormal(cf, f"{cls}:{iname}")

        if cls in ("Part", "SpawnLocation", "Seat"):
            part_count += 1
            if props.find("./Vector3[@name='Size']") is not None:
                raise ValidationError(f"{iname}: BasePart uses uppercase 'Size' instead of lowercase 'size'")
            sz_el = props.find("./Vector3[@name='size']")
            if sz_el is None:
                raise ValidationError(f"{iname}: missing lowercase <Vector3 name='size'>")
            mat_el = props.find("./token[@name='Material']")
            if mat_el is None or int(mat_el.text or "-1") not in VALID_MATERIALS:
                raise ValidationError(f"{iname}: invalid Material token {mat_el.text if mat_el is not None else None}")
            sh_el = props.find("./token[@name='shape']")
            if sh_el is None or int(sh_el.text or "-1") not in {0, 1, 2, 3, 4}:
                raise ValidationError(f"{iname}: invalid shape token")
            # Strict Upright Cylinder Regression Gate: Cylinders in Roblox extend along local X (so R10 ~ 1 and size Y == Z)
            if int(sh_el.text) == 2:
                cylinder_count += 1
                cf_el = props.find("./CoordinateFrame[@name='CFrame']")
                r10 = float(cf_el.find("R10").text or "0")
                sy = float(sz_el.find("Y").text or "0")
                sz = float(sz_el.find("Z").text or "0")
                if abs(r10) < 0.9:
                    raise ValidationError(f"Cylinder '{iname}' is NOT upright (R10={r10:.3f}, missing rz=pi/2)")
                if abs(sy - sz) > 0.05:
                    raise ValidationError(f"Cylinder '{iname}' asymmetric YZ diameter ({sy} vs {sz})")
        elif cls in ("Script", "LocalScript", "ModuleScript"):
            script_count += 1
            src_el = props.find("./ProtectedString[@name='Source']")
            if src_el is None or not (src_el.text or "").strip():
                raise ValidationError(f"{cls}:{iname}: empty Source")
        elif cls in ("PointLight", "SpotLight"):
            light_count += 1
            if cls == "SpotLight":
                face_el = props.find("./token[@name='Face']")
                if face_el is None or int(face_el.text or "-1") not in {0, 1, 2, 3, 4, 5}:
                    raise ValidationError(f"SpotLight {iname}: invalid NormalId Face token")

    if part_count > 3500:
        raise ValidationError(f"Mobile BasePart cap exceeded: {part_count} > 3500")
    if light_count > 60:
        raise ValidationError(f"Mobile Light cap exceeded: {light_count} > 60")

    print(f"[PASS] XML schema, enums & {cylinder_count} upright Cylinders valid ({len(all_items)} instances, {part_count} BaseParts, {light_count} lights, {script_count} scripts)")
    return root


def strip_luau_comments_and_strings(src: str) -> str:
    i = 0
    n = len(src)
    out: List[str] = []
    while i < n:
        ch = src[i]
        if src.startswith("--", i):
            m = re.match(r"--\[(=*)\[", src[i:])
            if m:
                end_tag = "]" + m.group(1) + "]"
                end_idx = src.find(end_tag, i + len(m.group(0)))
                if end_idx == -1:
                    raise ValidationError("Unterminated long comment")
                i = end_idx + len(end_tag)
                out.append(" ")
                continue
            nl = src.find("\n", i)
            if nl == -1:
                break
            i = nl + 1
            out.append("\n")
            continue
        m_str = re.match(r"\[(=*)\[", src[i:])
        if m_str:
            end_tag = "]" + m_str.group(1) + "]"
            end_idx = src.find(end_tag, i + len(m_str.group(0)))
            if end_idx == -1:
                raise ValidationError("Unterminated long string literal")
            i = end_idx + len(end_tag)
            out.append(' "" ')
            continue
        if ch in ('"', "'", "`"):
            quote = ch
            i += 1
            closed = False
            while i < n:
                if src[i] == "\\":
                    i += 2
                    continue
                if src[i] == quote:
                    i += 1
                    closed = True
                    break
                if src[i] == "\n" and quote != "`":
                    raise ValidationError(f"Unterminated string literal ({quote})")
                i += 1
            if not closed:
                raise ValidationError(f"Unterminated string literal ({quote}) at EOF")
            out.append(' "" ')
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def check_luau_syntax(path: Path, src: str):
    stripped = strip_luau_comments_and_strings(src)

    pairs = {"(": ")", "[": "]", "{": "}"}
    stack: List[str] = []
    for ch in stripped:
        if ch in pairs:
            stack.append(pairs[ch])
        elif ch in (")", "]", "}"):
            if not stack or stack[-1] != ch:
                raise ValidationError(f"{path.name}: mismatched delimiter '{ch}'")
            stack.pop()
    if stack:
        raise ValidationError(f"{path.name}: unclosed delimiter(s) {stack}")

    tokens = re.findall(r"\b[A-Za-z_][A-Za-z0-9_]*\b|\S", stripped)
    block_stack: List[str] = []
    i = 0
    nt = len(tokens)
    while i < nt:
        tok = tokens[i]
        prev = tokens[i - 1] if i > 0 else ""
        if prev in (".", ":"):
            i += 1
            continue
        if tok == "function":
            block_stack.append("function")
        elif tok == "repeat":
            block_stack.append("repeat")
        elif tok == "until":
            if not block_stack or block_stack[-1] != "repeat":
                raise ValidationError(f"{path.name}: unexpected 'until'")
            block_stack.pop()
        elif tok == "do":
            block_stack.append("do")
        elif tok == "if":
            is_expr = prev in ("=", "(", ",", "[", "return", "and", "or", "not", "+", "-", "*", "/", "..")
            block_stack.append("if_expr" if is_expr else "if_stmt")
        elif tok == "else":
            if block_stack and block_stack[-1] == "if_expr":
                block_stack.pop()
        elif tok == "end":
            if not block_stack:
                raise ValidationError(f"{path.name}: unexpected 'end'")
            top = block_stack.pop()
            if top == "repeat":
                raise ValidationError(f"{path.name}: 'repeat' closed by 'end' instead of 'until'")
        i += 1

    if block_stack:
        raise ValidationError(f"{path.name}: unclosed block stack {block_stack}")

    prev_nonempty = ""
    for line_no, raw_line in enumerate(stripped.splitlines(), start=1):
        s = raw_line.strip()
        if not s:
            continue
        if s[0] in ("(", "[") and prev_nonempty:
            safe_prev = bool(
                re.search(
                    r"(?:[([{\,=+\-*/;:]|\.\.|\bif|\belseif|\bwhile|\buntil|\bthen|\belse|\bdo|\breturn|\band|\bor|\bnot)\s*$",
                    prev_nonempty,
                )
                or re.search(r"\bfunction\s*(?:[A-Za-z_][A-Za-z0-9_.:]*)?\s*\([^)]*\)\s*(?::\s*[^\s=]+)?\s*$", prev_nonempty)
            )
            if not safe_prev:
                raise ValidationError(
                    f"{path.name}:{line_no}: ambiguous statement starting with '{s[0]}' after '{prev_nonempty}'"
                )
        prev_nonempty = s


def find_luau_compile() -> str:
    found = shutil.which("luau-compile")
    if found:
        return found
    for cand in (Path("/home/antigravity/.local/bin/luau-compile"), Path.home() / ".local" / "bin" / "luau-compile"):
        if cand.exists() and cand.is_file():
            return str(cand)
    raise ValidationError("luau-compile binary not found on PATH or ~/.local/bin/luau-compile")


def run_luau_compiler_gate(luau_files: List[Path]):
    luau_bin = find_luau_compile()
    for fp in luau_files:
        proc = subprocess.run(
            [luau_bin, "--binary", str(fp)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
            text=True,
            check=False,
        )
        if proc.returncode != 0:
            err_msg = proc.stderr.strip() or f"exit code {proc.returncode}"
            raise ValidationError(f"{fp.name}: luau-compile syntax/compile error:\n{err_msg}")
    print(f"[PASS] Real Luau compiler (luau-compile) compiled all {len(luau_files)} scripts cleanly")


ROBLOX_DATATYPE_WHITELIST: Dict[str, Set[str]] = {
    "UDim": {"new"},
    "UDim2": {"new", "fromScale", "fromOffset"},
    "Vector2": {"new", "zero", "one", "xAxis", "yAxis"},
    "Vector3": {"new", "zero", "one", "xAxis", "yAxis", "zAxis", "FromNormalId", "FromAxis"},
    "CFrame": {
        "new",
        "Angles",
        "fromEulerAnglesXYZ",
        "fromEulerAnglesYXZ",
        "fromOrientation",
        "fromAxisAngle",
        "fromMatrix",
        "lookAt",
        "identity",
    },
    "Color3": {"new", "fromRGB", "fromHSV", "fromHex"},
    "ColorSequence": {"new"},
    "ColorSequenceKeypoint": {"new"},
    "NumberSequence": {"new"},
    "NumberSequenceKeypoint": {"new"},
    "NumberRange": {"new"},
    "Font": {"new", "fromEnum", "fromName", "fromId"},
    "TweenInfo": {"new"},
    "Region3": {"new"},
    "RaycastParams": {"new"},
    "PhysicalProperties": {"new"},
    "Instance": {"new", "fromExisting"},
}

_DATATYPE_RE = re.compile(
    r"(?<![A-Za-z0-9_.:])(" + "|".join(ROBLOX_DATATYPE_WHITELIST.keys()) + r")\.([A-Za-z_][A-Za-z0-9_]*)"
)


def validate_roblox_datatype_apis(path: Path, src: str):
    stripped = strip_luau_comments_and_strings(src)
    for line_no, line in enumerate(stripped.splitlines(), start=1):
        for m in _DATATYPE_RE.finditer(line):
            dtype, member = m.group(1), m.group(2)
            allowed = ROBLOX_DATATYPE_WHITELIST[dtype]
            if member not in allowed:
                raise ValidationError(
                    f"{path.name}:{line_no}: invalid Roblox datatype API '{dtype}.{member}' (allowed: {sorted(allowed)})"
                )


def validate_luau_and_contracts(xml_root: ET.Element):
    luau_files = sorted(SRC_DIR.rglob("*.luau"))
    if len(luau_files) < 19:
        raise ValidationError(f"Expected >= 19 Luau files (including InteractionRegistry & SelfTest), found {len(luau_files)}")
    run_luau_compiler_gate(luau_files)

    prompts_md = ROOT_DIR / "PROMPTS.md"
    if not prompts_md.exists():
        raise ValidationError("Missing PROMPTS.md in project root")

    shared_mods = {p.stem for p in (SRC_DIR / "shared").glob("*.luau")}
    sources: Dict[str, str] = {}
    server_sources: Dict[str, str] = {}
    client_sources: Dict[str, str] = {}
    for fp in luau_files:
        src = fp.read_text(encoding="utf-8")
        check_luau_syntax(fp, src)
        validate_roblox_datatype_apis(fp, src)
        if "MaterialService.Use2022Materials =" in src:
            raise ValidationError(f"{fp.name}: forbidden write to MaterialService.Use2022Materials")
        if ".KeyboardCode" in src:
            raise ValidationError(f"{fp.name}: invalid ProximityPrompt property .KeyboardCode")
        if "SetMaterialColor(Enum.Material.Water" in src:
            raise ValidationError(f"{fp.name}: SetMaterialColor cannot be called with Enum.Material.Water")
        # Check FillBlock sizes never exceed 1024 studs
        for fb_match in re.finditer(r":FillBlock\([^;]+?Vector3\.new\(\s*([0-9.]+)\s*,\s*([0-9.]+)\s*,\s*([0-9.]+)", src):
            for dim_s in fb_match.groups():
                if float(dim_s) > 1024.0:
                    raise ValidationError(f"{fp.name}: FillBlock dimension {dim_s} exceeds safe limit 1024")
        sources[fp.name] = src
        if SRC_DIR / "server" in fp.parents:
            server_sources[fp.name] = src
        elif SRC_DIR / "client" in fp.parents:
            client_sources[fp.name] = src

    # Check GlassHUD mobile ZIndex, layout safety, audio -/+ and zero orphan buttons
    hud_src = sources.get("GlassHUD.client.luau", "")
    for required_snippet in (
        "Enum.ZIndexBehavior.Sibling",
        "sheetBody.ZIndex = 16",
        "btn.ZIndex = z or 10",
        "sheet.Active = true",
        "photoBar.Active = true",
        "veil.Active = false",
        "Interactable = true",
        "UISizeConstraint",
        "_Minus",
        "_Plus",
        "Enum.SortOrder.LayoutOrder",
        "InteractionRegistry.Ready = true",
        "Enum.Font.Nunito",
        "IconCatalog",
        "PlayMenuOpen",
        "PlayMenuClose",
    ):
        if required_snippet not in hud_src:
            raise ValidationError(f"GlassHUD.client.luau missing required gate: {required_snippet}")

    for forbidden_color in ("Color3.new(0, 0, 0)", "Color3.new(1, 1, 1)", "Color3.fromRGB(0, 0, 0)", "Color3.fromRGB(255, 255, 255)"):
        if forbidden_color in hud_src:
            raise ValidationError(f"GlassHUD.client.luau violates DESIGN.md palette rule (contains pure {forbidden_color})")

    if not (ROOT_DIR / "DESIGN.md").exists():
        raise ValidationError("Missing DESIGN.md in project root")
    if "IconCatalog.luau" not in sources:
        raise ValidationError("Missing src/shared/IconCatalog.luau")

    # Every `local <var> = makeButton(` in GlassHUD must be bound via `bindButton(..., <var>, ...)`
    bound_vars = set(re.findall(r"bindButton\([^,]+,\s*([A-Za-z_][A-Za-z0-9_]*)\s*,", hud_src))
    for m in re.finditer(r"local\s+([A-Za-z_][A-Za-z0-9_]*)\s*=\s*makeButton\(", hud_src):
        var_name = m.group(1)
        if var_name not in bound_vars:
            raise ValidationError(f"GlassHUD.client.luau has unbound button variable '{var_name}' (missing bindButton)")

    # Check SelfTest & InteractionRegistry requirements
    if "InteractionRegistry.luau" not in sources:
        raise ValidationError("Missing src/shared/InteractionRegistry.luau")
    selftest_src = sources.get("SelfTest.client.luau", "")
    if not selftest_src:
        raise ValidationError("Missing src/client/SelfTest.client.luau")
    for req_st in (
        "GetGuiObjectsAtPosition",
        "pcall(",
        "[SF-TEST]",
        "RunService:IsStudio()",
        "controls.ExitPhotoMode()",
        "toggleBtn.Visible = isStudio",
        "testGui.Enabled = isStudio",
        "/sftest",
        "SolsticeAssetLog",
    ):
        if req_st not in selftest_src:
            raise ValidationError(f"SelfTest.client.luau missing '{req_st}'")
    if "isStudio or isOwner" in selftest_src:
        raise ValidationError("SelfTest.client.luau must not show visible UI on isStudio or isOwner")

    # Round 2 Part B Atmosphere & Arrival Glide gates
    atmo_src = sources.get("AtmosphereClient.client.luau", "")
    for req_at in ("computeAreaMood", "computeWaterTuning", "lanternLights"):
        if req_at not in atmo_src:
            raise ValidationError(f"AtmosphereClient.client.luau missing '{req_at}'")
    cam_src = sources.get("CameraAndPhoto.client.luau", "")
    if "StartArrivalGlide" not in cam_src:
        raise ValidationError("CameraAndPhoto.client.luau missing StartArrivalGlide handler")

    # Round 2 Part C AmbientLife check
    if "AmbientLife.client.luau" not in sources:
        raise ValidationError("Missing src/client/AmbientLife.client.luau")

    # Round 2 Part D Audio gates (Music channel, normalized SoundCatalog, 26 slots & Audio_MusicMute test)
    cfg_src = sources.get("GameConfig.luau", "")
    if 'id = "Music"' not in cfg_src:
        raise ValidationError("GameConfig.AudioChannels missing 'Music' channel")
    snd_src = sources.get("SoundCatalog.luau", "")
    if "SoundCatalog.MAX_VOLUME" not in snd_src:
        raise ValidationError("SoundCatalog.luau missing MAX_VOLUME normalization constant")
    for req_snd in (
        "OceanSurfDeep", "OceanSurfFoam", "WindLow", "WindGust",
        "ForestBirdsDay", "ForestCricketsNight", "RiverRush", "WaterfallSplash", "CampfireCrackle",
        "MusicDay", "MusicNight", "FootstepGrass", "FootstepWood", "FootstepStone", "FootstepSnow", "FootstepSand",
        "SitDown", "KayakPaddle", "GliderWhoosh", "ShutterClick", "DiscoveryChime",
        "MenuOpen", "MenuClose", "UiTap", "WaterSplash", "FishingBite",
    ):
        if f"{req_snd} =" not in snd_src:
            raise ValidationError(f"SoundCatalog.CustomOverrides missing slot '{req_snd}'")
    if "Audio_MusicMute" not in selftest_src:
        raise ValidationError("SelfTest.client.luau missing Audio_MusicMute check")

    # Round 3 Phase 3 gates (RewardCatalog, CosmeticsAndCabin, DataStore v2 migration, Journal & CozyKit UI + SF-TEST)
    for req_file in ("RewardCatalog.luau", "CosmeticsAndCabin.client.luau"):
        if req_file not in sources:
            raise ValidationError(f"Missing Phase 3 file: {req_file}")
    pds_src = sources.get("PlayerDataService.luau", "")
    for req_pds in ("SolsticeFjord_PlayerData_v2", "SolsticeFjord_PlayerData_v1"):
        if req_pds not in pds_src:
            raise ValidationError(f"PlayerDataService.luau missing '{req_pds}'")
    for req_hud_p3 in ("Journal_Overview", "Journal_Postcards", "Journal_CozyKit", "PostcardSnap"):
        if req_hud_p3 not in hud_src:
            raise ValidationError(f"GlassHUD.client.luau missing Phase 3 gate '{req_hud_p3}'")
    for req_st_p3 in ("Journal_Overview", "Journal_Postcards", "Journal_CozyKit", "CosmeticsAndCabin"):
        if req_st_p3 not in selftest_src:
            raise ValidationError(f"SelfTest.client.luau missing Phase 3 check '{req_st_p3}'")

    # Part 1 gates (AssetCatalog, AssetLoader, slope terrain, Studio-only SelfTest, first-time hint, Winter Hero Props)
    for req_p1 in ("AssetCatalog.luau", "AssetLoader.luau"):
        if req_p1 not in sources:
            raise ValidationError(f"Missing Part 1 file: {req_p1}")
    ac_src = sources.get("AssetCatalog.luau", "")
    if "12222801118" not in ac_src:
        raise ValidationError("AssetCatalog.luau missing PineTree_A ID 12222801118")
    if "MAX_ADDED_PARTS = 5500" not in ac_src:
        raise ValidationError("AssetCatalog.luau MAX_ADDED_PARTS must be 5500 for whole-map tree replacement")
    al_src = sources.get("AssetLoader.luau", "")
    if "SolsticeAssetLog" not in al_src:
        raise ValidationError("AssetLoader.luau missing SolsticeAssetLog Workspace attribute")
    for req_al in ("interleaveNatureByZone", "replacedBroadleaf", "replacedPine", "model.PrimaryPart = nil"):
        if req_al not in al_src:
            raise ValidationError(f"AssetLoader.luau missing '{req_al}'")
    if "model.PrimaryPart = first" in al_src:
        raise ValidationError("AssetLoader.luau must not assign model.PrimaryPart = first (causes sideways tree tipping)")
    tm_src = sources.get("TerrainMath.luau", "")
    if "TerrainMath.slopeAt" not in tm_src:
        raise ValidationError("TerrainMath.luau missing slopeAt")
    if "seenFirstHint" not in pds_src:
        raise ValidationError("PlayerDataService.luau missing seenFirstHint")
    if "MarkFirstHintSeen" not in hud_src:
        raise ValidationError("GlassHUD.client.luau missing MarkFirstHintSeen")
    for req_at_p1 in ("WinterHeroProps", "SolsticeFoliageGroup"):
        if req_at_p1 not in atmo_src:
            raise ValidationError(f"AtmosphereClient.client.luau missing Part 1 hook '{req_at_p1}'")

    # Check WorldBuilder ProximityPrompt & BenchSeat Sit prompt requirements
    wb_src = sources.get("WorldBuilder.luau", "")
    for req_wb in ("ActionText", "ObjectText", "MaxActivationDistance", "RequiresLineOfSight = false", "BenchSeat", '"Sit"'):
        if req_wb not in wb_src:
            raise ValidationError(f"WorldBuilder.luau missing required prompt check '{req_wb}'")

    rep_storage = xml_root.find("./Item[@class='ReplicatedStorage']")
    if rep_storage is None:
        raise ValidationError("Missing ReplicatedStorage")

    if find_child_by_name(rep_storage, "ClientBus") is None:
        raise ValidationError("ReplicatedStorage missing ClientBus BindableEvent")

    remotes_folder = find_child_by_name(rep_storage, "Remotes")
    if remotes_folder is None:
        raise ValidationError("Missing ReplicatedStorage.Remotes")
    rems = find_children_by_class(remotes_folder, "RemoteEvent")
    xml_remotes = {get_item_name(r) for r in rems}
    cfg_remotes = set(re.findall(r'"([A-Za-z]+)"', sources["GameConfig.luau"].split("GameConfig.RemoteNames = {")[1].split("}")[0]))
    if xml_remotes != cfg_remotes:
        raise ValidationError(f"Remote mismatch: XML={xml_remotes} vs GameConfig={cfg_remotes}")

    # Verify BOTH server listener and client listener for every RemoteEvent
    server_all = "\n".join(server_sources.values())
    client_all = "\n".join(client_sources.values())
    for rname in sorted(cfg_remotes):
        # Find local var(s) assigned to this remote on server and client
        srv_vars = re.findall(rf"([A-Za-z_][A-Za-z0-9_]*)\s*=\s*remotesFolder:WaitForChild\(\"{rname}\"\)", server_all)
        cli_vars = re.findall(rf"([A-Za-z_][A-Za-z0-9_]*)\s*=\s*Remotes:WaitForChild\(\"{rname}\"\)", client_all)
        if not srv_vars or not any(f"{v}.OnServerEvent:Connect(" in server_all and f"RegisterServerRemote({v}" in server_all for v in srv_vars):
            raise ValidationError(f"Remote '{rname}' missing server OnServerEvent listener or RegisterServerRemote")
        if not cli_vars or not any(f"{v}.OnClientEvent:Connect(" in client_all and f"RegisterClientRemote({v}" in client_all for v in cli_vars):
            raise ValidationError(f"Remote '{rname}' missing client OnClientEvent listener or RegisterClientRemote")

    # Verify every ClientBus:Fire({ type = "X" }) has a msg.type == "X" handler
    fired_bus_types = set(re.findall(r'clientBus:Fire\(\s*\{\s*type\s*=\s*"([^"]+)"', client_all))
    handled_bus_types = set(re.findall(r'msg\.type\s*==\s*"([^"]+)"', client_all))
    missing_bus = fired_bus_types - handled_bus_types
    if missing_bus:
        raise ValidationError(f"Unhandled ClientBus message types: {sorted(missing_bus)}")

    for fname, src in sources.items():
        for m in re.finditer(r'Remotes:WaitForChild\("([^"]+)"\)', src):
            rname = m.group(1)
            if rname not in cfg_remotes:
                raise ValidationError(f"{fname}: unknown remote '{rname}'")
        for m in re.finditer(r'Modules:WaitForChild\("([^"]+)"\)', src):
            mname = m.group(1)
            if mname not in shared_mods:
                raise ValidationError(f"{fname}: unknown shared module '{mname}'")

    print(f"[PASS] Luau syntax, FillBlock safety, mobile ZIndex, {len(bound_vars)} HUD bindings & contracts valid ({len(luau_files)} files, {len(cfg_remotes)} Remotes)")


def validate_spatial_and_terrain(xml_root: ET.Element):
    ws = xml_root.find("./Item[@class='Workspace']")
    assert ws is not None
    world = find_child_by_name(ws, "SolsticeWorld")
    if world is None:
        raise ValidationError("Workspace missing SolsticeWorld model")

    bridge = find_child_by_name(world, "SolsticeRiverBridge")
    if bridge is None:
        raise ValidationError("SolsticeWorld missing SolsticeRiverBridge")

    spawn = find_child_by_name(bridge, "FjordSpawn")
    if spawn is None or spawn.attrib.get("class") != "SpawnLocation":
        raise ValidationError("Missing FjordSpawn SpawnLocation in SolsticeRiverBridge")

    bench_count = 0
    for item in world.findall(".//Item[@class='Seat']"):
        if get_item_name(item) == "BenchSeat":
            bench_count += 1
    if bench_count < 14:
        raise ValidationError(f"Expected >= 14 BenchSeat instances for Sit prompts, found {bench_count}")

    # Zero Sphere-Tree & Ball-Rock Gate in Nature, WorldDetails & StoryProps
    nature = find_child_by_name(world, "Nature")
    if nature is None:
        raise ValidationError("SolsticeWorld missing Nature model")
    details = find_child_by_name(world, "WorldDetails")
    if details is None:
        raise ValidationError("SolsticeWorld missing WorldDetails model")
    story = find_child_by_name(world, "StoryProps")
    if story is None:
        raise ValidationError("SolsticeWorld missing StoryProps model")
    for folder_name, folder_el in (("Nature", nature), ("WorldDetails", details), ("StoryProps", story)):
        for p in folder_el.findall(".//Item[@class='Part']"):
            sh = p.find("./Properties/token[@name='shape']")
            if sh is not None and int(sh.text or "-1") == 0:
                raise ValidationError(f"Forbidden sphere shape='Ball' in {folder_name}/{get_item_name(p)}")

    expected_heights = [
        ("SouthBridgehead", 0.0, 58.0, 32.0),
        ("NorthBridgehead", 0.0, -58.0, 32.0),
        ("GoldenCoveBeach", -96.0, 56.0, 3.2),
        ("HeadlandLighthouse", -126.0, 168.0, 42.0),
        ("WhisperingPineCamp", 82.0, 114.0, 16.0),
        ("LowerRiverDock", 98.0, 22.0, 3.0),
        ("WaterfallShore", 146.0, 24.0, 19.2),
        ("TimberlineRest", -38.0, -148.0, 74.0),
        ("FrostpeakHotSpring", 58.0, -226.0, 118.0),
        ("GlacierSummit", 164.0, -268.0, 162.0),
    ]
    for pname, x, z, target_y in expected_heights:
        actual = build_rbxlx.terrain_height_at(x, z)
        if abs(actual - target_y) > 0.6:
            raise ValidationError(f"Plateau {pname} height drift: {actual:.2f} vs {target_y:.2f}")

    lh = find_child_by_name(world, "HeadlandLighthouse")
    if lh is None or find_child_by_name(lh, "LighthouseBeaconPivot") is None:
        raise ValidationError("HeadlandLighthouse missing LighthouseBeaconPivot")

    def part_y_bounds(p_el: ET.Element):
        cf = p_el.find("./Properties/CoordinateFrame[@name='CFrame']")
        sz = p_el.find("./Properties/Vector3[@name='size']")
        cy = float(cf.find("Y").text)
        r10 = float(cf.find("R10").text)
        r11 = float(cf.find("R11").text)
        r12 = float(cf.find("R12").text)
        sx = float(sz.find("X").text)
        sy = float(sz.find("Y").text)
        sz_v = float(sz.find("Z").text)
        ey = 0.5 * (abs(r10) * sx + abs(r11) * sy + abs(r12) * sz_v)
        return (cy - ey, cy + ey, cy)

    tree_count = 0
    for item in nature.findall("./Item"):
        iname = get_item_name(item)
        if iname.startswith("FjordPine_") or iname.startswith("FjordDeciduous_"):
            tree_count += 1
            trunk = find_child_by_name(item, "Trunk")
            if trunk is None:
                raise ValidationError(f"{iname} missing Trunk")
            tcf = trunk.find("./Properties/CoordinateFrame[@name='CFrame']")
            tx, tz = float(tcf.find("X").text), float(tcf.find("Z").text)
            if abs(tx) < 15.0 and abs(tz) < 70.0:
                raise ValidationError(f"Tree overlaps bridge corridor at ({tx:.1f}, {tz:.1f})")

            _, trunk_top_y, _ = part_y_bounds(trunk)
            intervals = []
            for p_el in item.findall("./Item"):
                pclass = p_el.attrib.get("class", "")
                if pclass in ("Part", "WedgePart", "CornerWedgePart", "MeshPart") and get_item_name(p_el) != "Trunk":
                    intervals.append(part_y_bounds(p_el))
            if len(intervals) < 4:
                raise ValidationError(f"{iname} has too few foliage parts ({len(intervals)})")
            intervals.sort(key=lambda iv: iv[0])
            if intervals[0][0] >= trunk_top_y - 0.5:
                raise ValidationError(f"{iname} lowest foliage floats above trunk top ({intervals[0][0]:.2f} >= {trunk_top_y - 0.5:.2f})")
            running_max = intervals[0][1]
            for lo, hi, _ in intervals[1:]:
                if lo > running_max - 0.08:
                    raise ValidationError(f"{iname} has floating foliage gap ({lo:.2f} > {running_max - 0.08:.2f})")
                running_max = max(running_max, hi)
            max_foliage_cy = max(cy for _, _, cy in intervals)
            if max_foliage_cy > trunk_top_y + 2.8:
                raise ValidationError(f"{iname} foliage top floats above trunk top ({max_foliage_cy:.2f} > {trunk_top_y + 2.8:.2f})")

    for fp_name in ("CampFirePit", "CoveFirePit", "TimberlineBrazierModel", "FrostpeakHearthModel"):
        fp_el = None
        for cand in world.findall(".//Item[@class='Model']"):
            if get_item_name(cand) == fp_name:
                fp_el = cand
                break
        if fp_el is None:
            raise ValidationError(f"Missing physical firepit model '{fp_name}' in SolsticeWorld")
        logs = [p for p in fp_el.findall("./Item") if get_item_name(p).startswith("FireLog_")]
        coals = [p for p in fp_el.findall("./Item") if get_item_name(p).startswith("EmberCoal_")]
        if len(logs) < 3 or len(coals) < 3:
            raise ValidationError(f"Firepit '{fp_name}' incomplete: logs={len(logs)}, coals={len(coals)}")

    raised_decks = [
        ("TimberDeck", -38.0, -148.0),
        ("BathhouseDeck", 54.0, -214.0),
        ("LagoonViewDeck", 146.0, 18.0),
        ("SummitDeck", 164.0, -268.0),
    ]
    for deck_name, dx, dz in raised_decks:
        deck_el = None
        for cand in world.findall(".//Item[@class='Part']"):
            if get_item_name(cand) == deck_name:
                deck_el = cand
                break
        if deck_el is None:
            raise ValidationError(f"Missing raised landmark deck '{deck_name}'")
        _, deck_top_y, _ = part_y_bounds(deck_el)
        ty = build_rbxlx.terrain_height_at(dx, dz)
        if (deck_top_y - ty) < 1.6:
            raise ValidationError(f"Deck '{deck_name}' clearance too low ({deck_top_y - ty:.2f} < 1.60 above terrain {ty:.2f})")

    print(f"[PASS] Terrain & spatial geometry valid (Spawn on Bridgehead, 10 plateaus verified, {bench_count} BenchSeats, {tree_count} multi-bough clear trees, 4 firepits, 4 raised decks, 0 spheres)")


def validate_rojo():
    if not ROJO_PATH.exists():
        raise ValidationError(f"Missing {ROJO_PATH}")
    data = json.loads(ROJO_PATH.read_text(encoding="utf-8"))
    if "tree" not in data or "name" not in data:
        raise ValidationError("Invalid Rojo JSON")
    paths: List[str] = []

    def walk(node):
        if isinstance(node, dict):
            if "$path" in node:
                paths.append(node["$path"])
            for v in node.values():
                walk(v)

    walk(data["tree"])
    for p in paths:
        if not (ROOT_DIR / p).exists():
            raise ValidationError(f"Rojo $path missing: {p}")
    print(f"[PASS] Rojo manifest valid ({len(paths)} $path mappings verified)")


def main():
    try:
        xml_root = validate_rbxlx()
        validate_luau_and_contracts(xml_root)
        validate_spatial_and_terrain(xml_root)
        validate_rojo()
        print("ALL VALIDATION CHECKS PASSED!")
    except ValidationError as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
