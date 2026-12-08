#!/usr/bin/env python3
"""
build_rbxlx.py
Generates a ready-to-open SolsticeFjord.rbxlx Roblox Studio Place file from src/ Luau scripts
with 5-octave multifractal terrain parity, proper upright Cylinder parts (X-axis rotated +90 deg),
multi-bough Evergreen & seasonal Deciduous foliage, faceted rock crags, and upgraded architecture.
"""

from __future__ import annotations

import math
import random
import uuid
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Dict, List, Optional, Tuple

ROOT_DIR = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT_DIR / "src"
OUT_PATH = ROOT_DIR / "SolsticeFjord.rbxlx"

MATERIALS: Dict[str, int] = {
    "Plastic": 256,
    "SmoothPlastic": 272,
    "Neon": 288,
    "Wood": 512,
    "WoodPlanks": 528,
    "Marble": 784,
    "Basalt": 788,
    "Slate": 800,
    "Concrete": 816,
    "Granite": 832,
    "Pavement": 836,
    "Brick": 848,
    "Pebble": 864,
    "Cobblestone": 880,
    "Rock": 896,
    "CorrodedMetal": 1040,
    "DiamondPlate": 1056,
    "Metal": 1088,
    "Grass": 1280,
    "LeafyGrass": 1284,
    "Sand": 1296,
    "Fabric": 1312,
    "Mud": 1344,
    "Ground": 1360,
    "Asphalt": 1376,
    "Glass": 1568,
    "RoofShingles": 2308,
    "Rubber": 2311,
}

PART_SHAPE: Dict[str, int] = {
    "Ball": 0,
    "Block": 1,
    "Cylinder": 2,
    "Wedge": 3,
    "CornerWedge": 4,
}

NORMAL_ID: Dict[str, int] = {
    "Right": 0,
    "Top": 1,
    "Back": 2,
    "Left": 3,
    "Bottom": 4,
    "Front": 5,
}

LIGHTING_STYLE_REALISTIC = 0
REVERB_FOREST = 16
CAMERA_MODE_CLASSIC = 0

REMOTE_NAMES = [
    "DataSync",
    "PreferenceUpdate",
    "FastTravelRequest",
    "BoatRequest",
    "FishingAction",
    "GliderAction",
    "WorldToast",
    "ProgressionAction",
]

# Mirror TerrainMath.Plateaus & Trails 1:1
PLATEAUS = [
    ("SouthBridgehead", 0.0, 58.0, 32.0, 14.0, 26.0),
    ("NorthBridgehead", 0.0, -58.0, 32.0, 14.0, 26.0),
    ("GoldenCoveBeach", -96.0, 56.0, 3.2, 15.0, 32.0),
    ("HeadlandLighthouse", -126.0, 168.0, 42.0, 18.0, 42.0),
    ("WhisperingPineCamp", 82.0, 114.0, 16.0, 20.0, 38.0),
    ("LowerRiverDock", 98.0, 22.0, 3.0, 9.0, 22.0),
    ("WaterfallShore", 146.0, 24.0, 19.2, 12.0, 28.0),
    ("TimberlineRest", -38.0, -148.0, 74.0, 16.0, 36.0),
    ("FrostpeakHotSpring", 58.0, -226.0, 118.0, 28.0, 48.0),
    ("GlacierSummit", 164.0, -268.0, 162.0, 18.0, 46.0),
]

TRAILS = [
    (0.0, 58.0, 32.0, -52.0, 62.0, 16.0),
    (-52.0, 62.0, 16.0, -96.0, 56.0, 3.2),
    (-96.0, 56.0, 3.2, -112.0, 112.0, 22.0),
    (-112.0, 112.0, 22.0, -126.0, 168.0, 42.0),
    (0.0, 58.0, 32.0, 44.0, 88.0, 24.0),
    (44.0, 88.0, 24.0, 82.0, 114.0, 16.0),
    (82.0, 114.0, 16.0, 88.0, 68.0, 9.5),
    (88.0, 68.0, 9.5, 98.0, 22.0, 3.0),
    (82.0, 114.0, 16.0, 118.0, 68.0, 17.5),
    (118.0, 68.0, 17.5, 146.0, 24.0, 19.2),
    (0.0, -58.0, 32.0, -22.0, -104.0, 53.0),
    (-22.0, -104.0, 53.0, -38.0, -148.0, 74.0),
    (-38.0, -148.0, 74.0, 12.0, -190.0, 96.0),
    (12.0, -190.0, 96.0, 58.0, -226.0, 118.0),
    (58.0, -226.0, 118.0, 112.0, -248.0, 140.0),
    (112.0, -248.0, 140.0, 164.0, -268.0, 162.0),
]


def _clamp01(t: float) -> float:
    return 0.0 if t <= 0.0 else (1.0 if t >= 1.0 else t)


def _smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = _clamp01((x - edge0) / (edge1 - edge0))
    return t * t * (3.0 - 2.0 * t)


def _lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def _fbm2(x: float, z: float) -> float:
    s1 = math.sin(x * 0.013 + z * 0.011) * math.cos(z * 0.015 - x * 0.009)
    s2 = 0.50 * math.sin(x * 0.031 - z * 0.027 + 1.1)
    s3 = 0.25 * math.cos(x * 0.067 + z * 0.059 - 0.8)
    s4 = 0.125 * math.sin(x * 0.129 - z * 0.113 + 2.3)
    s5 = 0.0625 * math.cos(x * 0.241 + z * 0.217 - 1.5)
    return (s1 + s2 + s3 + s4 + s5) / 1.9375


def _ridged2(x: float, z: float) -> float:
    a1 = 1.0 - abs(math.sin(x * 0.009 + z * 0.007))
    a2 = 0.50 * (1.0 - abs(math.cos(x * 0.019 - z * 0.017 + 0.6)))
    a3 = 0.25 * (1.0 - abs(math.sin(x * 0.043 + z * 0.038 - 1.1)))
    return (a1 * a1 + a2 * a2 + a3 * a3) / 1.3125


def _gauss(x: float, z: float, cx: float, cz: float, amp: float, radius: float) -> float:
    dx = x - cx
    dz = z - cz
    return amp * math.exp(-(dx * dx + dz * dz) / (radius * radius))


def river_center_z(x: float) -> float:
    return -12.0 * math.sin(x * 0.014)


def river_half_width(x: float) -> float:
    basin = min(20.0, (x - 128.0) * 0.65) if x > 128.0 else 0.0
    return 20.0 + basin


def terrain_height_at(x: float, z: float) -> float:
    n = _fbm2(x, z)
    rd = _ridged2(x, z)
    north_climb = max(0.0, (-z - 35.0) * 0.27)
    east_climb = max(0.0, (x - 45.0) * 0.14)
    alpine_mask = _smoothstep(-50.0, -220.0, z)
    base_land = 13.0 + north_climb + east_climb + n * 10.5 + rd * 18.0 * alpine_mask

    base_land += _gauss(x, z, 164.0, -268.0, 72.0, 95.0)
    base_land += _gauss(x, z, 265.0, -330.0, 128.0, 96.0)
    base_land += _gauss(x, z, 72.0, -352.0, 118.0, 88.0)
    base_land += _gauss(x, z, -148.0, -295.0, 110.0, 86.0)
    base_land += _gauss(x, z, 275.0, 205.0, 86.0, 115.0)
    base_land += _gauss(x, z, -126.0, 168.0, 52.0, 62.0)

    rim_north = _smoothstep(-320.0, -490.0, z) * _smoothstep(-190.0, 40.0, x) * (75.0 + 46.0 * rd)
    rim_east = _smoothstep(295.0, 485.0, x) * (68.0 + 42.0 * rd)
    rim_se = _smoothstep(260.0, 475.0, z) * _smoothstep(25.0, 185.0, x) * (58.0 + 28.0 * abs(n))
    base_land += rim_north + rim_east + rim_se

    headland_protect = math.exp(-((x + 126.0) ** 2 + (z - 168.0) ** 2) / (58.0 * 58.0))
    ocean_drop_t = _smoothstep(-62.0, -145.0, x) * (1.0 - headland_protect * 0.92)
    seabed = -22.0 + n * 2.8
    h = _lerp(base_land, seabed, ocean_drop_t)

    if -118.0 < x < -78.0 and 15.0 < z < 105.0:
        cove_t = _smoothstep(105.0, 70.0, z) * _smoothstep(-78.0, -96.0, x)
        h = _lerp(h, _lerp(6.0, -4.5, _smoothstep(-82.0, -116.0, x)), cove_t * 0.65)

    west_fade = _smoothstep(-380.0, -504.0, x)
    if west_fade > 0.001:
        h = _lerp(h, -18.0, west_fade)
    sw_fade = _smoothstep(380.0, 504.0, z) * _smoothstep(40.0, -120.0, x)
    if sw_fade > 0.001:
        h = _lerp(h, -18.0, sw_fade)

    trail_w_total = 0.0
    trail_h_sum = 0.0
    for ax, az, ay, bx, bz, by in TRAILS:
        abx = bx - ax
        abz = bz - az
        len_sq = abx * abx + abz * abz
        if len_sq > 1.0:
            proj = _clamp01(((x - ax) * abx + (z - az) * abz) / len_sq)
            px = ax + abx * proj
            pz = az + abz * proj
            dist = math.sqrt((x - px) ** 2 + (z - pz) ** 2)
            if dist < 19.0:
                w = 1.0 - _smoothstep(7.0, 19.0, dist)
                trail_w_total += w
                trail_h_sum += _lerp(ay, by, proj) * w
    if trail_w_total > 0.001:
        h = _lerp(h, trail_h_sum / trail_w_total, _clamp01(trail_w_total) * 0.92)

    for _, px, pz, py, flat_r, blend_r in PLATEAUS:
        dist = math.sqrt((x - px) ** 2 + (z - pz) ** 2)
        if dist < blend_r:
            w = 1.0 - _smoothstep(flat_r, blend_r, dist)
            h = _lerp(h, py, w)

    rc_z = river_center_z(x)
    r_hw = river_half_width(x)
    dz = abs(z - rc_z)
    if x < 127.0 and dz < r_hw + 9.0:
        bank_t = 1.0 - _smoothstep(r_hw - 2.0, r_hw + 9.0, dz)
        end_fade = 1.0 - _smoothstep(115.0, 126.0, x)
        gorge_bed = -8.0 + _fbm2(x * 1.4, z * 1.4) * 1.4
        h = _lerp(h, min(h, gorge_bed), bank_t * end_fade)

    wf_dist = math.sqrt((x - 158.0) ** 2 + (z + 10.0) ** 2)
    if wf_dist < 38.0:
        if wf_dist < 26.0:
            h = _lerp(h, 11.5, 1.0 - _smoothstep(14.0, 26.0, wf_dist))
        if 118.0 <= x <= 136.0 and abs(z + 10.0) < 16.0:
            spill_t = 1.0 - _smoothstep(7.0, 16.0, abs(z + 10.0))
            lip_y = _lerp(-6.0, 16.6, _smoothstep(120.0, 132.0, x))
            h = _lerp(h, lip_y, spill_t)

    hs_dist = math.sqrt((x - 44.0) ** 2 + (z + 222.0) ** 2)
    if hs_dist < 15.0:
        h = _lerp(h, 113.2, 1.0 - _smoothstep(7.0, 13.5, hs_dist))

    return h


stats = {"parts": 0, "models": 0, "scripts": 0, "lights": 0}


def next_ref() -> str:
    return "RBX" + uuid.uuid4().hex.upper()


def cframe_from_euler(x: float, y: float, z: float, rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> Tuple[float, ...]:
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)

    r00 = cy * cz
    r01 = -cy * sz
    r02 = sy

    r10 = cx * sz + sx * sy * cz
    r11 = cx * cz - sx * sy * sz
    r12 = -sx * cy

    r20 = sx * sz - cx * sy * cz
    r21 = sx * cz + cx * sy * sz
    r22 = cx * cy
    return (x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22)


def cframe_look_at(eye: Tuple[float, float, float], target: Tuple[float, float, float]) -> Tuple[float, ...]:
    ex, ey, ez = eye
    tx, ty, tz = target
    fx, fy, fz = tx - ex, ty - ey, tz - ez
    flen = math.sqrt(fx * fx + fy * fy + fz * fz)
    if flen < 1e-6:
        return cframe_from_euler(ex, ey, ez)
    fx, fy, fz = fx / flen, fy / flen, fz / flen
    zx, zy, zz = -fx, -fy, -fz
    ux, uy, uz = 0.0, 1.0, 0.0
    xx = uy * zz - uz * zy
    xy = uz * zx - ux * zz
    xz = ux * zy - uy * zx
    xlen = math.sqrt(xx * xx + xy * xy + xz * xz)
    if xlen < 1e-6:
        xx, xy, xz = 1.0, 0.0, 0.0
    else:
        xx, xy, xz = xx / xlen, xy / xlen, xz / xlen
    yx = zy * xz - zz * xy
    yy = zz * xx - zx * xz
    yz = zx * xy - zy * xx
    return (ex, ey, ez, xx, yx, zx, xy, yy, zy, xz, yz, zz)


def rgb_uint8(r: int, g: int, b: int) -> str:
    return str((0xFF << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF))


def add_prop(props_el: ET.Element, tag: str, name: str, text: Optional[str] = None) -> ET.Element:
    el = ET.SubElement(props_el, tag, {"name": name})
    if text is not None:
        el.text = text
    return el


def add_vec3(props_el: ET.Element, name: str, x: float, y: float, z: float):
    el = ET.SubElement(props_el, "Vector3", {"name": name})
    ET.SubElement(el, "X").text = f"{x:.6g}"
    ET.SubElement(el, "Y").text = f"{y:.6g}"
    ET.SubElement(el, "Z").text = f"{z:.6g}"


