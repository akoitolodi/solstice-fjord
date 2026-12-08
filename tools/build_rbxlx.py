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
) -> Tuple[ET.Element, str]:
    ref = next_ref()
    item, props = make_item(parent, class_name, name, ref)
    add_prop(props, "bool", "Anchored", "true" if anchored else "false")
    add_cframe(props, "CFrame", cf)
    add_prop(props, "bool", "CanCollide", "true" if can_collide else "false")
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
) -> Tuple[ET.Element, str]:
    """In Roblox, Cylinder parts extend along local X. Always place height along X and rotate rz = pi/2."""
    return make_part(
        parent,
        name,
        (height, diameter, diameter),
        cframe_from_euler(x, y, z, 0.0, ry, math.pi / 2.0),
        color,
        material,
        can_collide=can_collide,
        transparency=transparency,
        cast_shadow=cast_shadow,
        shape="Cylinder",
    )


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
    rng = random.Random(77)
    for i in range(8):
        ang = i * (math.pi / 4.0)
        make_part(
            cm,
            f"CoveFireRock_{i+1}",
            (1.15, 0.8, 1.0),
            cframe_from_euler(-92.0 + math.cos(ang) * 2.2, fire_y + 0.25, 70.0 + math.sin(ang) * 2.2, 0, rng.uniform(0, 6.28), 0),
            (104, 108, 114),
            "Rock",
        )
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
    make_part(lm, "KeeperWindow", (4.2, 2.8, 0.3), cframe_from_euler(bx + 15.0, by + 5.2, bz - 4.4), (255, 212, 138), "Neon", cast_shadow=False)
    make_part(lm, "KeeperRoof", (15.5, 2.2, 13.0), cframe_from_euler(bx + 15.0, by + 10.2, bz - 10.0), (154, 62, 54), "RoofShingles")

    build_bench(lm, "CapeOverlookBench", bx - 10.0, by + 0.4, bz - 12.0, yaw=math.radians(65))
    build_lantern_post(lm, "CapeLantern", bx + 4.0, by + 0.4, bz - 14.0, 6.0)


def build_waterfall_and_camp(world_root: ET.Element):
    wm = make_model(world_root, "WaterfallBasinProps")
    make_part(wm, "LagoonViewDeck", (14.0, 1.0, 12.0), cframe_from_euler(146.0, 19.2, 18.0), (138, 94, 58), "WoodPlanks")
    make_vertical_cylinder(wm, "LagoonPierL", 1.1, 10.0, 140.0, 14.5, 13.0, (88, 60, 40), "Wood")
    make_vertical_cylinder(wm, "LagoonPierR", 1.1, 10.0, 152.0, 14.5, 13.0, (88, 60, 40), "Wood")
    build_bench(wm, "LagoonBench", 143.0, 19.7, 21.0, yaw=math.pi)
    build_lantern_post(wm, "LagoonLantern", 151.0, 19.7, 21.0, 5.5)

    make_part(wm, "RiverGorgeDockDeck", (10.0, 0.9, 14.0), cframe_from_euler(98.0, 2.6, 12.0), (136, 92, 56), "WoodPlanks")
    make_part(wm, "RiverDockStep", (9.0, 0.9, 6.0), cframe_from_euler(98.0, 3.0, 20.0), (126, 84, 50), "WoodPlanks")
    build_lantern_post(wm, "RiverDockLantern", 94.0, 3.0, 16.0, 5.2)

    pm = make_model(world_root, "WhisperingPineCamp")
    cx, cy, cz = 82.0, 16.0, 114.0
    for i in range(8):
        ang = i * (math.pi / 4.0)
        make_part(pm, f"CampRock_{i+1}", (1.15, 0.85, 1.0), cframe_from_euler(cx + math.cos(ang) * 2.3, cy + 0.3, cz + math.sin(ang) * 2.3, 0, ang, 0), (108, 112, 118), "Rock")
    build_bench(pm, "CampBench1", cx, cy, cz + 7.2, yaw=0.0)
    build_bench(pm, "CampBench2", cx + 7.2, cy, cz, yaw=math.pi * 0.5)
    build_lantern_post(pm, "CampLantern", cx - 8.5, cy, cz - 6.0, 6.2)

    rx, ry, rz = 98.0, 16.0, 124.0
    make_part(pm, "CabinFoundation", (16.0, 1.4, 14.0), cframe_from_euler(rx, ry + 0.6, rz), (104, 108, 114), "Cobblestone")
    make_part(pm, "CabinWallN", (14.0, 8.0, 2.0), cframe_from_euler(rx, ry + 5.2, rz - 5.5), (124, 82, 52), "Wood")
    make_part(pm, "CabinWallS", (14.0, 8.0, 2.0), cframe_from_euler(rx, ry + 5.2, rz + 5.5), (124, 82, 52), "Wood")
    make_part(pm, "CabinWallE", (2.0, 8.0, 13.0), cframe_from_euler(rx + 6.0, ry + 5.2, rz), (124, 82, 52), "Wood")
    make_part(pm, "CabinWallW", (2.0, 8.0, 13.0), cframe_from_euler(rx - 6.0, ry + 5.2, rz), (124, 82, 52), "Wood")
    make_part(pm, "CabinGlowWindow", (0.3, 3.2, 4.6), cframe_from_euler(rx - 7.1, ry + 5.4, rz), (255, 206, 132), "Neon", cast_shadow=False)
    make_part(pm, "CabinRoofL", (16.5, 2.0, 8.5), cframe_from_euler(rx, ry + 10.6, rz - 3.6, math.radians(-22), 0, 0), (88, 62, 46), "RoofShingles")
    make_part(pm, "CabinRoofR", (16.5, 2.0, 8.5), cframe_from_euler(rx, ry + 10.6, rz + 3.6, math.radians(22), 0, 0), (88, 62, 46), "RoofShingles")
    make_part(pm, "CabinChimney", (2.4, 12.0, 2.4), cframe_from_euler(rx + 4.5, ry + 7.5, rz - 3.5), (112, 116, 122), "Brick")