def add_cframe(props_el: ET.Element, name: str, cf: Tuple[float, ...]):
    el = ET.SubElement(props_el, "CoordinateFrame", {"name": name})
    for cname, val in zip(["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"], cf):
        ET.SubElement(el, cname).text = f"{val:.6g}"


def add_color3(props_el: ET.Element, name: str, r: int, g: int, b: int):
    el = ET.SubElement(props_el, "Color3", {"name": name})
    ET.SubElement(el, "R").text = f"{r / 255.0:.6f}"
    ET.SubElement(el, "G").text = f"{g / 255.0:.6f}"
    ET.SubElement(el, "B").text = f"{b / 255.0:.6f}"


def make_item(parent: ET.Element, cls: str, name: str, ref: Optional[str] = None) -> Tuple[ET.Element, ET.Element]:
    item = ET.SubElement(parent, "Item", {"class": cls, "referent": ref or next_ref()})
    props = ET.SubElement(item, "Properties")
    add_prop(props, "string", "Name", name)
    return item, props


def make_part(
    parent: ET.Element,
    name: str,
    size: Tuple[float, float, float],
    cf: Tuple[float, ...],
    color: Tuple[int, int, int],
    material: str = "SmoothPlastic",
    anchored: bool = True,
    can_collide: bool = True,
    transparency: float = 0.0,
    reflectance: float = 0.0,
    cast_shadow: bool = True,
    shape: str = "Block",
    class_name: str = "Part",
    can_touch: bool = True,
    can_query: bool = True,
) -> Tuple[ET.Element, str]:
    ref = next_ref()
    item, props = make_item(parent, class_name, name, ref)
    add_prop(props, "bool", "Anchored", "true" if anchored else "false")
    add_cframe(props, "CFrame", cf)
    add_prop(props, "bool", "CanCollide", "true" if can_collide else "false")
    if not can_touch:
        add_prop(props, "bool", "CanTouch", "false")
    if not can_query:
        add_prop(props, "bool", "CanQuery", "false")
    add_prop(props, "bool", "CastShadow", "true" if cast_shadow else "false")
    add_prop(props, "Color3uint8", "Color3uint8", rgb_uint8(*color))
    add_prop(props, "token", "Material", str(MATERIALS[material]))
    add_prop(props, "float", "Reflectance", f"{reflectance:.4g}")
    add_prop(props, "float", "Transparency", f"{transparency:.4g}")
    add_prop(props, "token", "TopSurface", "0")
    add_prop(props, "token", "BottomSurface", "0")
    add_prop(props, "token", "shape", str(PART_SHAPE[shape]))
    add_vec3(props, "size", *size)
    if class_name == "SpawnLocation":
        add_prop(props, "int", "Duration", "0")
        add_prop(props, "bool", "Enabled", "true")
    stats["parts"] += 1
    return item, ref


def make_vertical_cylinder(
    parent: ET.Element,
    name: str,
    diameter: float,
    height: float,
    x: float,
    y: float,
    z: float,
    color: Tuple[int, int, int],
    material: str = "Wood",
    ry: float = 0.0,
    can_collide: bool = True,
    transparency: float = 0.0,
    cast_shadow: bool = True,
    tilt_x: float = 0.0,
    tilt_z: float = 0.0,
) -> Tuple[ET.Element, str]:
    """In Roblox, Cylinder parts extend along local X. Always place height along X and rotate rz = pi/2."""
    tx = max(-0.085, min(0.085, tilt_x))
    tz = max(-0.085, min(0.085, tilt_z))
    return make_part(
        parent,
        name,
        (height, diameter, diameter),
        cframe_from_euler(x, y, z, tx, ry, math.pi / 2.0 + tz),
        color,
        material,
        can_collide=can_collide,
        transparency=transparency,
        cast_shadow=cast_shadow,
        shape="Cylinder",
    )


def add_string_value(parent: ET.Element, name: str, value: str):
    _, props = make_item(parent, "StringValue", name)
    add_prop(props, "string", "Value", value)


def make_model(parent: ET.Element, name: str) -> ET.Element:
    stats["models"] += 1
    item, _ = make_item(parent, "Model", name)
    return item


def add_point_light(parent: ET.Element, name: str, color: Tuple[int, int, int], brightness: float, light_range: float):
    _, props = make_item(parent, "PointLight", name)
    add_color3(props, "Color", *color)
    add_prop(props, "float", "Brightness", f"{brightness:.4g}")
    add_prop(props, "float", "Range", f"{light_range:.4g}")
    add_prop(props, "bool", "Shadows", "false")
    stats["lights"] += 1


def add_spot_light(parent: ET.Element, name: str, color: Tuple[int, int, int], brightness: float, light_range: float, angle: float, face: str):
    _, props = make_item(parent, "SpotLight", name)
    add_color3(props, "Color", *color)
    add_prop(props, "float", "Brightness", f"{brightness:.4g}")
    add_prop(props, "float", "Range", f"{light_range:.4g}")
    add_prop(props, "float", "Angle", f"{angle:.4g}")
    add_prop(props, "token", "Face", str(NORMAL_ID[face]))
    add_prop(props, "bool", "Shadows", "true")
    stats["lights"] += 1


def build_lantern_post(parent: ET.Element, name: str, x: float, y: float, z: float, height: float = 6.5):
    m = make_model(parent, name)
    make_part(m, "PostBase", (0.85, 1.0, 0.85), cframe_from_euler(x, y + 0.3, z), (76, 80, 88), "Granite")
    make_vertical_cylinder(m, "PostShaft", 0.38, height, x, y + height * 0.5, z, (52, 56, 62), "Metal")
    make_part(m, "CapRoof", (1.25, 0.32, 1.25), cframe_from_euler(x, y + height + 0.52, z), (48, 52, 58), "Metal")
    bulb, _ = make_part(
        m,
        "Bulb",
        (0.68, 0.72, 0.68),
        cframe_from_euler(x, y + height + 0.08, z),
        (255, 206, 134),
        "Neon",
        can_collide=False,
        cast_shadow=False,
    )
    add_point_light(bulb, "LanternGlow", (255, 198, 122), 2.2, 26.0)


def build_bench(parent: ET.Element, name: str, x: float, y: float, z: float, yaw: float = 0.0):
    m = make_model(parent, name)
    cy, sy = math.cos(yaw), math.sin(yaw)

    def off(lx: float, ly: float, lz: float) -> Tuple[float, ...]:
        wx = x + lx * cy + lz * sy
        wz = z - lx * sy + lz * cy
        return cframe_from_euler(wx, y + ly, wz, 0, yaw, 0)

    make_part(m, "BenchSeat", (4.8, 0.45, 1.6), off(0, 1.25, 0), (138, 92, 56), "WoodPlanks", class_name="Seat")
    make_part(m, "BenchBack", (4.8, 1.2, 0.32), off(0, 2.05, 0.68), (126, 82, 48), "WoodPlanks")
    make_part(m, "LegL", (0.4, 1.15, 1.4), off(-2.0, 0.58, 0), (54, 58, 64), "Metal")
    make_part(m, "LegR", (0.4, 1.15, 1.4), off(2.0, 0.58, 0), (54, 58, 64), "Metal")


def build_campfire_structure(parent: ET.Element, name: str, x: float, y: float, z: float, style: str = "stone_ring"):
    fm = make_model(parent, name)
    log_cfgs = [
        (0.0, 0.0, 0.0, 0.92, 0.25, 0.35),
        (0.0, 0.0, 0.0, 0.92, 1.82, -0.35),
        (0.0, 0.0, 0.0, -0.92, 0.98, 0.32),
        (0.0, 0.0, 0.0, -0.92, 2.55, -0.32),
    ]
    coal_offsets = [
        (-0.42, 0.0, -0.22),
        (0.38, 0.0, 0.26),
        (-0.18, 0.0, 0.44),
        (0.45, 0.0, -0.36),
        (0.0, 0.0, 0.02),
    ]

    if style == "brazier":
        bowl_y = y + 1.05
        for idx, (lx, lz) in enumerate([(-1.05, -1.05), (1.05, -1.05), (1.05, 1.05), (-1.05, 1.05)], start=1):
            ang = math.atan2(lz, lx)
            make_part(
                fm,
                f"BrazierLeg_{idx}",
                (0.28, 1.35, 0.28),
                cframe_from_euler(x + lx, y + 0.62, z + lz, -0.14 * math.sin(ang), ang, 0.14 * math.cos(ang)),
                (42, 46, 52),
                "Metal",
            )
        make_vertical_cylinder(fm, "BrazierBowl", 3.2, 0.72, x, bowl_y, z, (46, 50, 56), "Metal")
        make_vertical_cylinder(fm, "BrazierRim", 3.55, 0.20, x, y + 1.42, z, (56, 60, 68), "Metal")
        make_vertical_cylinder(fm, "AshBed", 2.7, 0.18, x, y + 1.44, z, (46, 44, 46), "Slate", can_collide=False, cast_shadow=False)
        log_y, coal_y = y + 1.82, y + 1.56
    elif style == "hearth":
        make_part(fm, "HearthPlinth", (4.2, 0.55, 4.2), cframe_from_euler(x, y + 0.28, z), (106, 112, 120), "Granite")
        for i in range(8):
            ang = i * (math.pi / 4.0)
            make_part(
                fm,
                f"HearthStone_{i+1}",
                (1.18, 0.78, 0.98),
                cframe_from_euler(x + math.cos(ang) * 1.85, y + 0.72, z + math.sin(ang) * 1.85, 0.0, ang, 0.0),
                (118, 124, 132) if i % 2 == 0 else (102, 108, 116),
                "Granite",
            )
        make_part(fm, "IronGrate", (2.2, 0.14, 2.2), cframe_from_euler(x, y + 0.62, z), (46, 50, 56), "Metal", can_collide=False)
        make_vertical_cylinder(fm, "AshBed", 2.8, 0.18, x, y + 0.58, z, (46, 44, 46), "Slate", can_collide=False, cast_shadow=False)
        log_y, coal_y = y + 0.98, y + 0.74
    else:
        make_vertical_cylinder(fm, "AshBed", 3.8, 0.22, x, y + 0.10, z, (46, 44, 46), "Slate", can_collide=False, cast_shadow=False)
        for i in range(8):
            ang = i * (math.pi / 4.0)
            make_part(
                fm,
                f"RingRock_{i+1}",
                (1.25, 0.85, 1.05),
                cframe_from_euler(x + math.cos(ang) * 2.15, y + 0.34, z + math.sin(ang) * 2.15, 0.08 * ((i % 2) * 2 - 1), ang + 0.4, 0.0),
                (104, 108, 114) if i % 2 == 0 else (92, 96, 102),
                "Rock",
            )
        log_y, coal_y = y + 0.58, y + 0.26

    for idx, (_, _, _, tx, ry, tz) in enumerate(log_cfgs, start=1):
        ox = math.cos(ry) * 0.28
        oz = math.sin(ry) * 0.28
        make_part(
            fm,
            f"FireLog_{idx}",
            (0.42, 0.38, 2.5),
            cframe_from_euler(x + ox, log_y, z + oz, tx, ry, tz),
            (56, 38, 28),
            "Wood",
            can_collide=False,
        )

    for idx, (cx_o, _, cz_o) in enumerate(coal_offsets, start=1):
        col = (255, 126, 36) if idx % 2 == 1 else (255, 174, 64)
        make_part(
            fm,
            f"EmberCoal_{idx}",
            (0.48, 0.28, 0.44),
            cframe_from_euler(x + cx_o, coal_y, z + cz_o, 0.12 * idx, idx * 0.7, -0.08),
            col,
            "Neon",
            can_collide=False,
            cast_shadow=False,
        )


def build_faceted_boulder(parent: ET.Element, name: str, x: float, y: float, z: float, scale: float, color: Tuple[int, int, int], mat: str, rng: random.Random):
    bm = make_model(parent, name)
    make_part(
        bm,
        "CragCore",
        (scale * 1.4, scale * 0.9, scale * 1.2),
        cframe_from_euler(x, y + scale * 0.15, z, rng.uniform(-0.25, 0.25), rng.uniform(0, 6.28), rng.uniform(-0.25, 0.25)),
        color,
        mat,
        shape="Block",
    )
    make_part(
        bm,
        "CragSlope",
        (scale * 1.1, scale * 0.95, scale * 1.0),
        cframe_from_euler(x + scale * 0.3, y + scale * 0.35, z - scale * 0.2, rng.uniform(-0.2, 0.2), rng.uniform(0, 6.28), rng.uniform(-0.2, 0.2)),
        color,
        mat,
        shape="Wedge",
    )


def build_cable_span(parent: ET.Element, prefix: str, p0: Tuple[float, float, float], p1: Tuple[float, float, float], sag: float, segments: int, diameter: float):
    x0, y0, z0 = p0
    x1, y1, z1 = p1
    pts = []
    for i in range(segments + 1):
        t = i / segments
        pts.append((_lerp(x0, x1, t), _lerp(y0, y1, t) - sag * 4.0 * t * (1.0 - t), _lerp(z0, z1, t)))
    for i in range(segments):
        a = pts[i]
        b = pts[i + 1]
        mid = ((a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5, (a[2] + b[2]) * 0.5)
        dist = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 + (b[2] - a[2]) ** 2)
        make_part(
            parent,
            f"{prefix}_{i+1}",
            (diameter, diameter, dist + 0.15),
            cframe_look_at(mid, b),
            (64, 70, 78),
            "Metal",
            can_collide=False,
        )


def build_solstice_bridge(world_root: ET.Element):
    bm = make_model(world_root, "SolsticeRiverBridge")

    make_part(bm, "SouthVistaTerrace", (28.0, 3.0, 16.0), cframe_from_euler(0, 32.5, 61.5), (126, 128, 132), "Granite")
    make_part(bm, "SouthStairStep1", (16.0, 1.4, 3.0), cframe_from_euler(0, 32.6, 70.5), (122, 124, 128), "Cobblestone")
    make_part(bm, "SouthStairStep2", (16.0, 1.0, 3.0), cframe_from_euler(0, 32.1, 73.0), (122, 124, 128), "Cobblestone")

    make_part(
        bm,
        "FjordSpawn",
        (8.0, 0.4, 8.0),
        cframe_look_at((0.0, 34.2, 62.0), (-12.0, 34.2, 10.0)),
        (146, 134, 114),
        "Granite",
        transparency=1.0,
        can_collide=False,
        cast_shadow=False,
        class_name="SpawnLocation",
    )

    make_part(bm, "NorthVistaTerrace", (24.0, 3.0, 14.0), cframe_from_euler(0, 32.5, -60.5), (126, 128, 132), "Granite")
    make_part(bm, "NorthStairStep1", (14.0, 1.4, 3.0), cframe_from_euler(0, 32.6, -68.5), (122, 124, 128), "Cobblestone")
    make_part(bm, "NorthStairStep2", (14.0, 1.0, 3.0), cframe_from_euler(0, 32.1, -71.0), (122, 124, 128), "Cobblestone")

    make_part(bm, "DeckSteelBeamL", (1.2, 2.2, 110.0), cframe_from_euler(-6.6, 32.8, 0), (62, 68, 76), "Metal")
    make_part(bm, "DeckSteelBeamR", (1.2, 2.2, 110.0), cframe_from_euler(6.6, 32.8, 0), (62, 68, 76), "Metal")
    make_part(bm, "BridgePlankDeck", (13.4, 0.9, 108.0), cframe_from_euler(0, 33.55, 0), (144, 98, 62), "WoodPlanks")
    make_part(bm, "CurbL", (0.7, 0.7, 108.0), cframe_from_euler(-6.35, 34.35, 0), (112, 74, 46), "Wood")
    make_part(bm, "CurbR", (0.7, 0.7, 108.0), cframe_from_euler(6.35, 34.35, 0), (112, 74, 46), "Wood")

    for side_x, tag in [(-6.4, "W"), (6.4, "E")]:
        make_part(bm, f"RailTop_{tag}1", (0.35, 0.3, 49.0), cframe_from_euler(side_x, 37.2, -29.5), (108, 70, 44), "Wood")
        make_part(bm, f"RailTop_{tag}2", (0.35, 0.3, 49.0), cframe_from_euler(side_x, 37.2, 29.5), (108, 70, 44), "Wood")
        make_part(bm, f"RailMid_{tag}1", (0.25, 0.2, 49.0), cframe_from_euler(side_x, 35.8, -29.5), (108, 70, 44), "Wood")
        make_part(bm, f"RailMid_{tag}2", (0.25, 0.2, 49.0), cframe_from_euler(side_x, 35.8, 29.5), (108, 70, 44), "Wood")
        for bz in range(-52, 54, 8):
            if abs(bz) > 6:
                make_part(bm, f"Baluster_{tag}_{bz}", (0.24, 3.0, 0.24), cframe_from_euler(side_x, 35.6, float(bz)), (98, 64, 40), "Wood")

    for b_dir, bname in [(-1, "WestSunsetBalcony"), (1, "EastCanyonBalcony")]:
        bx = b_dir * 9.8
        make_part(bm, bname, (6.8, 0.85, 11.0), cframe_from_euler(bx, 33.55, 0), (148, 102, 66), "WoodPlanks")
        make_part(bm, f"{bname}_GlassOuter", (0.2, 3.0, 10.6), cframe_from_euler(b_dir * 13.0, 35.5, 0), (206, 228, 244), "Glass", transparency=0.62, cast_shadow=False)
        make_part(bm, f"{bname}_RailCapOuter", (0.4, 0.3, 11.0), cframe_from_euler(b_dir * 13.0, 37.1, 0), (108, 70, 44), "Wood")
        make_part(bm, f"{bname}_RailN", (6.8, 0.3, 0.35), cframe_from_euler(bx, 37.1, -5.3), (108, 70, 44), "Wood")
        make_part(bm, f"{bname}_RailS", (6.8, 0.3, 0.35), cframe_from_euler(bx, 37.1, 5.3), (108, 70, 44), "Wood")
        build_bench(bm, f"{bname}_Bench", bx, 34.0, 3.2, yaw=0.0 if b_dir < 0 else math.pi)

    for tz, tname in [(-34.0, "NorthTower"), (34.0, "SouthTower")]:
        for side_x, sname in [(-6.8, "W"), (6.8, "E")]:
            make_part(bm, f"{tname}_{sname}_Pier", (3.8, 46.0, 4.8), cframe_from_euler(side_x, 12.0, tz), (112, 116, 122), "Granite")
            make_part(bm, f"{tname}_{sname}_Plinth", (4.6, 5.0, 5.6), cframe_from_euler(side_x, 34.0, tz), (96, 100, 108), "Slate")
            make_part(bm, f"{tname}_{sname}_Column", (2.4, 29.0, 2.8), cframe_from_euler(side_x, 49.5, tz), (124, 128, 134), "Granite")
            make_part(bm, f"{tname}_{sname}_Cap", (3.1, 1.4, 3.4), cframe_from_euler(side_x, 64.5, tz), (92, 62, 42), "Wood")
        make_part(bm, f"{tname}_ArchBeam", (15.6, 2.2, 2.4), cframe_from_euler(0, 61.5, tz), (126, 84, 52), "WoodPlanks")
        make_part(bm, f"{tname}_MidBeam", (15.0, 1.4, 1.8), cframe_from_euler(0, 48.0, tz), (118, 78, 48), "WoodPlanks")

    for side_x, sname in [(-6.8, "W"), (6.8, "E")]:
        build_cable_span(bm, f"MainCable_{sname}", (side_x, 64.0, -34.0), (side_x, 64.0, 34.0), 19.0, 12, 0.38)
        build_cable_span(bm, f"BackstayN_{sname}", (side_x, 34.5, -56.0), (side_x, 64.0, -34.0), 1.6, 5, 0.34)
        build_cable_span(bm, f"BackstayS_{sname}", (side_x, 64.0, 34.0), (side_x, 34.5, 56.0), 1.6, 5, 0.34)
        for zi in range(-28, 30, 8):
            t = (zi + 34.0) / 68.0
            cable_y = 64.0 - 19.0 * 4.0 * t * (1.0 - t)
            rod_h = max(2.0, cable_y - 34.0)
            make_part(bm, f"Hanger_{sname}_{zi}", (0.16, rod_h, 0.16), cframe_from_euler(side_x, 34.0 + rod_h * 0.5, float(zi)), (72, 78, 86), "Metal", can_collide=False)

    for lz in (-50.0, -34.0, -18.0, -5.0, 5.0, 18.0, 34.0, 50.0):
        build_lantern_post(bm, f"BridgeLanternW_{int(lz)}", -6.35, 34.0, lz, 5.2)
        build_lantern_post(bm, f"BridgeLanternE_{int(lz)}", 6.35, 34.0, lz, 5.2)

    build_bench(bm, "SouthVistaBenchW", -9.5, 34.0, 57.5, yaw=math.radians(35))
    build_bench(bm, "SouthVistaBenchE", 9.5, 34.0, 57.5, yaw=math.radians(-35))


def build_golden_cove(world_root: ET.Element):
    cm = make_model(world_root, "GoldenCovePier")
    make_part(cm, "PierApproachRamp", (10.0, 1.2, 8.0), cframe_from_euler(-100.0, 3.7, 56.0, 0, 0, math.radians(-5)), (134, 90, 54), "WoodPlanks")
    make_part(cm, "MainPierDeck", (68.0, 0.8, 7.6), cframe_from_euler(-136.0, 4.2, 56.0), (148, 102, 64), "WoodPlanks")
    make_part(cm, "KayakSlipDeck", (10.0, 0.7, 8.0), cframe_from_euler(-150.0, 2.0, 62.0), (132, 88, 52), "WoodPlanks")
    make_part(cm, "SlipStep1", (4.0, 0.8, 3.0), cframe_from_euler(-146.5, 3.2, 59.5), (132, 88, 52), "WoodPlanks")

    # Upright vertical pilings rooted into deep sand seabed (-12 to +5.6)
    for px in range(-106, -172, -10):
        for pz in (52.5, 59.5):
            make_vertical_cylinder(cm, f"Piling_{-px}_{int(pz)}", 1.1, 17.6, float(px), -3.2, pz, (88, 62, 42), "Wood")

    build_lantern_post(cm, "PierLantern1", -118.0, 4.6, 52.6, 4.8)
    build_lantern_post(cm, "PierLantern2", -144.0, 4.6, 52.6, 4.8)
    build_lantern_post(cm, "PierEndLantern", -168.0, 4.6, 59.2, 4.8)
    build_bench(cm, "PierBench", -158.0, 4.6, 54.0, yaw=math.radians(-90))

    fire_y = terrain_height_at(-92.0, 70.0)
    build_campfire_structure(cm, "CoveFirePit", -92.0, fire_y, 70.0, "stone_ring")
    build_bench(cm, "BeachDriftBench1", -87.0, fire_y, 73.5, yaw=math.radians(-135))
    build_bench(cm, "BeachDriftBench2", -97.0, fire_y, 73.5, yaw=math.radians(135))


def build_headland_lighthouse(world_root: ET.Element):
    lm = make_model(world_root, "HeadlandLighthouse")
    bx, by, bz = -126.0, 42.0, 168.0

    make_part(lm, "LighthousePlinth", (18.0, 2.4, 18.0), cframe_from_euler(bx, by + 0.6, bz), (118, 122, 128), "Granite")
    # Upright tapering masonry drums using make_vertical_cylinder!
    make_vertical_cylinder(lm, "TowerLower", 11.4, 16.0, bx, by + 9.5, bz, (236, 234, 228), "Concrete")
    make_vertical_cylinder(lm, "TowerStripe", 10.6, 6.0, bx, by + 20.5, bz, (186, 68, 56), "Concrete")
    make_vertical_cylinder(lm, "TowerUpper", 9.6, 10.0, bx, by + 28.5, bz, (238, 236, 230), "Concrete")

    make_vertical_cylinder(lm, "GalleryDeck", 13.8, 1.1, bx, by + 34.0, bz, (52, 58, 66), "Metal")
    make_vertical_cylinder(lm, "LanternGlass", 8.2, 6.2, bx, by + 37.5, bz, (210, 232, 246), "Glass", transparency=0.55, cast_shadow=False)
    make_vertical_cylinder(lm, "CopperCupolaLower", 9.6, 1.8, bx, by + 41.4, bz, (76, 118, 108), "Metal")
    make_vertical_cylinder(lm, "CopperCupolaTop", 6.2, 1.8, bx, by + 43.0, bz, (76, 118, 108), "Metal")
    make_vertical_cylinder(lm, "SpireFinial", 0.5, 4.0, bx, by + 45.2, bz, (48, 54, 62), "Metal")

    beacon, _ = make_vertical_cylinder(lm, "LighthouseBeaconPivot", 3.4, 3.2, bx, by + 37.5, bz, (255, 224, 152), "Neon", can_collide=False, cast_shadow=False)
    add_point_light(beacon, "BeaconAmbient", (255, 214, 146), 3.0, 52.0)
    add_spot_light(beacon, "SweepFront", (255, 222, 164), 6.0, 120.0, 52.0, "Front")
    add_spot_light(beacon, "SweepBack", (255, 222, 164), 6.0, 120.0, 52.0, "Back")

    make_part(lm, "KeeperCabinBase", (14.0, 1.4, 11.0), cframe_from_euler(bx + 15.0, by + 0.5, bz - 10.0), (112, 116, 122), "Cobblestone")
    make_part(lm, "KeeperWallN", (13.0, 8.0, 2.0), cframe_from_euler(bx + 15.0, by + 5.2, bz - 14.5), (222, 218, 210), "WoodPlanks")
    make_part(lm, "KeeperWallS", (13.0, 8.0, 2.0), cframe_from_euler(bx + 15.0, by + 5.2, bz - 5.5), (222, 218, 210), "WoodPlanks")
    make_part(lm, "KeeperWallE", (2.0, 8.0, 11.0), cframe_from_euler(bx + 20.5, by + 5.2, bz - 10.0), (222, 218, 210), "WoodPlanks")
    make_part(lm, "KeeperWallW", (2.0, 8.0, 11.0), cframe_from_euler(bx + 9.5, by + 5.2, bz - 10.0), (222, 218, 210), "WoodPlanks")
    kw_p, _ = make_part(lm, "KeeperWindow", (4.2, 2.8, 0.3), cframe_from_euler(bx + 15.0, by + 5.2, bz - 4.4), (255, 212, 138), "Neon", cast_shadow=False)
    add_point_light(kw_p, "LanternGlow", (255, 192, 110), 1.8, 24.0)
    make_part(lm, "KeeperRoof", (15.5, 2.2, 13.0), cframe_from_euler(bx + 15.0, by + 10.2, bz - 10.0), (154, 62, 54), "RoofShingles")

    build_bench(lm, "CapeOverlookBench", bx - 10.0, by + 0.4, bz - 12.0, yaw=math.radians(65))
    build_lantern_post(lm, "CapeLantern", bx + 4.0, by + 0.4, bz - 14.0, 6.0)