def build_alpine_landmarks(world_root: ET.Element):
    tm = make_model(world_root, "TimberlineRest")
    tx, ty, tz = -38.0, 74.0, -148.0
    make_part(tm, "TimberDeck", (14.0, 1.0, 12.0), cframe_from_euler(tx, ty + 0.4, tz), (126, 86, 56), "WoodPlanks")
    make_part(tm, "ShelterPillarNW", (1.2, 8.5, 1.2), cframe_from_euler(tx - 5.5, ty + 5.0, tz - 4.5), (96, 64, 42), "Wood")
    make_part(tm, "ShelterPillarNE", (1.2, 8.5, 1.2), cframe_from_euler(tx + 5.5, ty + 5.0, tz - 4.5), (96, 64, 42), "Wood")
    make_part(tm, "ShelterPillarSW", (1.2, 8.5, 1.2), cframe_from_euler(tx - 5.5, ty + 5.0, tz + 4.5), (96, 64, 42), "Wood")
    make_part(tm, "ShelterPillarSE", (1.2, 8.5, 1.2), cframe_from_euler(tx + 5.5, ty + 5.0, tz + 4.5), (96, 64, 42), "Wood")
    make_part(tm, "ShelterRoofSnowCap", (15.0, 2.2, 13.0), cframe_from_euler(tx, ty + 10.2, tz, math.radians(8), 0, 0), (238, 246, 255), "Marble")
    build_bench(tm, "TimberlineBench", tx + 3.0, ty + 0.9, tz + 3.0, yaw=math.radians(-25))
    build_lantern_post(tm, "TimberlineLantern", tx - 5.5, ty + 0.9, tz + 5.5, 5.5)

    fm = make_model(world_root, "FrostpeakHotSpring")
    for i in range(14):
        ang = i * (2.0 * math.pi / 14.0)
        rx = 44.0 + math.cos(ang) * 10.8
        rz = -222.0 + math.sin(ang) * 10.8
        make_part(fm, f"PoolRimRock_{i+1}", (4.2, 2.0, 3.6), cframe_from_euler(rx, 117.5, rz, 0.1, -ang, -0.08), (118, 124, 132), "Granite")
    make_part(fm, "BathhouseDeck", (11.0, 1.0, 9.0), cframe_from_euler(54.0, 118.2, -214.0), (138, 94, 58), "WoodPlanks")
    build_bench(fm, "SpringBench", 54.0, 118.7, -212.0, yaw=math.radians(135))
    build_lantern_post(fm, "SpringLantern1", 57.5, 118.7, -217.5, 5.4)
    build_lantern_post(fm, "SpringLantern2", 33.5, 118.2, -219.5, 5.4)

    lx, ly, lz = 72.0, 118.0, -226.0
    make_part(fm, "LodgeDeck", (18.0, 1.6, 16.0), cframe_from_euler(lx, ly + 0.7, lz), (124, 84, 52), "WoodPlanks")
    make_part(fm, "LodgeAFrameL", (16.5, 2.2, 13.0), cframe_from_euler(lx - 4.2, ly + 8.5, lz, 0, 0, math.radians(56)), (96, 62, 42), "Wood")
    make_part(fm, "LodgeAFrameR", (16.5, 2.2, 13.0), cframe_from_euler(lx + 4.2, ly + 8.5, lz, 0, 0, math.radians(-56)), (96, 62, 42), "Wood")
    make_part(fm, "LodgeSnowTrimL", (16.2, 0.8, 12.6), cframe_from_euler(lx - 4.9, ly + 9.1, lz, 0, 0, math.radians(56)), (240, 248, 255), "Marble")
    make_part(fm, "LodgeSnowTrimR", (16.2, 0.8, 12.6), cframe_from_euler(lx + 4.9, ly + 9.1, lz, 0, 0, math.radians(-56)), (240, 248, 255), "Marble")
    make_part(fm, "LodgeBackWall", (14.0, 12.0, 2.0), cframe_from_euler(lx, ly + 7.0, lz - 6.5), (122, 82, 52), "WoodPlanks")
    make_part(fm, "LodgeGlowFront", (8.0, 8.0, 0.4), cframe_from_euler(lx, ly + 6.0, lz + 5.8), (255, 208, 136), "Neon", cast_shadow=False)
    glow_p, _ = make_part(fm, "LodgeWarmPorch", (1.2, 1.2, 1.2), cframe_from_euler(lx, ly + 6.0, lz + 7.2), (255, 206, 130), "Neon", can_collide=False, cast_shadow=False)
    add_point_light(glow_p, "LanternGlow", (255, 198, 122), 2.4, 34.0)

    sm = make_model(world_root, "GlacierSummitOverlook")
    sx, sy, sz = 164.0, 162.0, -268.0
    make_part(sm, "SummitDeck", (20.0, 1.2, 18.0), cframe_from_euler(sx, sy + 0.5, sz), (138, 94, 58), "WoodPlanks")
    make_part(sm, "WindGlassN", (18.0, 3.6, 0.35), cframe_from_euler(sx, sy + 2.9, sz - 8.6), (206, 232, 248), "Glass", transparency=0.62, cast_shadow=False)
    make_part(sm, "WindGlassE", (0.35, 3.6, 16.0), cframe_from_euler(sx + 9.6, sy + 2.9, sz), (206, 232, 248), "Glass", transparency=0.62, cast_shadow=False)
    make_part(sm, "SummitCairnBase", (4.4, 2.4, 4.4), cframe_from_euler(sx + 4.0, sy + 2.3, sz - 4.0), (112, 118, 128), "Granite")
    make_part(sm, "SummitCairnTop", (2.6, 3.2, 2.6), cframe_from_euler(sx + 4.0, sy + 4.8, sz - 4.0, 0.15, 0.6, -0.1), (206, 236, 250), "Marble", shape="Wedge")
    build_bench(sm, "SummitBench", sx + 1.0, sy + 1.1, sz - 6.0, yaw=0.0)
    build_lantern_post(sm, "SummitBeacon", sx + 7.5, sy + 1.1, sz + 6.0, 6.8)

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
    trunk_h = 15.0 * scale
    # Embedded upright cylinder trunk (bottom sunk ~4 studs below ground before runtime raycast snap)
    make_vertical_cylinder(tm, "Trunk", 1.35 * scale, trunk_h, x, y + trunk_h * 0.5 - 3.5, z, (84, 58, 40), "Wood", ry=rng.uniform(0, 6.28))

    is_snowy = y >= 72.0
    tiers = [
        (8.6 * scale, 1.4 * scale, 5.8 * scale),
        (7.0 * scale, 1.3 * scale, 8.2 * scale),
        (5.4 * scale, 1.2 * scale, 10.6 * scale),
        (3.8 * scale, 1.1 * scale, 12.8 * scale),
        (2.2 * scale, 1.0 * scale, 14.6 * scale),
    ]
    b_idx = 0
    for t_i, (span, thick, dy) in enumerate(tiers):
        col = (224, 236, 248) if (is_snowy and t_i >= 2) else ((42, 82, 50) if t_i % 2 == 0 else (34, 70, 44))
        mat = "Marble" if (is_snowy and t_i >= 2) else "LeafyGrass"
        for sub in range(2):
            b_idx += 1
            yaw = rng.uniform(0, math.pi) + sub * (math.pi * 0.5)
            droop = rng.uniform(-0.18, 0.18)
            make_part(
                tm,
                f"EvergreenBough_{b_idx}",
                (span, thick, span * 0.65),
                cframe_from_euler(x, y + dy - 1.5, z, droop, yaw, -droop),
                col,
                mat,
                can_collide=False,
            )