def build_waterfall_and_camp(world_root: ET.Element):
    wm = make_model(world_root, "WaterfallBasinProps")
    make_part(wm, "LagoonDeckBase", (13.2, 3.0, 11.2), cframe_from_euler(146.0, 18.8, 18.0), (104, 108, 114), "Cobblestone")
    make_part(wm, "LagoonViewDeck", (14.0, 1.2, 12.0), cframe_from_euler(146.0, 20.6, 18.0), (138, 94, 58), "WoodPlanks")
    make_part(wm, "LagoonStep", (6.0, 0.9, 2.4), cframe_from_euler(146.0, 19.9, 24.8), (126, 84, 50), "WoodPlanks")
    make_vertical_cylinder(wm, "LagoonPierL", 1.1, 11.0, 140.0, 15.0, 13.0, (88, 60, 40), "Wood")
    make_vertical_cylinder(wm, "LagoonPierR", 1.1, 11.0, 152.0, 15.0, 13.0, (88, 60, 40), "Wood")
    build_bench(wm, "LagoonBench", 143.0, 21.2, 21.0, yaw=math.pi)
    build_lantern_post(wm, "LagoonLantern", 151.0, 21.2, 21.0, 5.5)

    make_part(wm, "RiverGorgeDockDeck", (10.0, 0.9, 14.0), cframe_from_euler(98.0, 2.6, 12.0), (136, 92, 56), "WoodPlanks")
    make_part(wm, "RiverDockStep", (9.0, 0.9, 6.0), cframe_from_euler(98.0, 3.0, 20.0), (126, 84, 50), "WoodPlanks")
    build_lantern_post(wm, "RiverDockLantern", 94.0, 3.0, 16.0, 5.2)

    pm = make_model(world_root, "WhisperingPineCamp")
    cx, cy, cz = 82.0, 16.0, 114.0
    build_campfire_structure(pm, "CampFirePit", cx, cy, cz, "stone_ring")
    build_bench(pm, "CampBench1", cx, cy, cz + 7.2, yaw=0.0)
    build_bench(pm, "CampBench2", cx + 7.2, cy, cz, yaw=math.pi * 0.5)
    build_lantern_post(pm, "CampLantern", cx - 8.5, cy, cz - 6.0, 6.2)

    rx, ry, rz = 98.0, 16.0, 124.0
    make_part(pm, "CabinFoundation", (16.0, 1.4, 14.0), cframe_from_euler(rx, ry + 0.6, rz), (104, 108, 114), "Cobblestone")
    make_part(pm, "CabinFloorPlanks", (12.2, 0.2, 10.8), cframe_from_euler(rx, ry + 1.40, rz), (152, 106, 68), "WoodPlanks")
    make_part(pm, "CabinWallN", (14.0, 8.0, 2.0), cframe_from_euler(rx, ry + 5.2, rz - 5.5), (124, 82, 52), "Wood")
    make_part(pm, "CabinWallS", (14.0, 8.0, 2.0), cframe_from_euler(rx, ry + 5.2, rz + 5.5), (124, 82, 52), "Wood")
    make_part(pm, "CabinWallE", (2.0, 8.0, 13.0), cframe_from_euler(rx + 6.0, ry + 5.2, rz), (124, 82, 52), "Wood")
    make_part(pm, "CabinWallW_N", (2.0, 8.0, 4.0), cframe_from_euler(rx - 6.0, ry + 5.2, rz - 4.5), (124, 82, 52), "Wood")
    make_part(pm, "CabinWallW_S", (2.0, 8.0, 4.0), cframe_from_euler(rx - 6.0, ry + 5.2, rz + 4.5), (124, 82, 52), "Wood")
    make_part(pm, "CabinDoorHeader", (2.0, 1.4, 5.2), cframe_from_euler(rx - 6.0, ry + 8.5, rz), (112, 74, 46), "WoodPlanks")
    make_part(pm, "CabinDoorStep", (2.2, 0.7, 5.2), cframe_from_euler(rx - 8.2, ry + 0.65, rz), (138, 94, 58), "WoodPlanks")
    cgw_p, _ = make_part(pm, "CabinGlowWindow", (4.6, 3.2, 0.3), cframe_from_euler(rx, ry + 5.4, rz + 6.6), (255, 206, 132), "Neon", cast_shadow=False)
    add_point_light(cgw_p, "LanternGlow", (255, 192, 110), 1.8, 24.0)
    make_part(pm, "CabinInteriorWindowN", (4.6, 3.2, 0.3), cframe_from_euler(rx, ry + 5.4, rz - 6.6), (255, 206, 132), "Neon", cast_shadow=False)
    make_part(pm, "CabinHearthEmber", (1.2, 1.6, 2.8), cframe_from_euler(rx + 4.6, ry + 2.3, rz), (255, 178, 92), "Neon", can_collide=False, cast_shadow=False)
    make_part(pm, "CabinRoofL", (16.5, 2.0, 8.5), cframe_from_euler(rx, ry + 10.6, rz - 3.6, math.radians(-22), 0, 0), (88, 62, 46), "RoofShingles")
    make_part(pm, "CabinRoofR", (16.5, 2.0, 8.5), cframe_from_euler(rx, ry + 10.6, rz + 3.6, math.radians(22), 0, 0), (88, 62, 46), "RoofShingles")
    make_part(pm, "CabinChimney", (2.4, 12.0, 2.4), cframe_from_euler(rx + 4.5, ry + 7.5, rz - 3.5), (112, 116, 122), "Brick")


def build_alpine_landmarks(world_root: ET.Element):
    tm = make_model(world_root, "TimberlineRest")
    tx, ty, tz = -38.0, 74.0, -148.0
    deck_top = ty + 2.5
    make_part(tm, "TimberFoundation", (14.6, 3.2, 12.6), cframe_from_euler(tx, ty + 0.0, tz), (108, 112, 118), "Granite")
    make_part(tm, "TimberDeck", (14.8, 1.2, 12.8), cframe_from_euler(tx, ty + 1.9, tz), (136, 92, 58), "WoodPlanks")
    make_part(tm, "TimberStep1", (6.4, 0.9, 2.2), cframe_from_euler(tx, ty + 1.15, tz + 7.2), (124, 84, 52), "WoodPlanks")
    make_part(tm, "TimberStep2", (6.4, 0.9, 2.2), cframe_from_euler(tx, ty + 0.35, tz + 9.0), (114, 78, 48), "Cobblestone")

    make_part(tm, "ShelterPillarNW", (1.2, 8.6, 1.2), cframe_from_euler(tx - 5.8, deck_top + 4.3, tz - 4.8), (96, 64, 42), "Wood")
    make_part(tm, "ShelterPillarNE", (1.2, 8.6, 1.2), cframe_from_euler(tx + 5.8, deck_top + 4.3, tz - 4.8), (96, 64, 42), "Wood")
    make_part(tm, "ShelterPillarSW", (1.2, 8.6, 1.2), cframe_from_euler(tx - 5.8, deck_top + 4.3, tz + 4.8), (96, 64, 42), "Wood")
    make_part(tm, "ShelterPillarSE", (1.2, 8.6, 1.2), cframe_from_euler(tx + 5.8, deck_top + 4.3, tz + 4.8), (96, 64, 42), "Wood")

    make_part(tm, "TimberBeamN", (12.8, 0.7, 0.9), cframe_from_euler(tx, deck_top + 8.3, tz - 4.8), (112, 74, 46), "Wood")
    make_part(tm, "TimberBeamS", (12.8, 0.7, 0.9), cframe_from_euler(tx, deck_top + 8.3, tz + 4.8), (112, 74, 46), "Wood")
    make_part(tm, "TimberBeamW", (0.9, 0.7, 10.8), cframe_from_euler(tx - 5.8, deck_top + 8.3, tz), (112, 74, 46), "Wood")
    make_part(tm, "TimberBeamE", (0.9, 0.7, 10.8), cframe_from_euler(tx + 5.8, deck_top + 8.3, tz), (112, 74, 46), "Wood")
    make_part(tm, "TimberBraceNW", (1.6, 1.6, 0.7), cframe_from_euler(tx - 4.4, deck_top + 7.2, tz - 4.8, 0, math.pi * 0.5, 0), (104, 68, 42), "Wood", can_collide=False, shape="Wedge")
    make_part(tm, "TimberBraceNE", (1.6, 1.6, 0.7), cframe_from_euler(tx + 4.4, deck_top + 7.2, tz - 4.8, 0, -math.pi * 0.5, 0), (104, 68, 42), "Wood", can_collide=False, shape="Wedge")
    make_part(tm, "TimberBraceSW", (1.6, 1.6, 0.7), cframe_from_euler(tx - 4.4, deck_top + 7.2, tz + 4.8, 0, math.pi * 0.5, 0), (104, 68, 42), "Wood", can_collide=False, shape="Wedge")
    make_part(tm, "TimberBraceSE", (1.6, 1.6, 0.7), cframe_from_euler(tx + 4.4, deck_top + 7.2, tz + 4.8, 0, -math.pi * 0.5, 0), (104, 68, 42), "Wood", can_collide=False, shape="Wedge")
    make_part(tm, "TimberRailNTop", (10.6, 0.35, 0.45), cframe_from_euler(tx, deck_top + 3.0, tz - 4.8), (118, 78, 50), "WoodPlanks")
    make_part(tm, "TimberRailNMid", (10.6, 0.30, 0.35), cframe_from_euler(tx, deck_top + 1.6, tz - 4.8), (110, 72, 46), "WoodPlanks")

    make_part(tm, "TimberRoofL", (15.6, 0.7, 7.6), cframe_from_euler(tx, deck_top + 9.6, tz - 3.2, math.radians(-22), 0, 0), (94, 64, 44), "RoofShingles")
    make_part(tm, "TimberRoofR", (15.6, 0.7, 7.6), cframe_from_euler(tx, deck_top + 9.6, tz + 3.2, math.radians(22), 0, 0), (94, 64, 44), "RoofShingles")
    make_part(tm, "ShelterRoofSnowL", (16.0, 0.55, 7.9), cframe_from_euler(tx, deck_top + 10.15, tz - 3.4, math.radians(-22), 0, 0), (238, 246, 255), "Marble")
    make_part(tm, "ShelterRoofSnowR", (16.0, 0.55, 7.9), cframe_from_euler(tx, deck_top + 10.15, tz + 3.4, math.radians(22), 0, 0), (238, 246, 255), "Marble")

    build_bench(tm, "TimberlineBench", tx + 3.6, deck_top, tz + 1.8, yaw=math.radians(-55))
    build_campfire_structure(tm, "TimberlineBrazierModel", tx - 0.8, deck_top, tz, "brazier")
    build_lantern_post(tm, "TimberlineLantern", tx - 7.8, ty, tz + 6.4, 5.5)

    fm = make_model(world_root, "FrostpeakHotSpring")
    for i in range(14):
        ang = i * (2.0 * math.pi / 14.0)
        rx = 44.0 + math.cos(ang) * 10.8
        rz = -222.0 + math.sin(ang) * 10.8
        make_part(fm, f"PoolRimRock_{i+1}", (4.2, 2.0, 3.6), cframe_from_euler(rx, 117.5, rz, 0.1, -ang, -0.08), (118, 124, 132), "Granite")
    make_part(fm, "BathhouseFoundation", (10.6, 3.0, 8.6), cframe_from_euler(54.0, 117.6, -214.0), (108, 112, 118), "Granite")
    make_part(fm, "BathhouseDeck", (11.0, 1.0, 9.0), cframe_from_euler(54.0, 119.5, -214.0), (138, 94, 58), "WoodPlanks")
    make_part(fm, "BathhouseStep", (4.6, 0.9, 2.0), cframe_from_euler(48.2, 118.8, -214.0), (124, 84, 52), "WoodPlanks")
    build_bench(fm, "SpringBench", 54.0, 120.0, -212.0, yaw=math.radians(135))
    build_lantern_post(fm, "SpringLantern1", 57.5, 120.0, -217.5, 5.4)
    build_lantern_post(fm, "SpringLantern2", 33.5, 118.2, -219.5, 5.4)

    lx, ly, lz = 72.0, 118.0, -226.0
    make_part(fm, "LodgeDeck", (18.0, 3.2, 16.0), cframe_from_euler(lx, ly + 0.6, lz), (124, 84, 52), "WoodPlanks")
    make_part(fm, "LodgeHearthPorch", (9.0, 3.2, 6.0), cframe_from_euler(70.0, ly + 0.6, -216.0), (124, 84, 52), "WoodPlanks")
    make_part(fm, "LodgeFrontStep", (5.0, 0.9, 2.2), cframe_from_euler(lx + 4.0, 119.2, lz + 9.0), (124, 84, 52), "WoodPlanks")
    build_campfire_structure(fm, "FrostpeakHearthModel", 70.0, 120.2, -216.0, "hearth")
    make_part(fm, "LodgeAFrameL", (16.5, 2.2, 13.0), cframe_from_euler(lx - 4.2, ly + 9.2, lz, 0, 0, math.radians(56)), (96, 62, 42), "Wood")
    make_part(fm, "LodgeAFrameR", (16.5, 2.2, 13.0), cframe_from_euler(lx + 4.2, ly + 9.2, lz, 0, 0, math.radians(-56)), (96, 62, 42), "Wood")
    make_part(fm, "LodgeSnowTrimL", (16.2, 0.8, 12.6), cframe_from_euler(lx - 4.9, ly + 9.8, lz, 0, 0, math.radians(56)), (240, 248, 255), "Marble")
    make_part(fm, "LodgeSnowTrimR", (16.2, 0.8, 12.6), cframe_from_euler(lx + 4.9, ly + 9.8, lz, 0, 0, math.radians(-56)), (240, 248, 255), "Marble")
    make_part(fm, "LodgeBackWall", (14.0, 12.0, 2.0), cframe_from_euler(lx, ly + 7.7, lz - 6.5), (122, 82, 52), "WoodPlanks")
    make_part(fm, "LodgeGlowFront", (8.0, 8.0, 0.4), cframe_from_euler(lx, ly + 6.7, lz + 5.8), (255, 208, 136), "Neon", cast_shadow=False)
    glow_p, _ = make_part(fm, "LodgeWarmPorch", (1.2, 1.2, 1.2), cframe_from_euler(lx, ly + 6.7, lz + 7.2), (255, 206, 130), "Neon", can_collide=False, cast_shadow=False)
    add_point_light(glow_p, "LanternGlow", (255, 198, 122), 2.4, 34.0)

    sm = make_model(world_root, "GlacierSummitOverlook")
    sx, sy, sz = 164.0, 162.0, -268.0
    make_part(sm, "SummitDeck", (20.0, 3.0, 18.0), cframe_from_euler(sx, sy + 0.5, sz), (138, 94, 58), "WoodPlanks")
    make_part(sm, "SummitEntryStep", (6.0, 0.9, 2.2), cframe_from_euler(sx, 163.0, sz + 9.8), (124, 84, 52), "WoodPlanks")
    make_part(sm, "WindGlassN", (18.0, 3.6, 0.35), cframe_from_euler(sx, sy + 3.8, sz - 8.6), (206, 232, 248), "Glass", transparency=0.62, cast_shadow=False)
    make_part(sm, "WindGlassE", (0.35, 3.6, 16.0), cframe_from_euler(sx + 9.6, sy + 3.8, sz), (206, 232, 248), "Glass", transparency=0.62, cast_shadow=False)
    make_part(sm, "SummitCairnBase", (4.4, 2.4, 4.4), cframe_from_euler(sx + 4.0, sy + 3.2, sz - 4.0), (112, 118, 128), "Granite")
    make_part(sm, "SummitCairnTop", (2.6, 3.2, 2.6), cframe_from_euler(sx + 4.0, sy + 5.7, sz - 4.0, 0.15, 0.6, -0.1), (206, 236, 250), "Marble", shape="Wedge")
    build_bench(sm, "SummitBench", sx + 1.0, sy + 2.0, sz - 6.0, yaw=0.0)
    build_lantern_post(sm, "SummitBeacon", sx + 7.5, sy + 2.0, sz + 6.0, 6.8)

    ramp_cf = cframe_look_at((150.0, 163.0, -264.0), (134.0, 163.2, -256.0))
    make_part(sm, "GliderLaunchDeck", (6.5, 0.9, 14.0), ramp_cf, (158, 110, 68), "WoodPlanks")
    make_part(sm, "GliderFlagL", (0.4, 6.5, 0.4), cframe_from_euler(144.0, 166.2, -258.5), (224, 128, 66), "Metal")
    make_part(sm, "GliderFlagCloth", (0.2, 1.4, 3.2), cframe_from_euler(144.0, 168.5, -257.0), (245, 178, 96), "Fabric", can_collide=False)

    glacier_spots = [
        (178.0, -282.0, 10.0),
        (146.0, -284.0, 8.5),
        (192.0, -264.0, 12.0),
        (72.0, -258.0, 9.5),
    ]
    for idx, (gx, gz, h_c) in enumerate(glacier_spots):
        gy = terrain_height_at(gx, gz)
        make_part(sm, f"GlacierSpire_{idx+1}", (4.5, h_c, 4.5), cframe_from_euler(gx, gy + h_c * 0.4, gz, math.radians(12), idx * 0.8, math.radians(-10)), (192, 232, 248), "Glass", reflectance=0.18, transparency=0.15)


def is_clear_of_trails_and_landmarks(x: float, z: float, min_dist: float = 16.0) -> bool:
    for _, px, pz, _, flat_r, _ in PLATEAUS:
        if math.sqrt((x - px) ** 2 + (z - pz) ** 2) < max(min_dist, flat_r + 6.0):
            return False
    for ax, az, _, bx, bz, _ in TRAILS:
        abx = bx - ax
        abz = bz - az
        len_sq = abx * abx + abz * abz
        if len_sq > 1.0:
            proj = _clamp01(((x - ax) * abx + (z - az) * abz) / len_sq)
            px = ax + abx * proj
            pz = az + abz * proj
            if math.sqrt((x - px) ** 2 + (z - pz) ** 2) < min_dist:
                return False
    rc_z = river_center_z(x)
    if x < 175.0 and abs(z - rc_z) < river_half_width(x) + 12.0:
        return False
    if abs(x) < 16.0 and abs(z) < 72.0:
        return False
    return True


def build_realistic_evergreen(parent: ET.Element, name: str, x: float, y: float, z: float, scale: float, rng: random.Random):
    tm = make_model(parent, name)
    embed = 3.2
    above_h = (15.0 + rng.uniform(-1.5, 2.5)) * scale
    trunk_h = above_h + embed
    trunk_mid_y = y - embed + trunk_h * 0.5
    tilt_x = rng.uniform(-0.04, 0.04)
    tilt_z = rng.uniform(-0.04, 0.04)
    trunk_ry = rng.uniform(0, 6.28)
    trunk_cf = cframe_from_euler(x, trunk_mid_y, z, tilt_x, trunk_ry, math.pi / 2.0 + tilt_z)
    ax, ay, az = trunk_cf[3], trunk_cf[6], trunk_cf[9]

    make_vertical_cylinder(
        tm,
        "Trunk",
        1.35 * scale,
        trunk_h,
        x,
        trunk_mid_y,
        z,
        (84, 58, 40),
        "Wood",
        ry=trunk_ry,
        tilt_x=tilt_x,
        tilt_z=tilt_z,
    )

    is_snowy = y >= 72.0
    n_tiers = 4
    canopy_start_y = y + above_h * 0.22
    canopy_end_y = y + above_h * 0.90
    step_y = (canopy_end_y - canopy_start_y) / (n_tiers - 1)
    base_yaw = rng.uniform(0, math.pi * 2.0)
    b_idx = 0

    for t_i in range(n_tiers):
        frac = t_i / (n_tiers - 1)
        tier_y = canopy_start_y + t_i * step_y
        s_along = (tier_y - trunk_mid_y) / max(0.5, ay)
        cx = x + ax * s_along
        cz = z + az * s_along
        span = _lerp(9.6, 2.8, frac ** 0.90) * scale * rng.uniform(0.95, 1.05)
        thick = step_y * _lerp(1.42, 1.28, frac)
        is_snow_tier = is_snowy and (t_i >= 2)
        col = (224, 236, 248) if is_snow_tier else ((42, 82, 50) if t_i % 2 == 0 else (34, 70, 44))
        mat = "Marble" if is_snow_tier else "LeafyGrass"
        tier_yaw0 = base_yaw + t_i * (math.pi / 3.0)
        for a_i in range(3):
            b_idx += 1
            yaw = tier_yaw0 + a_i * (2.0 * math.pi / 3.0)
            reach = span * 0.22
            px = cx - math.sin(yaw) * reach
            pz = cz - math.cos(yaw) * reach
            pitch = rng.uniform(-0.05, 0.05)
            make_part(
                tm,
                f"EvergreenBough_{b_idx}",
                (span * 0.62, thick, span * 0.56),
                cframe_from_euler(px, tier_y, pz, pitch, yaw, 0.0),
                col,
                mat,
                can_collide=False,
                cast_shadow=False,
                shape="Wedge",
                can_touch=False,
                can_query=False,
            )

    tip_y = canopy_end_y + step_y * 0.38
    s_tip = (tip_y - trunk_mid_y) / max(0.5, ay)
    tip_col = (224, 236, 248) if is_snowy else (34, 70, 44)
    tip_mat = "Marble" if is_snowy else "LeafyGrass"
    for sp_i in range(2):
        b_idx += 1
        make_part(
            tm,
            f"EvergreenBough_{b_idx}",
            (1.7 * scale, step_y * 1.18, 1.7 * scale),
            cframe_from_euler(x + ax * s_tip, tip_y, z + az * s_tip, 0.0, base_yaw + sp_i * (math.pi * 0.5), 0.0),
            tip_col,
            tip_mat,
            can_collide=False,
            cast_shadow=False,
            shape="Wedge",
            can_touch=False,
            can_query=False,
        )


def build_realistic_deciduous(
    parent: ET.Element,
    name: str,
    x: float,
    y: float,
    z: float,
    scale: float,
    leaf_prefix: str,
    col_a: Tuple[int, int, int],
    col_b: Tuple[int, int, int],
    rng: random.Random,
    leaf_mat: str = "LeafyGrass",
):
    tm = make_model(parent, name)
    embed = 3.2
    above_h = (9.6 + rng.uniform(-0.8, 1.4)) * scale
    trunk_h = above_h + embed
    trunk_mid_y = y - embed + trunk_h * 0.5
    tilt_x = rng.uniform(-0.04, 0.04)
    tilt_z = rng.uniform(-0.04, 0.04)
    trunk_ry = rng.uniform(0, 6.28)
    trunk_cf = cframe_from_euler(x, trunk_mid_y, z, tilt_x, trunk_ry, math.pi / 2.0 + tilt_z)
    ax, ay, az = trunk_cf[3], trunk_cf[6], trunk_cf[9]

    make_vertical_cylinder(
        tm,
        "Trunk",
        1.20 * scale,
        trunk_h,
        x,
        trunk_mid_y,
        z,
        (98, 72, 52),
        "Wood",
        ry=trunk_ry,
        tilt_x=tilt_x,
        tilt_z=tilt_z,
    )

    crown_y = y + above_h - 1.4 * scale
    s_crown = (crown_y - trunk_mid_y) / max(0.5, ay)
    cx = x + ax * s_crown
    cz = z + az * s_crown
    clusters = [
        (0.0, 0.4 * scale, 0.0, 6.4 * scale, 4.4 * scale, 6.2 * scale),
        (-2.0 * scale, -0.3 * scale, 1.3 * scale, 5.6 * scale, 3.8 * scale, 5.4 * scale),
        (2.1 * scale, -0.1 * scale, -1.2 * scale, 5.6 * scale, 3.8 * scale, 5.6 * scale),
        (0.9 * scale, 0.9 * scale, 1.8 * scale, 5.4 * scale, 3.6 * scale, 5.2 * scale),
        (-1.1 * scale, 1.1 * scale, -1.8 * scale, 5.2 * scale, 3.5 * scale, 5.2 * scale),
        (0.0, 2.0 * scale, 0.0, 5.0 * scale, 3.2 * scale, 4.8 * scale),
    ]
    for idx, (ox, oy, oz, sx, sy, sz) in enumerate(clusters):
        col = col_a if idx % 2 == 0 else col_b
        make_part(
            tm,
            f"{leaf_prefix}_{idx+1}",
            (sx * rng.uniform(0.94, 1.08), sy, sz * rng.uniform(0.94, 1.08)),
            cframe_from_euler(cx + ox, crown_y + oy, cz + oz, rng.uniform(-0.14, 0.14), rng.uniform(0, 6.28), rng.uniform(-0.14, 0.14)),
            col,
            leaf_mat,
            can_collide=False,
            cast_shadow=False,
            can_touch=False,
            can_query=False,
        )


def build_nature_scatter(world_root: ET.Element):
    nm = make_model(world_root, "Nature")
    rng = random.Random(202612)
    trees_placed = 0
    placed_tree_xy: List[Tuple[float, float]] = []

    def try_place_tree(x: float, z: float, min_gap: float = 10.5):
        nonlocal trees_placed
        if trees_placed >= 164:
            return
        if not is_clear_of_trails_and_landmarks(x, z, 18.0):
            return
        for tx, tz in placed_tree_xy:
            if (x - tx) ** 2 + (z - tz) ** 2 < min_gap * min_gap:
                return
        y = terrain_height_at(x, z)
        if y < 5.5 or y > 130.0:
            return
        trees_placed += 1
        placed_tree_xy.append((x, z))
        scale = rng.uniform(0.76, 1.56)

        dist_wf = math.sqrt((x - 150.0) ** 2 + (z + 8.0) ** 2)
        dist_camp = math.sqrt((x - 82.0) ** 2 + (z - 114.0) ** 2)
        if y < 68.0 and dist_wf < 95.0 and rng.random() < 0.65:
            build_realistic_deciduous(
                nm,
                f"FjordDeciduous_{trees_placed}",
                x,
                y,
                z,
                scale,
                "SpringLeaf",
                (236, 152, 186),
                (246, 186, 208),
                rng,
                leaf_mat="SmoothPlastic",
            )
        elif y < 68.0 and dist_camp < 85.0 and rng.random() < 0.65:
            build_realistic_deciduous(nm, f"FjordDeciduous_{trees_placed}", x, y, z, scale, "AutumnLeaf", (208, 84, 52), (224, 134, 54), rng)
        elif y < 62.0 and rng.random() < 0.40:
            build_realistic_deciduous(nm, f"FjordDeciduous_{trees_placed}", x, y, z, scale, "DeciduousLeaf", (84, 116, 64), (102, 130, 68), rng)
        else:
            build_realistic_evergreen(nm, f"FjordPine_{trees_placed}", x, y, z, scale, rng)

    # 1. Natural clustered groves preserving clear meadows & vistas
    grove_centers = [
        (-42.0, 96.0), (-64.0, 148.0), (36.0, 148.0), (132.0, 154.0),
        (182.0, 92.0), (206.0, 22.0), (195.0, -55.0), (96.0, -68.0),
        (-54.0, -76.0), (-82.0, -142.0), (-26.0, -212.0), (32.0, -134.0),
        (114.0, -152.0), (144.0, -198.0), (-92.0, -218.0), (218.0, 142.0),
        (46.0, 196.0), (126.0, -96.0),
    ]
    for gx, gz in grove_centers:
        cluster_n = rng.randint(4, 7)
        for _ in range(cluster_n * 3):
            if trees_placed >= 115:
                break
            ang = rng.uniform(0, 6.28)
            rad = rng.uniform(6.0, 28.0)
            try_place_tree(gx + math.cos(ang) * rad, gz + math.sin(ang) * rad, 11.0)

    # 2. Lone framing valley & alpine trees leaving scenic vistas open
    attempts = 0
    while trees_placed < 164 and attempts < 2200:
        attempts += 1
        x = rng.uniform(-110.0, 285.0)
        z = rng.uniform(-315.0, 235.0)
        try_place_tree(x, z, 12.0)

    rocks_placed = 0
    for _ in range(95):
        rx = rng.uniform(-138.0, 240.0)
        rz = rng.uniform(-295.0, 210.0)
        if not is_clear_of_trails_and_landmarks(rx, rz, 14.5):
            continue
        ry = terrain_height_at(rx, rz)
        if ry < -1.0 or ry > 175.0:
            continue
        rocks_placed += 1
        rs = rng.uniform(2.5, 6.2)
        col = (232, 240, 248) if ry >= 88.0 else ((62, 66, 74) if rx < -95.0 else (106, 112, 118))
        mat = "Marble" if ry >= 88.0 else ("Basalt" if rx < -95.0 else "Rock")
        build_faceted_boulder(nm, f"FjordBoulder_{rocks_placed}", rx, ry, rz, rs, col, mat, rng)