def build_realistic_deciduous(parent: ET.Element, name: str, x: float, y: float, z: float, scale: float, leaf_prefix: str, col_a: Tuple[int, int, int], col_b: Tuple[int, int, int], rng: random.Random):
    tm = make_model(parent, name)
    trunk_h = 11.0 * scale
    make_vertical_cylinder(tm, "Trunk", 1.15 * scale, trunk_h, x, y + trunk_h * 0.5 - 3.0, z, (98, 72, 52), "Wood")
    # Branching angled wood limbs + multi-cluster organic leaves (ZERO round balls!)
    for idx, (ox, oy, oz, sx, sy, sz) in enumerate([
        (-2.2 * scale, 7.6 * scale, 1.2 * scale, 6.2 * scale, 3.6 * scale, 5.8 * scale),
        (2.4 * scale, 8.0 * scale, -1.0 * scale, 5.8 * scale, 3.8 * scale, 6.0 * scale),
        (0.2 * scale, 9.4 * scale, 2.0 * scale, 6.4 * scale, 3.6 * scale, 5.4 * scale),
        (-0.8 * scale, 9.8 * scale, -2.0 * scale, 5.4 * scale, 3.4 * scale, 5.6 * scale),
        (0.0, 10.6 * scale, 0.0, 5.8 * scale, 3.4 * scale, 5.2 * scale),
    ]):
        col = col_a if idx % 2 == 0 else col_b
        make_part(
            tm,
            f"{leaf_prefix}_{idx+1}",
            (sx, sy, sz),
            cframe_from_euler(x + ox, y + oy - 1.2, z + oz, rng.uniform(-0.22, 0.22), rng.uniform(0, 6.28), rng.uniform(-0.22, 0.22)),
            col,
            "LeafyGrass",
            can_collide=False,
        )