def build_world_details(world_root: ET.Element):
    dm = make_model(world_root, "WorldDetails")
    rng = random.Random(202620)

    flower_colors = [
        (242, 198, 92),   # Buttercup gold
        (228, 142, 152),  # Wild rose coral
        (186, 170, 224),  # Meadow lavender
        (246, 240, 224),  # Warm daisy ivory
    ]

    # 1. Wildflower meadows around Pine Camp, valley paths & Waterfall shore (50 patches)
    flower_zones = [
        (82.0, 114.0, 10.0, 34.0, 24),
        (144.0, 36.0, 9.0, 26.0, 12),
        (-28.0, 64.0, 6.0, 22.0, 8),
        (36.0, 82.0, 6.0, 20.0, 6),
    ]
    f_idx = 0
    for zx, zz, r_min, r_max, target_n in flower_zones:
        placed = 0
        tries = 0
        while placed < target_n and tries < target_n * 12:
            tries += 1
            ang = rng.uniform(0, 6.28)
            rad = rng.uniform(r_min, r_max)
            fx = zx + math.cos(ang) * rad
            fz = zz + math.sin(ang) * rad
            if abs(fx) < 15.0 and abs(fz) < 70.0:
                continue
            fy = terrain_height_at(fx, fz)
            if fy < 3.5 or fy > 68.0:
                continue
            placed += 1
            f_idx += 1
            fm = make_model(dm, f"FlowerPatch_{f_idx}")
            make_part(fm, "LeafBase", (1.6, 0.25, 1.5), cframe_from_euler(fx, fy + 0.1, fz, 0, rng.uniform(0, 6.28), 0), (76, 106, 60), "LeafyGrass", can_collide=False, cast_shadow=False, can_touch=False, can_query=False)
            col = rng.choice(flower_colors)
            for p_i in range(3):
                ox = rng.uniform(-0.55, 0.55)
                oz = rng.uniform(-0.55, 0.55)
                make_part(fm, f"Bloom_{p_i+1}", (0.42, 0.48, 0.42), cframe_from_euler(fx + ox, fy + 0.42, fz + oz, rng.uniform(-0.25, 0.25), rng.uniform(0, 6.28), rng.uniform(-0.25, 0.25)), col, "SmoothPlastic", can_collide=False, cast_shadow=False, can_touch=False, can_query=False)

    # 2. Tall grass tufts along meadows, river banks & trail borders (56 tufts)
    grass_zones = [
        (78.0, 108.0, 12.0, 42.0, 22),
        (134.0, 44.0, 10.0, 32.0, 14),
        (-42.0, 64.0, 8.0, 28.0, 10),
        (54.0, 58.0, 10.0, 28.0, 10),
    ]
    g_idx = 0
    for gx, gz, r_min, r_max, target_n in grass_zones:
        placed = 0
        tries = 0
        while placed < target_n and tries < target_n * 12:
            tries += 1
            ang = rng.uniform(0, 6.28)
            rad = rng.uniform(r_min, r_max)
            tx = gx + math.cos(ang) * rad
            tz = gz + math.sin(ang) * rad
            if abs(tx) < 15.0 and abs(tz) < 70.0:
                continue
            ty = terrain_height_at(tx, tz)
            if ty < 3.5 or ty > 70.0:
                continue
            placed += 1
            g_idx += 1
            gm = make_model(dm, f"GrassTuft_{g_idx}")
            yaw = rng.uniform(0, 6.28)
            gcol = (74, 104, 58) if g_idx % 2 == 0 else (88, 114, 66)
            make_part(gm, "BladeA", (0.18, 1.55, 1.15), cframe_from_euler(tx, ty + 0.6, tz, 0.14, yaw, 0.12), gcol, "LeafyGrass", can_collide=False, cast_shadow=False, can_touch=False, can_query=False)
            make_part(gm, "BladeB", (0.18, 1.35, 1.05), cframe_from_euler(tx + 0.1, ty + 0.55, tz - 0.1, -0.14, yaw + 1.2, -0.12), gcol, "LeafyGrass", can_collide=False, cast_shadow=False, can_touch=False, can_query=False)

    # 3. Woodland mushrooms around Pine Camp & shaded groves (22 clusters)
    for m_i in range(1, 23):
        ang = rng.uniform(0, 6.28)
        rad = rng.uniform(12.0, 36.0)
        mx = 84.0 + math.cos(ang) * rad
        mz = 114.0 + math.sin(ang) * rad
        my = terrain_height_at(mx, mz)
        if my < 6.0:
            continue
        mm = make_model(dm, f"MushroomCluster_{m_i}")
        sc = rng.uniform(0.8, 1.35)
        make_vertical_cylinder(mm, "Stem", 0.32 * sc, 0.72 * sc, mx, my + 0.32 * sc, mz, (242, 232, 212), "SmoothPlastic", can_collide=False, cast_shadow=False)
        cap_col = (212, 98, 72) if m_i % 2 == 0 else (232, 168, 86)
        make_part(mm, "Cap", (0.95 * sc, 0.36 * sc, 0.95 * sc), cframe_from_euler(mx, my + 0.72 * sc, mz, 0, rng.uniform(0, 6.28), 0), cap_col, "SmoothPlastic", can_collide=False, cast_shadow=False, shape="Wedge", can_touch=False, can_query=False)

    # 3b. Valley & Woodland Shrub Bushes (24 lean 2-part bushes, zero sphere)
    b_idx = 0
    bush_zones = [(82.0, 114.0, 16.0, 44.0, 10), (-42.0, 74.0, 12.0, 34.0, 8), (138.0, 42.0, 14.0, 34.0, 6)]
    for bzx, bzz, br_min, br_max, b_target in bush_zones:
        b_placed = 0
        b_tries = 0
        while b_placed < b_target and b_tries < b_target * 14:
            b_tries += 1
            ang = rng.uniform(0, 6.28)
            rad = rng.uniform(br_min, br_max)
            bx = bzx + math.cos(ang) * rad
            bz = bzz + math.sin(ang) * rad
            if not is_clear_of_trails_and_landmarks(bx, bz, 12.0):
                continue
            by = terrain_height_at(bx, bz)
            if by < 4.5 or by > 62.0:
                continue
            b_placed += 1
            b_idx += 1
            bm_bush = make_model(dm, f"Bush_{b_idx}")
            bsc = rng.uniform(0.85, 1.35)
            bcol = (68, 98, 56) if b_idx % 2 == 0 else (82, 110, 64)
            byaw = rng.uniform(0, 6.28)
            make_part(bm_bush, "BushBase", (2.8 * bsc, 1.6 * bsc, 2.5 * bsc), cframe_from_euler(bx, by + 0.65 * bsc, bz, 0.08, byaw, -0.08), bcol, "LeafyGrass", can_collide=False, cast_shadow=False, can_touch=False, can_query=False)
            make_part(bm_bush, "BushCrown", (2.1 * bsc, 1.5 * bsc, 2.0 * bsc), cframe_from_euler(bx + 0.25 * bsc, by + 1.25 * bsc, bz - 0.18 * bsc, -0.14, byaw + 0.85, 0.12), bcol, "LeafyGrass", can_collide=False, cast_shadow=False, can_touch=False, can_query=False)

    # 4. Natural stepping stones at key path entrances (36 stones)
    step_groups = [
        (0.0, 77.0, 0.0, -1.0, 8),
        (68.0, 105.0, 0.7, 0.7, 10),
        (132.0, 36.0, 0.7, -0.7, 8),
        (-86.0, 57.0, -1.0, 0.0, 10),
    ]
    st_idx = 0
    for sx0, sz0, dx, dz, cnt in step_groups:
        for k in range(cnt):
            st_idx += 1
            px = sx0 + dx * (k * 2.2) + rng.uniform(-0.85, 0.85)
            pz = sz0 + dz * (k * 2.2) + rng.uniform(-0.85, 0.85)
            py = terrain_height_at(px, pz)
            sm = make_model(dm, f"StepStone_{st_idx}")
            make_part(
                sm,
                "Slab",
                (rng.uniform(1.4, 2.1), 0.38, rng.uniform(1.2, 1.8)),
                cframe_from_euler(px, py + 0.05, pz, 0, rng.uniform(0, 6.28), 0),
                (136, 134, 128) if k % 2 == 0 else (122, 124, 128),
                "Cobblestone",
            )

    # 5. Golden Cove Beach Driftwood, Shells & Tide Pools
    drift_spots = [(-86.0, 34.0), (-88.0, 44.0), (-84.0, 82.0), (-92.0, 91.0), (-95.0, 29.0), (-83.0, 65.0)]
    for d_i, (dx, dz) in enumerate(drift_spots, start=1):
        dy = terrain_height_at(dx, dz)
        dw = make_model(dm, f"Driftwood_{d_i}")
        yaw = rng.uniform(0, 6.28)
        make_part(dw, "LogMain", (rng.uniform(4.2, 6.2), 0.62, 0.72), cframe_from_euler(dx, dy + 0.25, dz, rng.uniform(-0.08, 0.08), yaw, 0), (164, 146, 122), "Wood")
        make_part(dw, "LogFork", (2.2, 0.44, 0.52), cframe_from_euler(dx + math.cos(yaw) * 1.4, dy + 0.35, dz + math.sin(yaw) * 1.4, 0.1, yaw + 0.55, 0.15), (156, 138, 114), "Wood")

    shell_cols = [(248, 238, 222), (242, 206, 198), (236, 214, 178)]
    shells_made = 0
    for _ in range(80):
        if shells_made >= 20:
            break
        shx = rng.uniform(-96.0, -80.0)
        shz = rng.uniform(24.0, 96.0)
        if 48.0 < shz < 64.0 or (abs(shx + 92.0) < 7.0 and abs(shz - 70.0) < 7.0):
            continue
        shy = terrain_height_at(shx, shz)
        if shy < 1.7:
            continue
        shells_made += 1
        shm = make_model(dm, f"Shell_{shells_made}")
        make_part(shm, "Shell", (0.55, 0.22, 0.58), cframe_from_euler(shx, shy + 0.12, shz, 0, rng.uniform(0, 6.28), 0), rng.choice(shell_cols), "SmoothPlastic", can_collide=False, cast_shadow=False, shape="Wedge", can_touch=False, can_query=False)

    tide_pools = [(-97.5, 34.0), (-96.5, 43.0), (-97.5, 81.0), (-96.5, 89.0)]
    for tp_i, (tx, tz) in enumerate(tide_pools, start=1):
        ty = terrain_height_at(tx, tz)
        tpm = make_model(dm, f"TidePool_{tp_i}")
        make_part(tpm, "PoolWater", (4.2, 0.22, 3.6), cframe_from_euler(tx, ty + 0.16, tz, 0, tp_i * 0.7, 0), (54, 152, 162), "Glass", transparency=0.35, reflectance=0.45, can_collide=False, cast_shadow=False)
        for r_k in range(5):
            ang = r_k * (2.0 * math.pi / 5.0)
            make_part(tpm, f"RimRock_{r_k+1}", (1.6, 0.75, 1.4), cframe_from_euler(tx + math.cos(ang) * 2.1, ty + 0.28, tz + math.sin(ang) * 1.8, 0, ang, 0), (74, 78, 86), "Basalt")

    # 6. Emerald Waterfall Mossy Rocks (16 rocks around Waterfall Basin & river gorge)
    moss_placed = 0
    for _ in range(90):
        if moss_placed >= 16:
            break
        wx = rng.uniform(124.0, 174.0)
        wz = rng.uniform(-34.0, 36.0)
        if (wx - 158.0) ** 2 + (wz + 10.0) ** 2 < 24.5 ** 2:
            continue
        if (wx - 146.0) ** 2 + (wz - 22.0) ** 2 < 12.0 ** 2:
            continue
        wy = terrain_height_at(wx, wz)
        if wy < 14.0 or wy > 34.0:
            continue
        moss_placed += 1
        mrm = make_model(dm, f"MossRock_{moss_placed}")
        ms = rng.uniform(1.8, 3.4)
        make_part(mrm, "RockBody", (ms * 1.3, ms * 0.9, ms * 1.1), cframe_from_euler(wx, wy + ms * 0.2, wz, 0, rng.uniform(0, 6.28), 0), (96, 102, 108), "Rock")
        make_part(mrm, "MossCap", (ms * 1.15, ms * 0.42, ms * 0.95), cframe_from_euler(wx, wy + ms * 0.62, wz, rng.uniform(-0.15, 0.15), rng.uniform(0, 6.28), 0), (58, 114, 64), "LeafyGrass", can_collide=False, shape="Wedge")


def build_signpost(parent: ET.Element, name: str, x: float, y: float, z: float, yaw: float, label_text: str):
    sm = make_model(parent, name)
    make_part(sm, "PostBase", (0.75, 0.7, 0.75), cframe_from_euler(x, y + 0.15, z, 0, yaw, 0), (98, 98, 104), "Granite")
    make_vertical_cylinder(sm, "PostStem", 0.34, 4.4, x, y + 2.2, z, (112, 74, 46), "Wood", ry=yaw)
    cy, sy = math.cos(yaw), math.sin(yaw)
    bx = x + sy * 0.22
    bz = z + cy * 0.22
    board, _ = make_part(sm, "SignBoard", (4.2, 1.85, 0.28), cframe_from_euler(bx, y + 3.7, bz, 0, yaw, 0), (68, 46, 32), "Wood")
    add_string_value(board, "SignText", label_text)
    make_part(sm, "SignTrimBottom", (4.4, 0.18, 0.42), cframe_from_euler(bx, y + 2.74, bz, 0, yaw, 0), (88, 58, 38), "Wood")
    make_part(sm, "SignCap", (4.5, 0.24, 0.55), cframe_from_euler(bx, y + 4.7, bz, 0, yaw, 0), (88, 58, 38), "Wood")


def build_string_light_span(
    parent: ET.Element,
    name: str,
    p0: Tuple[float, float, float],
    p1: Tuple[float, float, float],
    sag: float = 1.4,
    add_light: bool = True,
):
    m = make_model(parent, name)
    pts = []
    segs = 4
    for i in range(segs + 1):
        t = i / segs
        pts.append((_lerp(p0[0], p1[0], t), _lerp(p0[1], p1[1], t) - sag * 4.0 * t * (1.0 - t), _lerp(p0[2], p1[2], t)))
    for i in range(segs):
        a = pts[i]
        b = pts[i + 1]
        mid = ((a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5, (a[2] + b[2]) * 0.5)
        dist = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 + (b[2] - a[2]) ** 2)
        make_part(m, f"Wire_{i+1}", (0.08, 0.08, dist + 0.08), cframe_look_at(mid, b), (54, 56, 60), "Metal", can_collide=False, cast_shadow=False)
    for b_i in range(5):
        t = (b_i + 1) / 6.0
        bx = _lerp(p0[0], p1[0], t)
        by = _lerp(p0[1], p1[1], t) - sag * 4.0 * t * (1.0 - t) - 0.16
        bz = _lerp(p0[2], p1[2], t)
        bulb, _ = make_part(m, f"FairyBulb_{b_i+1}", (0.34, 0.38, 0.34), cframe_from_euler(bx, by, bz), (255, 206, 132), "Neon", can_collide=False, cast_shadow=False)
        if b_i == 2 and add_light:
            add_point_light(bulb, "LanternGlow", (255, 198, 122), 1.8, 22.0)


def build_flag_line(
    parent: ET.Element,
    name: str,
    p0: Tuple[float, float, float],
    p1: Tuple[float, float, float],
    sag: float = 1.2,
):
    fm = make_model(parent, name)
    pts = []
    segs = 4
    for i in range(segs + 1):
        t = i / segs
        pts.append((_lerp(p0[0], p1[0], t), _lerp(p0[1], p1[1], t) - sag * 4.0 * t * (1.0 - t), _lerp(p0[2], p1[2], t)))
    for i in range(segs):
        a = pts[i]
        b = pts[i + 1]
        mid = ((a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5, (a[2] + b[2]) * 0.5)
        dist = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 + (b[2] - a[2]) ** 2)
        make_part(fm, f"Rope_{i+1}", (0.07, 0.07, dist + 0.08), cframe_look_at(mid, b), (178, 152, 118), "Fabric", can_collide=False, cast_shadow=False)
    flag_palette = [(228, 126, 102), (238, 166, 86), (248, 240, 224), (98, 162, 164)]
    yaw = math.atan2(p1[0] - p0[0], p1[2] - p0[2])
    for k in range(6):
        t = (k + 1) / 7.0
        px = _lerp(p0[0], p1[0], t)
        py = _lerp(p0[1], p1[1], t) - sag * 4.0 * t * (1.0 - t) - 0.52
        pz = _lerp(p0[2], p1[2], t)
        make_part(fm, f"Pennant_{k+1}", (0.10, 0.95, 0.85), cframe_from_euler(px, py, pz, math.pi, yaw, 0), flag_palette[k % len(flag_palette)], "Fabric", can_collide=False, cast_shadow=False, shape="Wedge")


def build_story_props(world_root: ET.Element):
    sp = make_model(world_root, "StoryProps")

    # 1. Wooden Landmark Signposts (9 signposts across trails & all 8 landmarks)
    sign_defs = [
        ("SouthFork", 9.0, 34.0, 54.5, math.radians(-24), "Solstice Valley Trails\nWest: Golden Cove · East: Pine Camp"),
        ("Bridge", -9.0, 34.0, 54.5, math.radians(24), "Solstice River Bridge\n34m · Sunset Suspension Span"),
        ("GoldenCove", -96.0, 3.6, 48.0, math.radians(75), "Golden Cove Pier\n4m · Kayak Dock & Coastal Shore"),
        ("Lighthouse", -118.0, 42.0, 152.0, math.radians(35), "Headland Lighthouse\n42m · Basalt Cape Overlook"),
        ("PineCamp", 71.0, 16.0, 104.0, math.radians(-35), "Whispering Pine Camp\n16m · Cozy Meadow & Cabin"),
        ("Waterfall", 138.0, 19.2, 26.0, math.radians(-20), "Emerald Waterfall Basin\n19m · Gorge Lagoon"),
        ("Timberline", -32.0, 74.0, -140.0, math.radians(22), "Timberline Switchbacks\n74m · Snowline Shelter"),
        ("HotSpring", 46.0, 118.0, -210.0, math.radians(-18), "Frostpeak Hot Spring\n118m · Thermal Mineral Basin"),
        ("Summit", 156.0, 162.0, -256.0, math.radians(-25), "Solstice Glacier Summit\n162m · Glider Launch Deck"),
    ]
    for s_name, sx, sy, sz, syaw, stext in sign_defs:
        build_signpost(sp, f"Signpost_{s_name}", sx, sy, sz, syaw, stext)

    # 1b. Solstice Bridge Overhead Fairy Lights & Terrace Wildflower Planters (visible immediately on join)
    build_string_light_span(sp, "StringLights_BridgeSouth", (-6.2, 47.0, 34.0), (6.2, 47.0, 34.0), 1.4, add_light=False)
    build_string_light_span(sp, "StringLights_BridgeNorth", (-6.2, 47.0, -34.0), (6.2, 47.0, -34.0), 1.4, add_light=False)

    planter_coords = [
        (-7.6, 34.0, 53.8, 0.15),
        (7.6, 34.0, 53.8, -0.15),
        (-11.8, 34.0, 61.5, 0.35),
        (11.8, 34.0, 61.5, -0.35),
    ]
    petal_palette = [
        (238, 128, 152),
        (246, 196, 92),
        (250, 236, 212),
        (168, 156, 224),
    ]
    for p_idx, (px, py, pz, pyaw) in enumerate(planter_coords, start=1):
        pm = make_model(sp, f"TerracePlanter_{p_idx}")
        make_part(pm, "CedarBox", (2.4, 0.85, 1.3), cframe_from_euler(px, py + 0.42, pz, 0, pyaw, 0), (138, 92, 56), "WoodPlanks")
        make_part(pm, "SoilBed", (2.1, 0.25, 1.0), cframe_from_euler(px, py + 0.78, pz, 0, pyaw, 0), (86, 66, 48), "Ground", can_collide=False)
        for f_k, (ox, oz) in enumerate([(-0.62, 0.0), (0.0, 0.12), (0.62, -0.08)]):
            cy, sy = math.cos(pyaw), math.sin(pyaw)
            wx = px + ox * cy + oz * sy
            wz = pz - ox * sy + oz * cy
            fcol = petal_palette[(p_idx + f_k) % len(petal_palette)]
            make_part(pm, f"FlowerPetal_{f_k+1}", (0.48, 0.42, 0.48), cframe_from_euler(wx, py + 1.08, wz, 0, pyaw + f_k * 0.7, 0), fcol, "SmoothPlastic", can_collide=False, cast_shadow=False, shape="Wedge")

    # 2. Whispering Pine Camp Tea Table & Cozy Picnic Blankets (y = 16.0 meadow)
    b1 = make_model(sp, "CampBlanket_1")
    bx1, by1, bz1 = 75.5, 16.0, 117.5
    make_part(b1, "BlanketBase", (6.2, 0.16, 4.8), cframe_from_euler(bx1, by1 + 0.08, bz1, 0, math.radians(18), 0), (196, 112, 86), "Fabric", can_collide=False)
    make_part(b1, "BlanketTrim", (5.4, 0.18, 4.0), cframe_from_euler(bx1, by1 + 0.10, bz1, 0, math.radians(18), 0), (242, 224, 194), "Fabric", can_collide=False)

    b2 = make_model(sp, "CampBlanket_2")
    bx2, by2, bz2 = 76.2, 16.0, 108.5
    make_part(b2, "BlanketBase", (5.4, 0.16, 4.2), cframe_from_euler(bx2, by2 + 0.08, bz2, 0, math.radians(-24), 0), (124, 164, 134), "Fabric", can_collide=False)
    make_part(b2, "BlanketTrim", (4.6, 0.18, 3.4), cframe_from_euler(bx2, by2 + 0.10, bz2, 0, math.radians(-24), 0), (244, 212, 152), "Fabric", can_collide=False)

    tea = make_model(sp, "CampTeaSet")
    make_part(tea, "TableTop", (2.6, 0.24, 1.8), cframe_from_euler(bx1, by1 + 0.92, bz1, 0, math.radians(18), 0), (138, 92, 58), "WoodPlanks")
    for lx, lz in [(-1.0, -0.65), (1.0, -0.65), (-1.0, 0.65), (1.0, 0.65)]:
        make_part(tea, "TableLeg", (0.22, 0.80, 0.22), cframe_from_euler(bx1 + lx * 0.85, by1 + 0.45, bz1 + lz * 0.85), (112, 74, 46), "Wood")
    make_vertical_cylinder(tea, "TeapotBody", 0.62, 0.56, bx1 - 0.2, by1 + 1.32, bz1, (238, 228, 210), "SmoothPlastic", can_collide=False)
    make_part(tea, "TeapotSpout", (0.28, 0.18, 0.16), cframe_from_euler(bx1 + 0.16, by1 + 1.38, bz1, 0, 0, math.radians(25)), (238, 228, 210), "SmoothPlastic", can_collide=False)
    make_vertical_cylinder(tea, "TeaCup_1", 0.28, 0.28, bx1 + 0.55, by1 + 1.18, bz1 + 0.35, (226, 136, 108), "SmoothPlastic", can_collide=False)
    make_vertical_cylinder(tea, "TeaCup_2", 0.28, 0.28, bx1 + 0.45, by1 + 1.18, bz1 - 0.35, (124, 168, 162), "SmoothPlastic", can_collide=False)

    # 3. Pine Camp Poles & Overhead Warm String Lights (3 spans)
    camp_poles = [
        ("CampPole_1", 73.5, 16.0, 122.0, 6.8),
        ("CampPole_2", 73.5, 16.0, 105.5, 6.8),
        ("CampPole_3", 91.5, 16.0, 106.5, 6.8),
    ]
    for pn, px, py, pz, ph in camp_poles:
        pm_pole = make_model(sp, pn)
        make_part(pm_pole, "PostBase", (0.65, 0.6, 0.65), cframe_from_euler(px, py + 0.1, pz), (92, 96, 102), "Granite")
        make_vertical_cylinder(pm_pole, "Stem", 0.30, ph, px, py + ph * 0.5, pz, (104, 68, 44), "Wood")

    build_string_light_span(sp, "StringLights_Camp1", (91.0, 22.4, 120.5), (73.5, 22.6, 122.0), 1.3)
    build_string_light_span(sp, "StringLights_Camp2", (73.5, 22.6, 122.0), (73.5, 22.6, 105.5), 1.3)
    build_string_light_span(sp, "StringLights_Camp3", (73.5, 22.6, 105.5), (91.5, 22.6, 106.5), 1.3)

    # 4. Golden Cove Pier Poles, String Lights & Festive Flag Lines
    for idx, px in enumerate((-118.0, -144.0), start=1):
        make_vertical_cylinder(sp, f"PierOppositePost_{idx}", 0.34, 6.4, px, 7.6, 59.4, (104, 68, 44), "Wood")
        build_string_light_span(sp, f"StringLights_Pier_{idx}", (px, 10.6, 52.6), (px, 10.6, 59.4), 0.7)

    # Entrance & Beach Poles for Flag Lines
    make_vertical_cylinder(sp, "PierGatePoleS", 0.38, 6.6, -103.5, 7.2, 59.5, (104, 68, 44), "Wood")
    make_vertical_cylinder(sp, "PierGatePoleN", 0.38, 6.6, -103.5, 7.2, 52.5, (104, 68, 44), "Wood")
    bp1_y = terrain_height_at(-91.5, 65.5)
    bp1 = make_model(sp, "BeachPole_1")
    make_part(bp1, "PostBase", (0.6, 0.6, 0.6), cframe_from_euler(-91.5, bp1_y + 0.1, 65.5), (92, 96, 102), "Granite")
    make_vertical_cylinder(bp1, "Stem", 0.34, 6.0, -91.5, bp1_y + 3.0, 65.5, (104, 68, 44), "Wood")
    bp2_y = terrain_height_at(-91.5, 46.5)
    bp2 = make_model(sp, "BeachPole_2")
    make_part(bp2, "PostBase", (0.6, 0.6, 0.6), cframe_from_euler(-91.5, bp2_y + 0.1, 46.5), (92, 96, 102), "Granite")
    make_vertical_cylinder(bp2, "Stem", 0.34, 6.0, -91.5, bp2_y + 3.0, 46.5, (104, 68, 44), "Wood")

    build_flag_line(sp, "FlagLine_South", (-103.5, 10.2, 59.5), (-91.5, bp1_y + 5.7, 65.5), 1.1)
    build_flag_line(sp, "FlagLine_North", (-103.5, 10.2, 52.5), (-91.5, bp2_y + 5.7, 46.5), 1.1)

    # 5. Golden Cove Angler's Fishing Hut & Rod Rack (mounted on south pier wing beside PierApproach)
    hut = make_model(sp, "PierFishingHut")
    hx, hy, hz = -112.0, 4.2, 62.6
    make_part(hut, "WingDeck", (8.6, 0.8, 6.4), cframe_from_euler(hx, hy, hz), (144, 98, 60), "WoodPlanks")
    for px in (hx - 3.6, hx + 3.6):
        make_vertical_cylinder(hut, "WingPiling", 1.0, 14.0, px, -2.5, hz + 2.5, (88, 62, 42), "Wood")
    for cx_o in (-3.6, 3.6):
        for cz_o in (-2.4, 2.4):
            make_part(hut, "HutPost", (0.55, 6.4, 0.55), cframe_from_euler(hx + cx_o, hy + 3.5, hz + cz_o), (108, 72, 46), "Wood")
    make_part(hut, "HutBackWall", (7.8, 5.4, 0.45), cframe_from_euler(hx, hy + 3.1, hz + 2.6), (134, 90, 56), "WoodPlanks")
    make_part(hut, "HutRoof", (9.4, 0.65, 7.6), cframe_from_euler(hx, hy + 6.9, hz, math.radians(-12), 0, 0), (168, 86, 68), "RoofShingles")
    make_part(hut, "RodRackBar", (6.0, 0.35, 0.35), cframe_from_euler(hx, hy + 3.2, hz + 2.1), (98, 64, 42), "Wood")
    for r_i, rx_o in enumerate((-2.0, -0.7, 0.7, 2.0)):
        make_part(hut, f"FishingRod_{r_i+1}", (0.14, 5.2, 0.14), cframe_from_euler(hx + rx_o, hy + 3.1, hz + 1.85, math.radians(-10), 0, 0), (168, 124, 78), "Wood", can_collide=False)
    make_part(hut, "BaitCrate1", (1.6, 1.3, 1.4), cframe_from_euler(hx - 2.6, hy + 1.05, hz - 0.6, 0, 0.25, 0), (146, 108, 68), "WoodPlanks")
    make_part(hut, "BaitCrate2", (1.3, 1.0, 1.2), cframe_from_euler(hx - 1.1, hy + 0.90, hz - 0.9, 0, -0.35, 0), (126, 92, 58), "WoodPlanks")
    make_part(hut, "HutLanternBulb", (0.55, 0.65, 0.55), cframe_from_euler(hx + 2.8, hy + 5.8, hz - 2.1), (255, 206, 134), "Neon", can_collide=False, cast_shadow=False)