def build_nature_scatter(world_root: ET.Element):
    nm = make_model(world_root, "Nature")
    rng = random.Random(202612)
    trees_placed = 0
    attempts = 0
    while trees_placed < 145 and attempts < 2600:
        attempts += 1
        x = rng.uniform(-110.0, 290.0)
        z = rng.uniform(-315.0, 235.0)
        if not is_clear_of_trails_and_landmarks(x, z, 18.0):
            continue
        y = terrain_height_at(x, z)
        if y < 5.5 or y > 130.0:
            continue
        trees_placed += 1
        scale = rng.uniform(0.95, 1.45)

        # Mix realistic Alpine Pines with Seasonal Deciduous Blossom/Maple/Valley trees!
        dist_wf = math.sqrt((x - 150.0) ** 2 + (z + 8.0) ** 2)
        dist_camp = math.sqrt((x - 82.0) ** 2 + (z - 114.0) ** 2)
        if y < 68.0 and dist_wf < 95.0 and rng.random() < 0.65:
            build_realistic_deciduous(nm, f"FjordDeciduous_{trees_placed}", x, y, z, scale, "SpringLeaf", (246, 186, 208), (252, 232, 240), rng)
        elif y < 68.0 and dist_camp < 85.0 and rng.random() < 0.65:
            build_realistic_deciduous(nm, f"FjordDeciduous_{trees_placed}", x, y, z, scale, "AutumnLeaf", (218, 86, 48), (236, 168, 56), rng)
        elif y < 62.0 and rng.random() < 0.38:
            build_realistic_deciduous(nm, f"FjordDeciduous_{trees_placed}", x, y, z, scale, "DeciduousLeaf", (76, 124, 58), (98, 138, 62), rng)
        else:
            build_realistic_evergreen(nm, f"FjordPine_{trees_placed}", x, y, z, scale, rng)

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
    add_prop(clouds_props, "float", "Cover", "0.54")
    add_prop(clouds_props, "float", "Density", "0.40")
    add_color3(clouds_props, "Color", 255, 212, 166)

    world_model = make_model(ws_item, "SolsticeWorld")
    build_solstice_bridge(world_model)
    build_golden_cove(world_model)
    build_headland_lighthouse(world_model)
    build_waterfall_and_camp(world_model)
    build_alpine_landmarks(world_model)
    build_trail_lanterns(world_model)
    build_nature_scatter(world_model)

    _, ms_props = make_item(root, "MaterialService", "MaterialService")
    add_prop(ms_props, "bool", "Use2022Materials", "true")

    light_item, l_props = make_item(root, "Lighting", "Lighting")
    add_prop(l_props, "token", "Technology", "4")
    add_prop(l_props, "token", "LightingStyle", str(LIGHTING_STYLE_REALISTIC))
    add_prop(l_props, "bool", "PrioritizeLightingQuality", "true")
    add_prop(l_props, "bool", "GlobalShadows", "true")
    add_prop(l_props, "float", "ShadowSoftness", "0.44")
    add_prop(l_props, "float", "ClockTime", "17.42")
    add_prop(l_props, "float", "GeographicLatitude", "22")
    add_prop(l_props, "float", "Brightness", "3.1")
    add_prop(l_props, "float", "EnvironmentDiffuseScale", "1")
    add_prop(l_props, "float", "EnvironmentSpecularScale", "1")
    add_prop(l_props, "float", "ExposureCompensation", "0.12")
    add_color3(l_props, "Ambient", 86, 62, 58)
    add_color3(l_props, "OutdoorAmbient", 144, 106, 86)
    add_color3(l_props, "ColorShift_Top", 255, 194, 114)
    add_color3(l_props, "ColorShift_Bottom", 114, 86, 116)

    _, atmo_p = make_item(light_item, "Atmosphere", "SolsticeAtmosphere")
    add_prop(atmo_p, "float", "Density", "0.28")
    add_prop(atmo_p, "float", "Offset", "0.16")
    add_color3(atmo_p, "Color", 252, 188, 128)
    add_color3(atmo_p, "Decay", 164, 98, 108)
    add_prop(atmo_p, "float", "Glare", "0.86")
    add_prop(atmo_p, "float", "Haze", "1.72")

    _, sky_p = make_item(light_item, "Sky", "SolsticeSky")
    add_prop(sky_p, "bool", "CelestialBodiesShown", "true")
    add_prop(sky_p, "float", "SunAngularSize", "15")
    add_prop(sky_p, "float", "MoonAngularSize", "14")
    add_prop(sky_p, "int", "StarCount", "3600")

    _, rays_p = make_item(light_item, "SunRaysEffect", "SunsetRays")
    add_prop(rays_p, "bool", "Enabled", "true")
    add_prop(rays_p, "float", "Intensity", "0.28")
    add_prop(rays_p, "float", "Spread", "0.82")

    _, bloom_p = make_item(light_item, "BloomEffect", "SolsticeBloom")
    add_prop(bloom_p, "bool", "Enabled", "true")
    add_prop(bloom_p, "float", "Intensity", "0.44")
    add_prop(bloom_p, "float", "Size", "26")
    add_prop(bloom_p, "float", "Threshold", "1.05")

    _, cc_p = make_item(light_item, "ColorCorrectionEffect", "SolsticeGrading")
    add_prop(cc_p, "bool", "Enabled", "true")
    add_prop(cc_p, "float", "Brightness", "0.02")
    add_prop(cc_p, "float", "Contrast", "0.08")
    add_prop(cc_p, "float", "Saturation", "0.10")
    add_color3(cc_p, "TintColor", 255, 250, 245)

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