def build_trail_lanterns(world_root: ET.Element):
    lm = make_model(world_root, "TrailLanterns")
    posts = [
        (-52.0, 62.0),
        (-112.0, 112.0),
        (44.0, 88.0),
        (118.0, 68.0),
        (-22.0, -104.0),
        (12.0, -190.0),
        (112.0, -248.0),
    ]
    for idx, (lx, lz) in enumerate(posts, start=1):
        ly = terrain_height_at(lx + 5.5, lz)
        build_lantern_post(lm, f"TrailLantern_{idx}", lx + 5.5, ly - 0.3, lz, 5.8)


def add_script_item(parent: ET.Element, file_path: Path):
    pass


def build_place() -> str:
    root = ET.Element("roblox", {"version": "4"})

    ws_item, ws_props = make_item(root, "Workspace", "Workspace")
    add_prop(ws_props, "bool", "StreamingEnabled", "false")
    cam_ref = next_ref()
    add_prop(ws_props, "Ref", "CurrentCamera", cam_ref)

    _, cam_props = make_item(ws_item, "Camera", "Camera", cam_ref)
    add_cframe(cam_props, "CFrame", cframe_look_at((0.0, 42.0, 74.0), (-20.0, 34.0, -4.0)))
    add_prop(cam_props, "token", "CameraType", "0")
    add_prop(cam_props, "float", "FieldOfView", "68")

    terrain_item, terrain_props = make_item(ws_item, "Terrain", "Terrain")
    add_prop(terrain_props, "bool", "Decoration", "true")
    _, clouds_props = make_item(terrain_item, "Clouds", "SolsticeClouds")
    add_prop(clouds_props, "float", "Cover", "0.52")
    add_prop(clouds_props, "float", "Density", "0.38")
    add_color3(clouds_props, "Color", 254, 218, 178)

    world_model = make_model(ws_item, "SolsticeWorld")
    build_solstice_bridge(world_model)
    build_golden_cove(world_model)
    build_headland_lighthouse(world_model)
    build_waterfall_and_camp(world_model)
    build_alpine_landmarks(world_model)
    build_trail_lanterns(world_model)
    build_nature_scatter(world_model)
    build_world_details(world_model)
    build_story_props(world_model)

    _, ms_props = make_item(root, "MaterialService", "MaterialService")
    add_prop(ms_props, "bool", "Use2022Materials", "true")

    light_item, l_props = make_item(root, "Lighting", "Lighting")
    add_prop(l_props, "token", "Technology", "4")
    add_prop(l_props, "token", "LightingStyle", str(LIGHTING_STYLE_REALISTIC))
    add_prop(l_props, "bool", "PrioritizeLightingQuality", "true")
    add_prop(l_props, "bool", "GlobalShadows", "true")
    add_prop(l_props, "float", "ShadowSoftness", "0.56")
    add_prop(l_props, "float", "ClockTime", "17.30")
    add_prop(l_props, "float", "GeographicLatitude", "22")
    add_prop(l_props, "float", "Brightness", "3.25")
    add_prop(l_props, "float", "EnvironmentDiffuseScale", "1")
    add_prop(l_props, "float", "EnvironmentSpecularScale", "1")
    add_prop(l_props, "float", "ExposureCompensation", "0.45")
    add_color3(l_props, "Ambient", 122, 98, 88)
    add_color3(l_props, "OutdoorAmbient", 178, 144, 118)
    add_color3(l_props, "ColorShift_Top", 255, 206, 138)
    add_color3(l_props, "ColorShift_Bottom", 134, 106, 128)

    _, atmo_p = make_item(light_item, "Atmosphere", "SolsticeAtmosphere")
    add_prop(atmo_p, "float", "Density", "0.29")
    add_prop(atmo_p, "float", "Offset", "0.20")
    add_color3(atmo_p, "Color", 246, 198, 152)
    add_color3(atmo_p, "Decay", 162, 116, 118)
    add_prop(atmo_p, "float", "Glare", "0.72")
    add_prop(atmo_p, "float", "Haze", "1.95")

    _, sky_p = make_item(light_item, "Sky", "SolsticeSky")
    add_prop(sky_p, "bool", "CelestialBodiesShown", "true")
    add_prop(sky_p, "float", "SunAngularSize", "15")
    add_prop(sky_p, "float", "MoonAngularSize", "14")
    add_prop(sky_p, "int", "StarCount", "3600")

    _, rays_p = make_item(light_item, "SunRaysEffect", "SunsetRays")
    add_prop(rays_p, "bool", "Enabled", "true")
    add_prop(rays_p, "float", "Intensity", "0.22")
    add_prop(rays_p, "float", "Spread", "0.82")

    _, bloom_p = make_item(light_item, "BloomEffect", "SolsticeBloom")
    add_prop(bloom_p, "bool", "Enabled", "true")
    add_prop(bloom_p, "float", "Intensity", "0.34")
    add_prop(bloom_p, "float", "Size", "26")
    add_prop(bloom_p, "float", "Threshold", "1.18")

    _, cc_p = make_item(light_item, "ColorCorrectionEffect", "SolsticeGrading")
    add_prop(cc_p, "bool", "Enabled", "true")
    add_prop(cc_p, "float", "Brightness", "0.01")
    add_prop(cc_p, "float", "Contrast", "0.10")
    add_prop(cc_p, "float", "Saturation", "-0.12")
    add_color3(cc_p, "TintColor", 255, 247, 236)

    _, dof_p = make_item(light_item, "DepthOfFieldEffect", "SolsticeDOF")
    add_prop(dof_p, "bool", "Enabled", "true")
    add_prop(dof_p, "float", "FarIntensity", "0.14")
    add_prop(dof_p, "float", "FocusDistance", "42")
    add_prop(dof_p, "float", "InFocusRadius", "60")
    add_prop(dof_p, "float", "NearIntensity", "0.0")

    _, ss_props = make_item(root, "SoundService", "SoundService")
    add_prop(ss_props, "token", "AmbientReverb", str(REVERB_FOREST))

    rs_item, _ = make_item(root, "ReplicatedStorage", "ReplicatedStorage")
    mods_item, _ = make_item(rs_item, "Folder", "Modules")
    for fp in sorted((SRC_DIR / "shared").glob("*.luau")):
        add_script_item(mods_item, fp)

    rems_item, _ = make_item(rs_item, "Folder", "Remotes")
    for rname in REMOTE_NAMES:
        make_item(rems_item, "RemoteEvent", rname)

    make_item(rs_item, "BindableEvent", "ClientBus")

    sss_item, _ = make_item(root, "ServerScriptService", "ServerScriptService")
    for fp in sorted((SRC_DIR / "server").glob("*.luau")):
        add_script_item(sss_item, fp)

    sp_item, sp_props = make_item(root, "StarterPlayer", "StarterPlayer")
    add_prop(sp_props, "token", "CameraMode", str(CAMERA_MODE_CLASSIC))
    add_prop(sp_props, "float", "CameraMinZoomDistance", "0.5")
    add_prop(sp_props, "float", "CameraMaxZoomDistance", "32")
    add_prop(sp_props, "bool", "EnableMouseLockOption", "true")
    add_prop(sp_props, "float", "CharacterWalkSpeed", "18")
    add_prop(sp_props, "bool", "CharacterUseJumpPower", "true")
    add_prop(sp_props, "float", "CharacterJumpPower", "50")

    sps_item, _ = make_item(sp_item, "StarterPlayerScripts", "StarterPlayerScripts")
    for fp in sorted((SRC_DIR / "client").glob("*.luau")):
        add_script_item(sps_item, fp)

    scs_item, _ = make_item(sp_item, "StarterCharacterScripts", "StarterCharacterScripts")
    for fp in sorted((SRC_DIR / "character").glob("*.luau")):
        add_script_item(scs_item, fp)

    out_tree = ET.ElementTree(root)
    ET.indent(out_tree, space="  ")
    return ET.tostring(root, encoding="unicode")


def write_rbxlx():
    cdata_map: Dict[str, str] = {}
    orig_add_script_item = add_script_item

    def add_script_with_sentinel(parent: ET.Element, file_path: Path):
        name = file_path.name
        if name.endswith(".server.luau"):
            cls = "Script"
            inst_name = name[: -len(".server.luau")]
        elif name.endswith(".client.luau"):
            cls = "LocalScript"
            inst_name = name[: -len(".client.luau")]
        elif name.endswith(".luau"):
            cls = "ModuleScript"
            inst_name = name[: -len(".luau")]
        else:
            return
        src = file_path.read_text(encoding="utf-8").replace("]]>", "]]]]><![CDATA[>")
        sentinel = f"__CDATA_SENTINEL_{uuid.uuid4().hex}__"
        cdata_map[sentinel] = f"<![CDATA[{src}]]>"
        _, props = make_item(parent, cls, inst_name)
        el = ET.SubElement(props, "ProtectedString", {"name": "Source"})
        el.text = sentinel
        stats["scripts"] += 1

    globals()["add_script_item"] = add_script_with_sentinel
    try:
        xml_text = build_place()
    finally:
        globals()["add_script_item"] = orig_add_script_item

    for sentinel, cdata_block in cdata_map.items():
        xml_text = xml_text.replace(sentinel, cdata_block, 1)

    OUT_PATH.write_text(xml_text, encoding="utf-8")
    print(
        f"Generated {OUT_PATH} ({OUT_PATH.stat().st_size:,} bytes): "
        f"{stats['parts']} parts, {stats['models']} models, "
        f"{stats['lights']} lights, {stats['scripts']} scripts."
    )


if __name__ == "__main__":
    write_rbxlx()
