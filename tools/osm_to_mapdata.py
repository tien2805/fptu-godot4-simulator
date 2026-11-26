# -*- coding: utf-8 -*-
"""Derive assets/data/mapdata.json (the only geographic file that ships) from the raw OpenStreetMap extracts
in reference_data/osm/.  Pure Python (json + math), no third-party packages.

Frame: Godot world units = metres. x = east, z = -north (so north is -Z, Godot forward), y up.
Origin (0,0) = FPT University HCMC campus centroid (10.8414168 N, 106.8100745 E).

Scope (first open-world build, decided by the owner 2026-10-21):
  * campus region      : everything within CAMPUS_R metres of the origin
  * Vinhomes region    : everything within VIN_R metres of tower BE6 (The Beverly, the mall, the bus station, golf, parks)
  * corridor           : everything within CORR_R metres of the real BE6 -> FPTU route (roads + low-detail blocks)

Real-streets pass (wave "phố thật", plan docs/superpowers/plans/2026-11-19-rs-data.md, brief 2026-11-19-real-streets-brief.md):
  * region rule  : every building=apartments whose centroid lies inside the Vinhomes Grand Park landuse way
                   (VINHOMES_LANDUSE_WAY) is kept whatever its distance to BE6 or the route: region "vinhomes",
                   "skyline": true (17 towers: S1.01, S1.07, S2.01, S2.05, S3.03, S3.05, S7.02, S7.03, S8.01-S8.03,
                   S9.01-S9.03, Lumière Boulevard Tower C, D, E), plus one synthetic office tower (id 9100000001).
                   Counts: 58 tower/beverly buildings in the vinhomes region (40 before), 74 skinned buildings (the 70
                   apartment towers in VGP, the mall, the Ginza block, F-Town 3 and the office tower).
  * real_levels(): storeys per subdivision (OSM tags win), real_buildings(): skin / podium / crown / display,
    road_profiles(): real widths, aprons, verges and medians per road with two guards (a widened carriageway stays
    0.5 m clear of every OSM footprint; no widened road within CINE_CLEAR m of a baked cinematic stage),
    real_landmarks(): the landmark points of the wave (MapData.landmark()).

Run:  python tools/osm_to_mapdata.py
Data (c) OpenStreetMap contributors, ODbL 1.0 - https://www.openstreetmap.org/copyright
"""
import io, json, math, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "reference_data", "osm")
OUT = os.path.join(ROOT, "assets", "data", "mapdata.json")
# Microsoft Global ML Building Footprints (CDLA-Permissive-2.0), already filtered to the game scope by
# reference_data/msbuildings/scope_extract.json (see reference_data/README.md). Optional: skipped if absent.
MS_EXTRACT = os.path.join(ROOT, "reference_data", "msbuildings", "scope_extract.json")
MS_ID_BASE = 9000000000            # synthetic integer ids for Microsoft footprints (OSM ids are < 2e10 but never this range in scope)
VINHOMES_LANDUSE_WAY = 1223373335  # whole Vinhomes Grand Park compound: OSM is complete inside, Microsoft imagery predates the towers
MS_ATTRIBUTION = "Building footprints (c) Microsoft, Global ML Building Footprints, CDLA-Permissive-2.0 (https://cdla.dev/permissive-2-0/)."
LAT0, LON0 = 10.8414168, 106.8100745
KX = 111320.0 * math.cos(math.radians(LAT0))
KY = 110574.0
CAMPUS_R = 700.0
VIN_R = 900.0
CORR_R = 150.0
BE6_WAY = 1308943355
CAMPUS_PLOT_WAY = 1022939891
CAMPUS_RING_REL = 13698121
HUTECH_PLOT_WAY = 1271061070
HUTECH_BLD_WAY = 605379728

ROAD_CLASS = {  # width in metres of ONE carriageway (oneway ways are one carriageway each), lanes default
    "motorway": (11.0, 3), "trunk": (11.0, 3), "primary": (10.5, 3), "secondary": (8.0, 2), "tertiary": (7.0, 2),
    "residential": (6.0, 2), "unclassified": (6.0, 2), "living_street": (5.0, 1), "service": (4.0, 1),
    "motorway_link": (6.0, 1), "trunk_link": (6.0, 1), "primary_link": (6.0, 1), "secondary_link": (6.0, 1), "tertiary_link": (6.0, 1),
    "pedestrian": (4.0, 0), "footway": (2.0, 0), "path": (1.5, 0), "cycleway": (2.5, 0), "steps": (2.0, 0),
}
# Brand and shop names shown in game are fictional (owner decision D5, spec 2026-11-17-waves-8-9 section 18): every
# commercial POI, area and building gets a parody of a chain or an invented name from scripts/roam/StreetNames.gd (by
# kind). Streets, areas, universities, towers, parks and the bus stops named after them keep their public names.
# tests/test_no_real_brands.gd checks the display fields of the output.
DISPLAY_NAME = {
    # chains: parodies (spec 18.2)
    "Vincom Mega Mall": "VinMall Grand Park", "TTTM Vincom": "TTTM VinMall", "Đối diện TTTM Vincom": "Đối diện TTTM VinMall",
    "Highlands Coffee": "Lowlands Coffee", "Gong Cha": "Gong Trà", "Pharmacity": "Pharmacitea",
    "Nhà thuốc Long Châu": "Nhà thuốc Long Chầu", "Viettel Post": "Việt Tèo Post", "Bách Hóa XANH": "Bách Hoá XANH LÈ",
    "Napoli Coffee": "Napoly Coffee", "Decathlon": "Decathlón", "Passio Coffee FPT": "Phê Xỉu Coffee", "7-Eleven": "Cóc Mart 24h",
    "WinMart+": "ThuaMart+", "VinMart": "ThuaMart+", "GS25": "GS52", "Co.op Food S3.02": "Cô Óp Food S3.02",
    "BreadTalk Vinhomes Grand Park": "BreadTám Vinhomes Grand Park", "King Food Mart - S10.02 Vinhomes Grand Park": "Vua Food Mart - S10.02",
    "Mixui": "Mì Xui", "Thegioinem.com": "Thế Giới Nằm", "Hicar Thủ Đức II": "Tiệm Sửa Xe Tư Lốp",
    "Jabil Vietnam": "Khu công nghệ cao (cổng B)", "Trạm xe bus điện VinBus": "Trạm VèoBus",
    "Techcombank": "Ngân Hàng Cóc Vàng", "ACB Lite - Vinhomes Grand Park": "Ngân Hàng Cóc Vàng", "Nam A Bank": "Ngân Hàng Cóc Vàng",
    "Công ty CP DV Công nghệ Tin học HPT Vietnam": "Tòa văn phòng Khu công nghệ cao",
    # small real businesses: an invented name of the same kind (spec 18.3)
    "CH Nhỏ : 38 Đường số 12 . Long Thạnh Mỹ . Q9": "Tạp Hóa Cô Ba (không bán chịu)", "Cam Táo Mart": "Tạp Hóa Cô Ba (không bán chịu)",
    "HiepDoanShop": "Cóc Mart 24h", "Gạo Nước Thiên An": "Gạo Ngon Hết Sẩy",
    "Phở Hân": "Phở Tái Lăn Tăn", "Motto Pho": "Phở Tái Lăn Tăn", "Bún Bò Phú Lộc": "Bún Bò Bà Tám Lắm Lời",
    "Cơm tấm Út Thương 3": "Cơm Tấm Sườn Khổng Lồ", "Hủ tiếu Mỹ Tho": "Hủ Tiếu Gõ Không Gõ", "Dê Song Quán": "Lẩu Dê Ông Nội",
    "Lẩu dê Ông Bố": "Lẩu Dê Ông Nội", "Lẩu bò Năm Cảnh": "Cá Viên Chiên Cổng Trường", "Hải sản Đậu Đậu": "Ốc Đêm Không Ngủ",
    "Ẩm thực 581": "Chè Bà Ba Mươi", "City Food": "Bánh Mì Ổ Bự", "Ẩm thực Panda Garden": "Bánh Tráng Trộn Cô Hai Lúa",
    "Chill Coffee & Tea": "Cà Phê Thức Tới Sáng", "Vintage Taste Deli Cafe": "Cà Phê Võng Ngủ Quên",
    "Style Barber Shop": "Cắt Tóc Chú Ba Kéo", "Hà Nội tóc": "Cắt Tóc Chú Ba Kéo", "Vinhair": "Cắt Tóc Chú Ba Kéo",
    "Nhà thuốc Thiên An": "Nhà Thuốc Uống Là Khỏi", "Nhà Sách Khánh An": "Nhà Sách Còn Nguyên Seal",
    "mr khiem bank": "Ngân Hàng Cóc Vàng", "Điện Nước Phú Thành": "Điện Nước Rò Rỉ",
    "KIKAHI GARDEN": "Nội Thất Ế Ẩm", "Trang trí Nội thất Hoàng Duy": "Nội Thất Ế Ẩm", "Sắc màu decor": "Nội Thất Ế Ẩm",
    "Màn cửa Đức Phát": "Nội Thất Ế Ẩm", "Đồ gỗ Huỳnh Phúc": "Nội Thất Ế Ẩm", "Thế giới gạch khổ lớn An Gia": "Nội Thất Ế Ẩm",
}


def xy(p):
    """lat/lon dict -> (x east, z south) metres"""
    return ((p["lon"] - LON0) * KX, -(p["lat"] - LAT0) * KY)


def load(name):
    with io.open(os.path.join(SRC, name), encoding="utf-8") as f:
        return json.load(f)["elements"]


def rings_of(e):
    if e["type"] == "way" and e.get("geometry"):
        return [[xy(p) for p in e["geometry"]]]
    if e["type"] == "relation":
        outer, inner = [], []
        for m in e.get("members", []):
            if not m.get("geometry"):
                continue
            (inner if m.get("role") == "inner" else outer).append([xy(p) for p in m["geometry"]])
        return outer + inner
    return []


def centroid(pts):
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


def area(pts):
    a = 0.0
    for i in range(len(pts) - 1):
        a += pts[i][0] * pts[i + 1][1] - pts[i + 1][0] * pts[i][1]
    return abs(a) / 2.0


def simplify(pts, eps=0.5):
    """Douglas-Peucker"""
    if len(pts) < 3:
        return pts

    def dist(p, a, b):
        ax, ay = a; bx, by = b; px, py = p
        dx, dy = bx - ax, by - ay
        L2 = dx * dx + dy * dy
        if L2 < 1e-9:
            return math.hypot(px - ax, py - ay)
        t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / L2))
        return math.hypot(px - (ax + t * dx), py - (ay + t * dy))

    dmax, idx = 0.0, 0
    for i in range(1, len(pts) - 1):
        d = dist(pts[i], pts[0], pts[-1])
        if d > dmax:
            dmax, idx = d, i
    if dmax > eps:
        return simplify(pts[:idx + 1], eps)[:-1] + simplify(pts[idx:], eps)
    return [pts[0], pts[-1]]


def seg_dist(p, a, b):
    ax, ay = a; bx, by = b; px, py = p
    dx, dy = bx - ax, by - ay
    L2 = dx * dx + dy * dy
    if L2 < 1e-9:
        return math.hypot(px - ax, py - ay)
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / L2))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def r2(v):
    return round(v, 2)


def point_in_poly(p, poly):
    x, z = p
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, zi = poly[i]
        xj, zj = poly[j]
        if (zi > z) != (zj > z) and x < (xj - xi) * (z - zi) / ((zj - zi) or 1e-12) + xi:
            inside = not inside
        j = i
    return inside


def bbox_of(pts):
    xs = [p[0] for p in pts]
    zs = [p[1] for p in pts]
    return (min(xs), min(zs), max(xs), max(zs))


class Grid:
    """Uniform grid of items by bounding box for fast neighbourhood queries."""
    def __init__(self, cell=50.0):
        self.cell = cell
        self.cells = {}

    def _keys(self, bb):
        c = self.cell
        for gx in range(int(math.floor(bb[0] / c)), int(math.floor(bb[2] / c)) + 1):
            for gz in range(int(math.floor(bb[1] / c)), int(math.floor(bb[3] / c)) + 1):
                yield (gx, gz)

    def add(self, bb, item):
        for k in self._keys(bb):
            self.cells.setdefault(k, []).append(item)

    def query(self, bb):
        seen = set()
        for k in self._keys(bb):
            for it in self.cells.get(k, []):
                if id(it) not in seen:
                    seen.add(id(it))
                    yield it


def merge_microsoft(buildings, roads, water, els, plot, hutech_plot):
    """Add Microsoft footprints where OSM has no building. Returns (added, stats)."""
    if not os.path.exists(MS_EXTRACT):
        return [], {"skipped": "no extract"}
    ms = json.load(io.open(MS_EXTRACT, encoding="utf-8"))["buildings"]
    vin = els.get(("way", VINHOMES_LANDUSE_WAY))
    vin_poly = rings_of(vin)[0] if vin else []
    osm_grid = Grid(60.0)
    for b in buildings:
        poly = [tuple(p) for p in b["outer"]]
        osm_grid.add(bbox_of(poly), poly)
    road_grid = Grid(40.0)
    for r in roads:
        if r["lanes"] <= 0:
            continue
        pts = r["points"]
        half = r["width"] * 0.5 + 0.5
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            road_grid.add((min(a[0], b[0]) - half, min(a[1], b[1]) - half, max(a[0], b[0]) + half, max(a[1], b[1]) + half), (a, b, half))
    water_polys = [[tuple(p) for p in w["outer"]] for w in water if w.get("kind") == "area"]
    stats = {"input": len(ms), "small": 0, "huge": 0, "osm_dup": 0, "vinhomes": 0, "campus_plot": 0, "hutech_plot": 0, "road": 0, "water": 0}
    added = []
    for idx, m in enumerate(ms):
        poly = [tuple(p) for p in m["outer"]]
        a = float(m["area"])
        if a < 25.0:
            stats["small"] += 1
            continue
        if a > 30000.0:
            stats["huge"] += 1
            continue
        c = centroid(poly[:-1] if poly[0] == poly[-1] else poly)
        if vin_poly and point_in_poly(c, vin_poly):
            stats["vinhomes"] += 1
            continue
        if point_in_poly(c, plot):
            stats["campus_plot"] += 1
            continue
        if point_in_poly(c, hutech_plot):
            stats["hutech_plot"] += 1
            continue
        bb = bbox_of(poly)
        dup = False
        for op in osm_grid.query(bb):
            if point_in_poly(c, op) or point_in_poly(centroid(op), poly) or sum(1 for p in poly[:-1] if point_in_poly(p, op)) * 2 >= len(poly) - 1:
                dup = True
                break
        if dup:
            stats["osm_dup"] += 1
            continue
        on_road = False
        for (ra, rb, half) in road_grid.query((c[0], c[1], c[0], c[1])):
            if seg_dist(c, ra, rb) < half:
                on_road = True
                break
        if on_road:
            stats["road"] += 1
            continue
        if any(point_in_poly(c, wp) for wp in water_polys):
            stats["water"] += 1
            continue
        h = ((idx + 1) * 2654435761) % 1000 / 1000.0      # deterministic 0..1 per footprint
        if a < 60.0:
            lv, style = 2 + int(h * 2), "shophouse"           # 2-3
        elif a < 200.0:
            lv, style = 2 + int(h * 3), "shophouse"           # 2-4 tube houses
        elif a < 600.0:
            lv, style = 2 + int(h * 2), "shophouse"           # 2-3
        elif a < 3000.0:
            lv, style = 1 + int(h * 2), "industrial"          # 1-2
        else:
            lv, style = 2, "industrial"
        if float(m.get("height", -1.0)) > 0.0:
            lv = max(1, int(round(float(m["height"]) / 3.6)))
        added.append({"id": MS_ID_BASE + idx, "name": "", "display": "", "kind": "yes", "levels": lv, "height": r2(lv * 3.6),
                      "style": style, "region": m["region"], "area": r2(a), "source": "msft",
                      "outer": [[r2(x), r2(z)] for x, z in simplify(poly, 0.3)], "inner": []})
    stats["added"] = len(added)
    return added, stats


# ---------------------------------------------------------------------------------------------------------------------
# Real-streets pass (wave "phố thật", step 0). Sources: R = .claude/research/real-streets-2026-11-19.md, SV =
# .claude/research/street-view-notes-2026-11-19.md (SV wins; SV13 is the route pass). Contract in the plan.
# ---------------------------------------------------------------------------------------------------------------------
STOREY_TOWER = 3.2
CINE_CLEAR = 45.0                 # metres kept clear of every baked cinematic stage (spec 2.7)
KERB_W = 0.3                      # MapBuilder.KERB_W
BUILDING_CLEAR = 0.5              # a widened carriageway plus kerb stays this far from every OSM footprint
CINE_BAKE = os.path.join(ROOT, "scripts", "cine", "CineStageBake.gd")
OASIS_AREA = 1237984593
OPUS_AREA = 1115566352
MALL_ID = 1115566351
FTOWN3_ID = 819758680
GINZA_ID = 1502828961
EAGLE_WATER = 1503809268
LAWN_PARK = 1114728515
OASIS_POOL = 1237946034
OFFICE_ID = 9100000001
BIG_BEDS = (1114716615, 1507677952, 1507677953)
SMALL_BEDS = (1114716622,) + tuple(range(1507677941, 1507677952))
DISPLAY_BY_ID = {   # OSM id beats name: two buildings are called "Tower C"
    1223402501: "Lumière Boulevard - Tower B", 1223402502: "Masteri Centre Point - Tower C",
    1224010370: "Lumière Boulevard - Tower C", 1308941543: "Lumière Boulevard - Tower E",
}
WATER_DISPLAY = {EAGLE_WATER: "Hồ Đại Bàng"}
MASTERI_IDS = (1223137339, 1308941553, 1308941542, 1243138600, 1223402502)
LUMIERE_IDS = (1308941544, 1223402501, 1224010370, 1223353340, 1308941543)
PODIUM = {"beverly": 2, "oasis": 2, "solari": 2, "glory": 2, "rainbow": 2, "origami": 2, "masteri": 2, "office": 2,
          "lumiere": 1, "mall": 0, "ginza": 0, "opus": 0}
CROWN = {"origami": "step3", "glory": "gold_band", "lumiere": "led", "opus": "site"}


def _subdivision(name):
    """'S3.05', 'Tòa S8.03', 'Tòa nhà S3.03 phân khu ...' -> 3 / 8 / 3; None otherwise."""
    import re
    m = re.search(r"\bS(\d+)\.(\d+)", name)
    return int(m.group(1)) if m else None


def real_levels(b):
    """Storeys of the real-streets pass (brief step 0 item 2). OSM tags win; heights stay levels x 3.2 m for towers."""
    name, bid = b["name"], b["id"]
    if bid == MALL_ID:
        return 5, 28.0                                           # SV4: 4-5 storeys, 25-30 m
    if bid == FTOWN3_ID:
        return 7, 28.0                                           # R: 7 floors + basement, office
    if bid == GINZA_ID:
        return 4, 16.0                                           # SV2.3: 4-storey block, 15-16 m to the cornice
    if name.startswith("Tòa OS"):
        return 33, 33 * STOREY_TOWER                             # R: 32 to 34 storeys
    sub = _subdivision(name)
    if sub is not None and b["kind"] == "apartments" and not b.get("_tagged"):
        if 1 <= sub <= 5:
            lv = 35 if "S2.05" in name else 30                   # SV2.1 (gate-side tower about 30), R (S2.05 35)
        else:
            lv = 22 + bid % 5                                    # SV2.2 "22-28", R "20/26": 22 to 26 by id
        return lv, lv * STOREY_TOWER
    return None


def skin_of(b, oasis_poly):
    name, bid = b["name"], b["id"]
    if bid == MALL_ID:
        return "mall"
    if bid == GINZA_ID:
        return "ginza"
    if bid in (FTOWN3_ID, OFFICE_ID):
        return "office"
    if b["kind"] != "apartments":
        return None
    if name.upper().startswith("TÒA BE"):
        return "beverly"
    if name.startswith("Tòa OS"):
        return "opus"
    if name.startswith("GH"):
        return "glory"
    if name.startswith("BS"):
        c = centroid([tuple(p) for p in b["outer"]])
        return "oasis" if point_in_poly(c, oasis_poly) else "solari"
    if bid in MASTERI_IDS or name.startswith("Masteri"):
        return "masteri"
    if bid in LUMIERE_IDS or name.startswith("Lumière"):
        return "lumiere"
    sub = _subdivision(name)
    if sub is not None:
        return "rainbow" if sub <= 5 else "origami"
    return None


def office_tower():
    """The synthetic 45-storey office tower (brief "Defaults" 1): a 40 x 32 m rectangle centred at (3560, 620)."""
    cx, cz, hw, hd = 3560.0, 620.0, 20.0, 16.0
    ring = [[cx - hw, cz - hd], [cx + hw, cz - hd], [cx + hw, cz + hd], [cx - hw, cz + hd], [cx - hw, cz - hd]]
    return {"id": OFFICE_ID, "source": "synthetic", "name": "Tòa văn phòng 45 tầng", "display": "Tòa văn phòng 45 tầng",
            "kind": "office", "levels": 45, "height": r2(45 * STOREY_TOWER), "style": "tower", "region": "vinhomes",
            "area": 1280.0, "outer": ring, "inner": [], "skyline": True}


def real_buildings(buildings, els):
    """Levels, skins, podium, crown and display names of the real-streets pass (brief step 0 items 2, 3, 4, 7)."""
    oasis_poly = rings_of(els[("way", OASIS_AREA)])[0]
    buildings.append(office_tower())
    for b in buildings:
        if b.get("source") == "msft":
            continue
        lv = real_levels(b)
        if lv:
            b["levels"], b["height"] = lv[0], r2(lv[1])
        if b["id"] == FTOWN3_ID:
            b["style"] = "tower"
        if b["id"] in DISPLAY_BY_ID:
            b["display"] = DISPLAY_BY_ID[b["id"]]
        sk = skin_of(b, oasis_poly)
        if sk:
            b["skin"] = sk
            b["podium"] = 0 if b["name"] == "Tòa BE6" else PODIUM[sk]   # BE6's podium, lobby and site are Wave 10's
            b["crown"] = CROWN.get(sk, "flat")
    restored = [b for b in buildings if b.get("skyline")]
    print("restored / skyline:", len(restored), ", ".join("%s (%d)" % (b["name"] or b["id"], b["levels"]) for b in restored))


def cine_points():
    """Every baked stage spot and its search centre (NightRoads.cine_clear_points), read from CineStageBake.gd."""
    import re
    out = []
    if not os.path.exists(CINE_BAKE):
        return out
    src = io.open(CINE_BAKE, encoding="utf-8").read()
    for m in re.finditer(r'": \[([^\]]*)\]', src):
        f = [x.strip() for x in m.group(1).split(",")]
        if len(f) >= 10:
            out.append((float(f[0]), float(f[2])))
            out.append((float(f[8]), float(f[9])))
    return out


def poly_dist(pts, poly):
    """Smallest distance between a polyline and a polygon outline (0 when a polyline vertex is inside)."""
    d = 1e18
    for p in pts:
        if point_in_poly(p, poly):
            return 0.0
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        for j in range(len(poly) - 1):
            c, e = poly[j], poly[j + 1]
            d = min(d, seg_dist(c, a, b), seg_dist(e, a, b), seg_dist(a, c, e), seg_dist(b, c, e))
    return d


def line_dist(pts, q):
    return min(seg_dist(q, pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def _heading(pts):
    a, b = pts[0], pts[-1]
    L = math.hypot(b[0] - a[0], b[1] - a[1]) or 1.0
    return ((b[0] - a[0]) / L, (b[1] - a[1]) / L)



VGP_TEN_M = ["Đường N2", "Đường Hoa Giấy", "Đường D9", "Đường V3", "Đường M1", "Masteri Centre Point"] + \
    ["Đường T%d" % n for n in (2, 3, 4, 5, 6, 8, 10, 12, 14, 16, 18)]
NX_NORTH = (1187210564, 1215959106, 292072052, 1215959105, 1427314732)
NX_SOUTH = (32899387, 1187210566)
D2A_TWO_WAY = (1278461375, 1414545027)
CV5_JUNCTION = 1501789372
VGP_D1 = 851355571


def _profile(r, ginza_poly):
    """The road table of the brief with the SV13 corrections; None = untouched. Keys: width, lanes, walk, walk_kind,
    verge, verge_gap, median, deck_h."""
    n, rid = r["name"], r["id"]
    if r["lanes"] <= 0:
        return None
    if n.startswith("Cầu cạn Đường vành đai 3"):
        return {"deck_h": 9.0}                                                            # SV9
    if n == "Đường D2A":
        if rid in D2A_TWO_WAY:
            return {"width": 9.0, "lanes": 2, "walk": 4.0, "walk_kind": "tiles", "verge": "palm"}   # SV6
        return {"width": 7.0, "lanes": 2, "walk": 4.0, "walk_kind": "tiles", "verge": "palm", "median": "planted"}
    if n in ("Đường Anh Đào", "Đường Anh Đào 3"):
        near = ginza_poly and poly_dist([tuple(p) for p in r["points"]], ginza_poly) <= 30.0
        return {"width": 14.0, "lanes": 4, "walk": 5.0, "walk_kind": "tiles2" if near else "tiles",
                "verge": "palm" if near else "broadleaf"}                                 # SV2.2, SV2.3, R S25
    if n == "Đường Anh Đào 2":
        return {"width": 10.0, "lanes": 2, "walk": 4.0, "walk_kind": "tiles", "verge": "broadleaf"}           # (S)
    if n == "Đường Anh Đào 5":
        return {"width": 8.5, "lanes": 2, "walk": 3.5, "walk_kind": "brick", "verge": "broadleaf", "verge_gap": 8.0}  # SV13.3
    if n == "Đường Hải Đăng":
        return {"width": 9.5, "lanes": 2, "walk": 4.0, "walk_kind": "tiles", "verge": "broadleaf"}           # SV1, SV13.1
    if n in ("Đường Cầu Vồng 2", "Đường Cầu Vồng 3", "Đường Cầu Vồng 5"):
        if rid == CV5_JUNCTION:
            return {"walk": 3.0, "walk_kind": "tiles"}
        p = {"width": 8.5, "lanes": 2, "walk": 3.0, "walk_kind": "tiles", "verge": "broadleaf"}             # SV2.1, SV13.4
        if n == "Đường Cầu Vồng 5":
            p["verge_gap"] = 7.5                                                          # SV13.4: the tree tunnel
        return p
    if n == "Đại lộ mua sắm Rodeo":
        return {"width": 11.0, "lanes": 2, "walk": 5.0, "walk_kind": "tiles2", "verge": "palm", "verge_gap": 8.0}  # SV3.1, R5.7
    if n == "Đường N2":
        return {"width": 14.0, "lanes": 4, "walk": 4.0, "walk_kind": "tiles", "verge": "broadleaf"}          # SV13.2, SV13.11
    if n in VGP_TEN_M or rid == VGP_D1:
        m = n == "Masteri Centre Point"
        return {"width": 10.0, "lanes": 2, "walk": 4.0, "walk_kind": "tiles2" if m else "tiles", "verge": "palm" if m else "broadleaf"}
    if rid in NX_NORTH:
        return {"walk": 3.0, "walk_kind": "forecourt", "verge": "none"}                  # SV7.1, SV13.5
    if rid in NX_SOUTH:
        return {"width": 7.0, "lanes": 2, "walk": 3.0, "walk_kind": "forecourt", "median": "barrier"}       # SV7.1
    if n == "Cầu Rạch Hầm" or n == "Phước Thiện":
        return {"walk": 3.0, "walk_kind": "tiles"}
    if n == "Nguyễn Văn Tăng":
        return {"walk": 3.0, "walk_kind": "brick"}                                        # SV13.6 (tiled since 2019)
    if n == "Đường D2B":
        return {"walk": 3.5, "walk_kind": "brick"}                                        # SV13.9
    if n == "Đường D1" and r["region"] == "campus" and r["class"] == "primary" and r["oneway"]:
        return {"median": "wide"}                                                         # SV8
    return None


def _pair_oneways(roads, ids, max_sep=40.0):
    """Pairs each one-way way of `ids` with the nearest antiparallel one-way way of the same name (a dual carriageway)."""
    by_id = {r["id"]: r for r in roads}
    out = {}
    for rid in ids:
        r = by_id[rid]
        h = _heading(r["points"])
        m = centroid([tuple(p) for p in r["points"]])
        best = None
        for o in roads:
            if o["id"] == rid or o["name"] != r["name"] or not o["oneway"] or o["id"] not in ids:
                continue
            ho = _heading(o["points"])
            if h[0] * ho[0] + h[1] * ho[1] > -0.7:
                continue
            d = line_dist([tuple(p) for p in o["points"]], m)
            if d <= max_sep and (best is None or d < best[0]):
                best = (d, o["id"])
        if best:
            out[rid] = best
    return out


def road_profiles(roads, buildings):
    """Real widths, aprons, verges and medians (brief step 0 item 5 + SV13). Runs after the Microsoft merge, so the
    merge's carriageway test is unchanged. Guards: a widened carriageway plus kerb stays BUILDING_CLEAR m from every
    OSM footprint (clamped and printed), and no widened road comes within CINE_CLEAR m of a baked cinematic stage."""
    ginza = next((b for b in buildings if b["id"] == GINZA_ID), None)
    ginza_poly = [tuple(p) for p in ginza["outer"]] if ginza else None
    cine = cine_points()
    osm = [(b, [tuple(p) for p in b["outer"]], bbox_of([tuple(p) for p in b["outer"]])) for b in buildings if b.get("source") != "msft"]
    stats = {"profiled": 0, "widened": 0, "clamped": [], "cine_kept": [], "pairs": 0}
    median_ids = {}
    for r in roads:
        p = _profile(r, ginza_poly)
        if not p:
            continue
        stats["profiled"] += 1
        pts = [tuple(q) for q in r["points"]]
        w = p.pop("width", None)
        lanes = p.pop("lanes", None)
        guarded = (w is not None and abs(w - r["width"]) > 1e-6 and bool(cine) and
                   min(line_dist(pts, c) for c in cine) - max(w, r["width"]) * 0.5 < CINE_CLEAR)
        if guarded:
            stats["cine_kept"].append(r["id"])              # the cinematic guard comes first, for narrower ways too
        elif w is not None and abs(w - r["width"]) > 1e-6 and w < r["width"]:
            r["width"] = w                                  # narrower (Nguyễn Xiển south): no footprint can collide
            r["real_width"] = True
            stats["widened"] += 1
            if lanes is not None:
                r["lanes"] = lanes
        elif w is not None and abs(w - r["width"]) > 1e-6:
            bb = bbox_of(pts)
            reach = w * 0.5 + KERB_W + BUILDING_CLEAR
            clear = 1e18
            for b, poly, pb in osm:
                if pb[2] < bb[0] - reach or pb[0] > bb[2] + reach or pb[3] < bb[1] - reach or pb[1] > bb[3] + reach:
                    continue
                clear = min(clear, poly_dist(pts, poly))
            if clear < reach:
                w2 = math.floor((clear - KERB_W - BUILDING_CLEAR) * 2.0 * 10.0) / 10.0
                stats["clamped"].append((r["id"], r["name"], w, w2))
                w = max(w2, r["width"])
            if abs(w - r["width"]) > 1e-6:
                r["width"] = w
                r["real_width"] = True
                stats["widened"] += 1
                if lanes is not None:
                    r["lanes"] = lanes
        r.update(p)
        if "median" in p:
            median_ids[r["id"]] = p["median"]
    by_id = {r["id"]: r for r in roads}
    # a one-lane slip way is not a carriageway of the divided road: no median, never a partner (review S3)
    for rid in [i for i in median_ids if by_id[i]["lanes"] < 2]:
        by_id[rid].pop("median", None)
        del median_ids[rid]
    near = _pair_oneways(roads, [i for i, k in median_ids.items()])
    # `pair` only when the nearest antiparallel carriageway is mutual (both point at each other). planted / barrier
    # need a mutual partner or lose the median; a `wide` (D1 lawn) carriageway keeps its median one-sided when the
    # other side is split differently: roads builds it from the nearest antiparallel way of the same name
    pairs = {rid: v for rid, v in near.items() if near.get(v[1], (0, None))[1] == rid}
    for rid, (sep, other) in pairs.items():
        by_id[rid]["pair"] = other
        stats["pairs"] += 1
    for rid, kind in median_ids.items():
        if rid not in pairs and (kind != "wide" or rid not in near):
            by_id[rid].pop("median", None)            # no partner: a single carriageway has no median
    stats["medians_opened"] = _open_medians(roads, pairs)
    # NX south: only the east carriageway carries the shade trees (SV7.1); verge none on the west one
    east = max(NX_SOUTH, key=lambda i: centroid([tuple(p) for p in by_id[i]["points"]])[0])
    for i in NX_SOUTH:
        by_id[i]["verge"] = "shade" if i == east else "none"
    for c in stats["clamped"]:
        print("  road clamped to clear the footprints: %d %s %.1f -> %.1f m" % c)
    if stats["cine_kept"]:
        print("  roads kept at their width (within %.0f m of a cinematic stage): %s" % (CINE_CLEAR, stats["cine_kept"]))
    return stats


MEDIAN_W = {"planted": 1.5, "barrier": 0.4}   # SV6 (1.5 m planted strip), SV7.1 (0.4 m concrete barrier)
MEDIAN_TAPER_M = 15.0
JUNCTION_M = 0.5        # another road's vertex within this of a carriageway is a junction there (it never moves)
MEDIAN_STEP_M = 20.0


def _resample(pts, step):
    """The polyline with extra vertices every `step` m and at MEDIAN_TAPER_M from both ends (shape unchanged)."""
    total = _len(pts)
    marks = sorted(set([0.0, total] + [min(MEDIAN_TAPER_M, total * 0.5), max(total - MEDIAN_TAPER_M, total * 0.5)] +
                       [k * step for k in range(1, int(total / step) + 1) if k * step < total]))
    acc, out = 0.0, []
    for i in range(len(pts) - 1):
        L = math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
        out.append(pts[i])
        for m in marks:
            if acc + 0.05 < m < acc + L - 0.05:
                t = (m - acc) / L
                out.append((pts[i][0] + (pts[i + 1][0] - pts[i][0]) * t, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * t))
        acc += L
    out.append(pts[-1])
    return out


def _open_medians(roads, pairs):
    """OSM draws the D2A and Nguyễn Xiển south carriageways about 7.3 m apart, so two 7 m carriageways would touch and
    leave no room for the median. Each carriageway of a planted / barrier pair moves outward, away from its partner, by
    half of what is missing (the gap between the inner kerbs = MEDIAN_W of its kind), tapering to zero over
    MEDIAN_TAPER_M at both ends and around every vertex another road shares (a side road joining mid-way, review
    rs-data S2): the junction nodes do not move, so the road graph keeps its links. Returns {id: largest shift in
    metres}."""
    by_id = {r["id"]: r for r in roads}
    orig = {rid: [tuple(p) for p in by_id[rid]["points"]] for rid in pairs}
    # every vertex of every road, before any shift: where another road's vertex lies on a carriageway (at one of its
    # vertices or mid-segment, as Đường T6 and the service way 1503296520 on D2A) the carriageway gets a fixed vertex
    grid = {}
    for o in roads:
        for x, z in o["points"]:
            grid.setdefault((int(x // 4.0), int(z // 4.0)), []).append((o["id"], x, z))

    def with_joins(rid, line):
        """The polyline with a vertex at every point where another road joins it, and the set of those points."""
        joins = set()
        out = [line[0]]
        for i in range(len(line) - 1):
            a, b = line[i], line[i + 1]
            L2 = (b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2
            hits = []
            for gx in range(int(min(a[0], b[0]) // 4.0) - 1, int(max(a[0], b[0]) // 4.0) + 2):
                for gz in range(int(min(a[1], b[1]) // 4.0) - 1, int(max(a[1], b[1]) // 4.0) + 2):
                    for oid, x, z in grid.get((gx, gz), ()):
                        if oid == rid or seg_dist((x, z), a, b) > JUNCTION_M:
                            continue
                        t = 0.0 if L2 == 0 else max(0.0, min(1.0, ((x - a[0]) * (b[0] - a[0]) + (z - a[1]) * (b[1] - a[1])) / L2))
                        hits.append(t)
            for t in sorted(set(round(h, 6) for h in hits)):
                q = a if t <= 1e-6 else (b if t >= 1 - 1e-6 else (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
                joins.add(q)
                if q != a and q != b and q != out[-1]:
                    out.append(q)
            out.append(b)
        return out, joins

    moved = {}
    for rid, (_, other) in pairs.items():
        r, o = by_id[rid], by_id[other]
        kind = r.get("median")
        if kind not in MEDIAN_W:
            continue
        need = (r["width"] + o["width"]) * 0.5 + MEDIAN_W[kind] + 2.0 * KERB_W
        line, joins = with_joins(rid, orig[rid])
        pts = _resample(line, MEDIAN_STEP_M)
        partner = orig[other]
        total = _len(pts)
        cum = [0.0]
        for i in range(1, len(pts)):
            cum.append(cum[-1] + math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]))
        # the ends and every join (the resampled line keeps the vertices of `line`) stay put
        anchors = [0.0, total] + [cum[i] for i, p in enumerate(pts) if p in joins]
        out, big = [], 0.0
        for i, p in enumerate(pts):
            acc = cum[i]
            q = _closest_on_poly(partner, p)
            d = math.hypot(p[0] - q[0], p[1] - q[1])
            taper = min(1.0, min(abs(acc - a) for a in anchors) / MEDIAN_TAPER_M)
            if d < 0.5 or d >= need or taper <= 0.0:
                out.append(p)
                continue
            sh = (need - d) * 0.5 * taper
            out.append((p[0] + (p[0] - q[0]) / d * sh, p[1] + (p[1] - q[1]) / d * sh))
            big = max(big, sh)
        r["points"] = [[r2(x), r2(z)] for x, z in out]
        r["median_w"] = MEDIAN_W[kind]
        moved[rid] = r2(big)
    return moved


# --- landmarks of the real-streets pass ---------------------------------------------------------------------------

def _along(pts, dist):
    """Point and unit heading at `dist` metres along a polyline."""
    acc = 0.0
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        if acc + L >= dist and L > 0:
            t = (dist - acc) / L
            return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
        acc += L
    a, b = pts[-2], pts[-1]
    L = math.hypot(b[0] - a[0], b[1] - a[1]) or 1.0
    return b, ((b[0] - a[0]) / L, (b[1] - a[1]) / L)


def _yaw_deg(d):
    """Yaw (degrees about +Y) that turns a node's -Z onto the map direction d = (dx, dz) (as spawn.yaw_deg)."""
    return r2(math.degrees(math.atan2(-d[0], -d[1])))


def _closest_on_poly(poly, q):
    best, bd = None, 1e18
    for i in range(len(poly) - 1):
        a, b = poly[i], poly[i + 1]
        dx, dz = b[0] - a[0], b[1] - a[1]
        L2 = dx * dx + dz * dz or 1e-9
        t = max(0.0, min(1.0, ((q[0] - a[0]) * dx + (q[1] - a[1]) * dz) / L2))
        p = (a[0] + dx * t, a[1] + dz * t)
        d = math.hypot(p[0] - q[0], p[1] - q[1])
        if d < bd:
            best, bd = p, d
    return best


def _area_centroid(poly):
    a = cx = cz = 0.0
    for i in range(len(poly) - 1):
        x0, z0 = poly[i]
        x1, z1 = poly[i + 1]
        c = x0 * z1 - x1 * z0
        a += c
        cx += (x0 + x1) * c
        cz += (z0 + z1) * c
    if abs(a) < 1e-9:
        return centroid(poly)
    return (cx / (3.0 * a), cz / (3.0 * a))


def _free_spot(q, blds, step=4.0, rmax=60.0):
    """q, or the nearest point on growing rings that lies outside every footprint."""
    def free(p):
        return not any(bb[0] - 1 <= p[0] <= bb[2] + 1 and bb[1] - 1 <= p[1] <= bb[3] + 1 and point_in_poly(p, poly) for poly, bb in blds)
    if free(q):
        return q
    r = step
    while r <= rmax:
        for k in range(16):
            a = k * math.pi / 8.0
            p = (q[0] + math.cos(a) * r, q[1] + math.sin(a) * r)
            if free(p):
                return p
        r += step
    return q


PLAZA_W = 40.0     # the brief's mall plaza width (m)


def _plaza_depth(mid, n, u, roads, buildings, own_id):
    """Free depth (m) in front of a building side: the least, over 5 points across PLAZA_W, of the distance out along
    n before a road's reach (half width + kerb + apron) or another footprint. Returns (depth, name of the named road
    that stops the middle ray, or None)."""
    near_r = [r for r in roads if r["lanes"] > 0 and line_dist([tuple(p) for p in r["points"]], mid) < 120.0]
    near_b = [[tuple(p) for p in b["outer"]] for b in buildings if b["id"] != own_id
              and min(math.hypot(p[0] - mid[0], p[1] - mid[1]) for p in b["outer"]) < 120.0]
    depth, stop = 1e9, None
    for s in (-0.5, -0.25, 0.0, 0.25, 0.5):
        o = (mid[0] + u[0] * s * PLAZA_W, mid[1] + u[1] * s * PLAZA_W)
        d, hit = 0.0, None
        while d < 80.0 and hit is None:
            d += 0.5
            q = (o[0] + n[0] * d, o[1] + n[1] * d)
            for r in near_r:
                if line_dist([tuple(p) for p in r["points"]], q) < r["width"] * 0.5 + KERB_W + float(r.get("walk", 3.0)):
                    hit = r["name"] or "-"
                    break
            if hit is None and any(point_in_poly(q, pb) for pb in near_b):
                hit = "-"
        depth = min(depth, d - 0.5)
        if s == 0.0:
            stop = hit if hit and hit != "-" else None
    return depth, stop


def real_landmarks(buildings, roads, water, areas, route):
    """Landmark points of the wave (brief step 0 item 6 and the SV13 route keys). Printed for the streams to check."""
    P = lambda v: [r2(v[0]), r2(v[1])]
    lm = {}
    by_id = {r["id"]: r for r in roads}
    bld = {b["id"]: b for b in buildings}
    area_by = {a["id"]: a for a in areas}
    wat = {w["id"]: w for w in water}
    for wid, disp in WATER_DISPLAY.items():
        if wid in wat:
            wat[wid]["display"] = disp
    blds = [([tuple(p) for p in b["outer"]], bbox_of([tuple(p) for p in b["outer"]])) for b in buildings]
    # the gate: on the Cầu Vồng 5 centreline 25 m east of the Nguyễn Xiển junction, yaw along the road into VGP
    cv5 = [tuple(p) for p in by_id[1034992776]["points"]]
    if math.hypot(cv5[0][0] - 2154.3, cv5[0][1] - 263.1) > 5.0:
        cv5.reverse()
    g, gd = _along(cv5, 47.0)  # rs-landmarks B2: 47 m (was 25, its north pylon stood in footprint 9000002303)
    lm["vgp_gate"] = P(g) + [_yaw_deg(gd)]
    # Golden Eagle: the wing meeting point of the eagle water (the mean of its outline vertices: the wings and the tail
    # pull the area centroid toward the north-west; the vertex mean sits where they meet, inside the water)
    eagle = [tuple(p) for p in wat[EAGLE_WATER]["outer"]]
    ec = centroid(eagle[:-1])
    if not point_in_poly(ec, eagle):
        ec = _area_centroid(eagle)
    lm["golden_eagle"] = P(ec)
    lm["light_park"] = [3753.0, 97.0]                                   # SV5.2 place pin
    # the 15 beds of the super trees: [x, z, radius, height]
    from_osm = {}
    for a in areas:
        if a["id"] in BIG_BEDS or a["id"] in SMALL_BEDS:
            from_osm[a["id"]] = a
    beds = []
    for i, bid in enumerate(BIG_BEDS + SMALL_BEDS):
        a = from_osm.get(bid)
        if a is None:
            continue
        poly = [tuple(p) for p in a["outer"]]
        c = _area_centroid(poly)
        h = 17.0 if bid in BIG_BEDS else (13.0 if sorted(SMALL_BEDS).index(bid) % 2 == 0 else 9.0)
        beds.append(P(c) + [r2(math.sqrt(area(poly) / math.pi)), h])
    lm["light_trees"] = beds
    lawn = [tuple(p) for p in area_by[LAWN_PARK]["outer"]]
    lc = _area_centroid(lawn)
    lm["central_lawn"] = P(lc) + [r2(math.sqrt(area(lawn) / math.pi))]
    # the mall entrance (review S5): the mall side that faces a named street and leaves the deepest plaza (the brief's
    # 40 x 25 m) before that street's apron. That is the D2A side (about 24 m free); the Hải Đăng side (SV4, the canopy
    # seen from the south) has about 9 m. mall_entrance = [x, z, yaw outward] at the side's middle; mall_plaza =
    # [x, z, yaw, width, depth]: the free rectangle in front of it (x, z = the middle of its mall-side edge).
    mall = [tuple(p) for p in bld[MALL_ID]["outer"]]
    mc = _area_centroid(mall)
    best = None
    for i in range(len(mall) - 1):
        a, b = mall[i], mall[i + 1]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        if L < PLAZA_W:
            continue
        u = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
        n = (-u[1], u[0])
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        if (mid[0] - mc[0]) * n[0] + (mid[1] - mc[1]) * n[1] < 0:
            n = (-n[0], -n[1])
        depth, stop = _plaza_depth(mid, n, u, roads, buildings, MALL_ID)
        if stop and (best is None or depth > best[0]):
            best = (depth, mid, n)
    lm["mall_entrance"] = P(best[1]) + [_yaw_deg(best[2])]
    lm["mall_plaza"] = P(best[1]) + [_yaw_deg(best[2]), PLAZA_W, r2(math.floor(best[0]))]
    lm["night_market"] = [3850.0, 180.0, 3910.0, 310.0]                 # R1.5
    lm["vinbus_depot"] = [3583.0, -510.0, 3649.0, -430.0]               # SV3.1, R5.9
    lm["oasis_pool"] = P(_area_centroid([tuple(p) for p in area_by[OASIS_POOL]["outer"]]))
    oasis = [tuple(p) for p in area_by[OASIS_AREA]["outer"]]
    lm["oasis_sign"] = P(_closest_on_poly(oasis, (3588.0, -508.0)))
    lm["ginza_block"] = GINZA_ID
    lm["opus_site"] = [P(p) for p in area_by[OPUS_AREA]["outer"]]
    # the beach: the longest run (up to 400 m) of lake edge within 300 m of the Light Park on the side facing it
    lp = lm["light_park"]
    best_run = []
    for w in water:
        if w["kind"] != "area" or w["region"] != "vinhomes":
            continue
        poly = [tuple(p) for p in w["outer"]]
        if area(poly) < 20000.0:
            continue
        wc = _area_centroid(poly)
        ok = []
        for i in range(len(poly) - 1):
            a, b = poly[i], poly[i + 1]
            mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            L = math.hypot(b[0] - a[0], b[1] - a[1]) or 1e-9
            n = (-(b[1] - a[1]) / L, (b[0] - a[0]) / L)            # one normal; flip it out of the water
            probe = (mid[0] + n[0] * 0.5, mid[1] + n[1] * 0.5)
            if point_in_poly(probe, poly):
                n = (-n[0], -n[1])
            to = (lp[0] - mid[0], lp[1] - mid[1])
            ok.append(math.hypot(*to) <= 300.0 and n[0] * to[0] + n[1] * to[1] > 0.0)
        m = len(ok)
        if all(ok) or not any(ok):
            continue
        start = next(i for i in range(m) if not ok[i])           # walk the ring from a failing edge
        run = []
        for k in range(1, m + 1):
            i = (start + k) % m
            if ok[i]:
                run.append(i)
            else:
                if len(run) > 0:
                    pts = [poly[run[0]]] + [poly[j + 1] for j in run]
                    if _len(pts) > _len(best_run):
                        best_run = pts
                run = []
    if best_run:
        best_run = _trim(best_run, 400.0, lp)
        lm["beach_line"] = [P(p) for p in best_run]
        print("  beach_line candidate: %d points, %.0f m, from %s to %s" % (len(best_run), _len(best_run), P(best_run[0]), P(best_run[-1])))
    # the footbridge: a straight water crossing of 70 to 110 m within 250 m of the Light Park, if one exists
    fb = _footbridge(water, lp)
    if fb:
        lm["footbridge"] = [P(fb[0]), P(fb[1])]
        print("  footbridge candidate: %s -> %s (%.0f m)" % (P(fb[0]), P(fb[1]), math.hypot(fb[1][0] - fb[0][0], fb[1][1] - fb[0][1])))
    else:
        print("  footbridge: no straight crossing of 70-110 m within 250 m of the Light Park")
    # --- SV13: the route keys ---
    lm["mini_roundabouts"] = [_mini_roundabout(roads, q) for q in ((3481.0, -169.0), (3334.0, -236.0), (3209.0, -289.0), (2938.0, -38.0))]
    # (S) the pinwheel-disc arch over a side road on the east (mall) side of the two-way D2A piece (SV13.2). OSM maps
    # no side road there, so the arch stands at the piece's midpoint, set back from the kerb toward the mall, spanning a
    # drive that runs straight out from D2A; yaw: -Z along that drive, away from D2A.
    d2a_r = by_id[1278461375]
    d2a = [tuple(p) for p in d2a_r["points"]]
    am, ah = _along(d2a, _len(d2a) * 0.5)
    an = (-ah[1], ah[0])
    if an[0] * (mc[0] - am[0]) + an[1] * (mc[1] - am[1]) < 0:
        an = (-an[0], -an[1])
    back = d2a_r["width"] * 0.5 + float(d2a_r.get("walk", 3.0)) + 4.0
    lm["d2a_arch"] = P((am[0] + an[0] * back, am[1] + an[1] * back)) + [_yaw_deg(an)]
    # (S) the "Glory Heights" rock-wall sign: the N2 north kerb point nearest the nearest Glory Heights tower
    n2 = [tuple(p) for p in by_id[853086641]["points"]]
    gh = min((b for b in buildings if b["name"].startswith("GH")), key=lambda b: poly_dist(n2, [tuple(p) for p in b["outer"]]))
    gpoly = [tuple(p) for p in gh["outer"]]
    gp = min(gpoly, key=lambda v: line_dist(n2, v))          # the tower corner nearest N2
    rp = _closest_on_poly(n2, gp)
    to_b = (gp[0] - rp[0], gp[1] - rp[1])
    L = math.hypot(*to_b) or 1.0
    off = by_id[853086641]["width"] * 0.5 + float(by_id[853086641].get("walk", 3.0)) + 1.5
    sg = (rp[0] + to_b[0] / L * off, rp[1] + to_b[1] / L * off)
    lm["glory_sign"] = P(sg) + [_yaw_deg((-to_b[0], -to_b[1]))]
    # the Nguyễn Xiển x Nguyễn Văn Tăng junction (signalised, SV13.5): centre, the light pole at the south-east corner,
    # the nearest building of each quadrant (the corner shops: blue pharmacy, pink sign tower, pawn, phone)
    jc = tuple(by_id[1215959105]["points"][-1]) if math.hypot(by_id[1215959105]["points"][-1][0] - 2034.0, by_id[1215959105]["points"][-1][1] + 155.0) < 3.0 else (2034.0, -155.0)
    corners = {}
    for b in buildings:
        poly = [tuple(p) for p in b["outer"]]
        c = centroid(poly)
        d = math.hypot(c[0] - jc[0], c[1] - jc[1])
        if d > 45.0:
            continue
        q = ("s" if c[1] > jc[1] else "n") + ("e" if c[0] > jc[0] else "w")
        if q not in corners or d < corners[q][0]:
            corners[q] = (d, b["id"])
    lm["nvt_junction"] = {"centre": P(jc), "lights": P(_free_spot((jc[0] + 9.0, jc[1] + 9.0), blds)),
                          "corners": {k: v[1] for k, v in sorted(corners.items())}}
    # (S) the lattice telecom mast behind the shops near (900, -300), 40 m off Nguyễn Văn Tăng on its north-east side
    nvt = [tuple(p) for p in by_id[32583376]["points"]]
    q = _closest_on_poly(nvt, (900.0, -300.0))
    si = min(range(len(nvt) - 1), key=lambda i: seg_dist(q, nvt[i], nvt[i + 1]))
    hd = _heading([nvt[si], nvt[si + 1]])
    nrm = (-hd[1], hd[0])
    if nrm[0] - nrm[1] < 0:                                   # point it to the north-east (+x, -z)
        nrm = (-nrm[0], -nrm[1])
    lm["telecom_mast"] = P(_free_spot((q[0] + nrm[0] * 40.0, q[1] + nrm[1] * 40.0), blds))
    # the D2B bridge over Rạch Gò Công (the bridge way of Đường D2B nearest the route)
    br = [r for r in roads if r["name"] == "Đường D2B" and r["bridge"]]
    if br:
        b0 = min(br, key=lambda r: min(line_dist(route, tuple(p)) for p in r["points"]))
        lm["d2b_bridge"] = P(b0["points"][0]) + P(b0["points"][-1])
    # (S) the D1 overhead sign gantry near the campus corner: on the route at 5380 m, facing the traffic
    gp2, gd2 = _along(route, 5380.0)
    lm["d1_gantry"] = P(gp2) + [_yaw_deg((-gd2[0], -gd2[1]))]
    for k in ("vgp_gate", "golden_eagle", "central_lawn", "mall_entrance", "mall_plaza", "oasis_pool", "oasis_sign", "mini_roundabouts",
              "d2a_arch", "glory_sign", "nvt_junction", "telecom_mast", "d2b_bridge", "d1_gantry"):
        print("  landmark %s = %s" % (k, lm.get(k)))
    return lm


def _len(pts):
    return sum(math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1]) for i in range(len(pts) - 1)) if len(pts) > 1 else 0.0


def _trim(pts, max_len, toward):
    """Cut a polyline to max_len metres, keeping the part around its point nearest `toward`."""
    if _len(pts) <= max_len:
        return pts
    q = _closest_on_poly(pts, toward)
    acc, at = 0.0, 0.0
    for i in range(len(pts) - 1):
        if seg_dist(q, pts[i], pts[i + 1]) < 1e-6:
            at = acc + math.hypot(q[0] - pts[i][0], q[1] - pts[i][1])
            break
        acc += math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
    total = _len(pts)
    s0 = max(0.0, min(total - max_len, at - max_len * 0.5))
    out = [_along(pts, s0)[0]]
    acc = 0.0
    for i in range(len(pts) - 1):
        acc += math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
        if s0 < acc < s0 + max_len:
            out.append(pts[i + 1])
    out.append(_along(pts, s0 + max_len)[0])
    return out


def _footbridge(water, lp):
    best = None
    for w in water:
        if w["kind"] != "area" or w["region"] != "vinhomes":
            continue
        poly = [tuple(p) for p in w["outer"]]
        n = len(poly) - 1
        per = [0.0]
        for i in range(n):
            per.append(per[-1] + math.hypot(poly[i + 1][0] - poly[i][0], poly[i + 1][1] - poly[i][1]))
        for i in range(n):
            a = poly[i]
            if math.hypot(a[0] - lp[0], a[1] - lp[1]) > 250.0:
                continue
            for j in range(i + 1, n):
                b = poly[j]
                L = math.hypot(b[0] - a[0], b[1] - a[1])
                if not (70.0 <= L <= 110.0) or math.hypot(b[0] - lp[0], b[1] - lp[1]) > 250.0:
                    continue
                along = min(per[j] - per[i], per[n] - (per[j] - per[i]))
                if along < 3.0 * L:                                # a chord along one shore, not a crossing
                    continue
                inside = all(point_in_poly((a[0] + (b[0] - a[0]) * t / 20.0, a[1] + (b[1] - a[1]) * t / 20.0), poly) for t in range(1, 20))
                if not inside:
                    continue
                mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
                d = math.hypot(mid[0] - lp[0], mid[1] - lp[1])
                if best is None or d < best[0]:
                    best = (d, a, b)
    return (best[1], best[2]) if best else None


def _mini_roundabout(roads, q):
    """[x, z, island radius] of the small planted roundabout the route loops round near q (SV13)."""
    near = [r for r in roads if r["lanes"] > 0 and r["oneway"] and not r["name"] and min(math.hypot(p[0] - q[0], p[1] - q[1]) for p in r["points"]) < 12.0]
    loops = [r for r in near if r["points"][0] == r["points"][-1]]
    use = loops if loops else [r for r in near if _len(r["points"]) < 20.0]
    pts = [tuple(p) for r in use for p in r["points"]]
    if not pts:
        return [r2(q[0]), r2(q[1]), 5.0]
    c = centroid(pts)
    rad = sum(math.hypot(p[0] - c[0], p[1] - c[1]) for p in pts) / len(pts)
    # the island: the loop's centreline radius minus half the ring road (OSM draws tight loops, centreline r about 5.7 m)
    return [r2(c[0]), r2(c[1]), r2(max(2.5, rad - 3.0))]


def main():
    out_path = OUT
    use_ms = True
    args = sys.argv[1:]
    if "--out" in args:
        out_path = args[args.index("--out") + 1]
    if "--no-ms" in args:
        use_ms = False
    els = {}
    for fn in ["fpt_campus_900m.json", "vinhomes_gp_1600m.json", "roads_bbox_fpt_vinhomes.json"]:
        for e in load(fn):
            els[(e["type"], e["id"])] = e
    route_raw = json.load(io.open(os.path.join(SRC, "route_be6_fptu.json"), encoding="utf-8"))
    route = [(x, -y) for x, y in route_raw["points"]]  # stored as (east, north) -> (x, z)
    be6 = els[("way", BE6_WAY)]
    be6_ring = rings_of(be6)[0]
    be6_c = centroid(be6_ring)

    def in_scope(pts):
        c = centroid(pts) if len(pts) > 1 else pts[0]
        if math.hypot(c[0], c[1]) <= CAMPUS_R:
            return "campus"
        if math.hypot(c[0] - be6_c[0], c[1] - be6_c[1]) <= VIN_R:
            return "vinhomes"
        # corridor: any vertex near the route
        step = max(1, len(pts) // 40)
        for p in pts[::step]:
            for i in range(len(route) - 1):
                if seg_dist(p, route[i], route[i + 1]) <= CORR_R:
                    return "corridor"
        return None

    roads, buildings, water, areas, pois = [], [], [], [], []
    vin_poly = rings_of(els[("way", VINHOMES_LANDUSE_WAY)])[0]
    for e in els.values():
        t = e.get("tags", {})
        if e["type"] == "node":
            if ("amenity" in t or "shop" in t or t.get("highway") == "bus_stop" or t.get("tourism")) and "name" in t:
                p = xy(e)
                reg = in_scope([p])
                if reg:
                    pois.append({"name": t["name"], "display": DISPLAY_NAME.get(t["name"], t["name"]), "kind": t.get("amenity") or t.get("shop") or t.get("highway") or t.get("tourism"), "x": r2(p[0]), "z": r2(p[1]), "region": reg})
            continue
        rings = rings_of(e)
        if not rings:
            continue
        if "highway" in t and e["type"] == "way":
            h = t["highway"]
            if h not in ROAD_CLASS:
                continue
            pts = rings[0]
            reg = in_scope(pts)
            if not reg:
                continue
            if reg == "corridor" and ROAD_CLASS[h][1] == 0:
                continue  # no footpaths in the corridor
            w, lanes = ROAD_CLASS[h]
            try:
                lanes = int(t.get("lanes", lanes))
            except ValueError:
                pass
            roads.append({"id": e["id"], "name": t.get("name", ""), "class": h, "width": w if h not in ("primary", "secondary", "trunk") else max(w, 3.5 * lanes), "lanes": lanes,
                          "oneway": t.get("oneway") in ("yes", "1", "true") or t.get("junction") == "roundabout", "roundabout": t.get("junction") == "roundabout",
                          "bridge": t.get("bridge") == "yes", "region": reg, "points": [[r2(x), r2(z)] for x, z in simplify(pts, 0.4)]})
        elif "building" in t:
            outer = rings[0]
            reg = in_scope(outer)
            skyline = False
            if not reg:
                # region rule of the real-streets pass: every apartment tower of the VGP compound is kept
                if t["building"] == "apartments" and point_in_poly(centroid(outer), vin_poly):
                    reg, skyline = "vinhomes", True
                else:
                    continue
            a = area(outer)
            lv = t.get("building:levels")
            tagged = bool(lv)
            try:
                lv = int(float(lv)) if lv else None
            except ValueError:
                lv = None
            name = t.get("name", "")
            kind = t["building"]
            if lv is None:
                if name.upper().startswith("TÒA BE"):
                    lv = 30
                elif kind == "apartments":
                    lv = 25
                elif a > 3000:
                    lv = 3
                elif a > 600:
                    lv = 2
                else:
                    lv = 2 if reg != "corridor" else 2
            style = "tower" if kind == "apartments" or lv >= 10 else ("mall" if a > 5000 else ("industrial" if kind in ("industrial", "warehouse") or (a > 1500 and lv <= 3) else "shophouse"))
            if name.upper().startswith("TÒA BE") or name.startswith("BS") or name.startswith("GH") or name.startswith("Tòa OS"):
                style = "beverly"
            buildings.append({"id": e["id"], "source": "osm", "name": name, "display": DISPLAY_NAME.get(name, name), "kind": kind, "levels": lv, "height": r2(lv * (3.2 if style in ("tower", "beverly") else 3.6)),
                              "style": style, "region": reg, "area": r2(a), "outer": [[r2(x), r2(z)] for x, z in simplify(outer, 0.3)],
                              "inner": [[[r2(x), r2(z)] for x, z in simplify(r, 0.3)] for r in rings[1:]]})
            buildings[-1]["_tagged"] = tagged
            if skyline:
                buildings[-1]["skyline"] = True
        elif t.get("natural") == "water" or t.get("water") or t.get("waterway") in ("river", "stream", "canal", "riverbank"):
            pts = rings[0]
            reg = in_scope(pts)
            if not reg:
                continue
            if t.get("waterway") in ("stream", "canal", "river") and (len(pts) < 3 or pts[0] != pts[-1]):
                water.append({"id": e["id"], "name": t.get("name", ""), "kind": "line", "width": 6.0 if t.get("waterway") != "river" else 25.0, "region": reg, "points": [[r2(x), r2(z)] for x, z in simplify(pts, 0.5)]})
            else:
                water.append({"id": e["id"], "name": t.get("name", ""), "kind": "area", "region": reg, "outer": [[r2(x), r2(z)] for x, z in simplify(pts, 0.5)]})
        elif t.get("leisure") or t.get("landuse") or t.get("amenity"):
            pts = rings[0]
            if len(pts) < 4:
                continue
            reg = in_scope(pts)
            if not reg:
                continue
            k = t.get("leisure") or t.get("landuse") or t.get("amenity")
            cat = "park" if k in ("park", "garden", "grass", "recreation_ground", "meadow", "village_green") else ("pitch" if k in ("pitch", "playground", "sports_centre", "golf_course") else ("parking" if k in ("parking", "motorcycle_parking") else ("water_park" if k == "water_park" else ("pool" if k == "swimming_pool" else ("campus" if k in ("university", "college", "school", "kindergarten") else "other")))))
            areas.append({"id": e["id"], "name": t.get("name", ""), "display": DISPLAY_NAME.get(t.get("name", ""), t.get("name", "")), "kind": cat, "tag": k, "region": reg, "area": r2(area(pts)), "outer": [[r2(x), r2(z)] for x, z in simplify(pts, 0.5)]})

    # landmarks used by the builders
    plot = rings_of(els[("way", CAMPUS_PLOT_WAY)])[0]
    ring = rings_of(els[("relation", CAMPUS_RING_REL)])
    hutech_plot = rings_of(els[("way", HUTECH_PLOT_WAY)])[0]
    hutech_bld = rings_of(els[("way", HUTECH_BLD_WAY)])[0]
    # BE6 lobby door: midpoint of the longest edge that faces the internal road (south-west side, towards the canal is north)
    best = None
    for i in range(len(be6_ring) - 1):
        a, b = be6_ring[i], be6_ring[i + 1]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        if best is None or L > best[0]:
            best = (L, mid, (b[0] - a[0], b[1] - a[1]))
    _, door_mid, edge = best
    # outward normal: away from centroid
    nx, nz = -edge[1], edge[0]
    if (door_mid[0] - be6_c[0]) * nx + (door_mid[1] - be6_c[1]) * nz < 0:
        nx, nz = -nx, -nz
    nl = math.hypot(nx, nz)
    nx, nz = nx / nl, nz / nl
    spawn = {"x": r2(door_mid[0] + nx * 6.0), "z": r2(door_mid[1] + nz * 6.0), "yaw_deg": r2(math.degrees(math.atan2(-nx, -nz))), "note": "6 m outside the BE6 lobby door, facing away from the tower"}

    ms_stats = {"skipped": "--no-ms"}
    if use_ms:
        added, ms_stats = merge_microsoft(buildings, roads, water, els, plot, hutech_plot)
        buildings.extend(added)
    real_buildings(buildings, els)
    profile_stats = road_profiles(roads, buildings)
    for b in buildings:
        b.pop("_tagged", None)
    lm_extra = real_landmarks(buildings, roads, water, areas, route)
    attribution = "Map data (c) OpenStreetMap contributors, ODbL 1.0 (https://www.openstreetmap.org/copyright). Derived 2026-10-21."
    if use_ms and ms_stats.get("added", 0) > 0:
        attribution += " " + MS_ATTRIBUTION
    out = {
        "attribution": attribution,
        "frame": {"origin_lat": LAT0, "origin_lon": LON0, "x": "metres east", "z": "metres south (Godot -Z = north)", "y": "up"},
        "scope": {"campus_radius": CAMPUS_R, "vinhomes_radius": VIN_R, "vinhomes_center": [r2(be6_c[0]), r2(be6_c[1])], "corridor_radius": CORR_R},
        "landmarks": {
            "campus_plot": [[r2(x), r2(z)] for x, z in plot],
            "campus_ring_outer": [[r2(x), r2(z)] for x, z in ring[0]],
            "campus_ring_inner": [[r2(x), r2(z)] for x, z in ring[1]] if len(ring) > 1 else [],
            "campus_main_gate": [16.1, 99.5], "campus_west_gate": [-109.0, -21.5],
            "campus_parking_center": [-5.7, -62.3], "campus_pitch_center": [64.2, 3.5],
            "hutech_plot": [[r2(x), r2(z)] for x, z in hutech_plot], "hutech_building": [[r2(x), r2(z)] for x, z in hutech_bld],
            "be6_outer": [[r2(x), r2(z)] for x, z in be6_ring], "be6_center": [r2(be6_c[0]), r2(be6_c[1])],
            "spawn": spawn,
            "d1_roundabout": [81.5, 214.9], "bus_stop_fpt": [-131.9, -29.4], "bus_stop_hutech": [-149.8, 0.1],
            **lm_extra,
        },
        "route_be6_to_fptu": {"length_m": r2(route_raw["length_m"]), "roads": route_raw["roads"], "points": [[r2(x), r2(z)] for x, z in simplify(route, 0.5)]},
        "roads": roads, "buildings": buildings, "water": water, "areas": areas, "pois": pois,
    }
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with io.open(out_path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
    from collections import Counter
    print("mapdata.json written to %s: %.2f MB" % (out_path, os.path.getsize(out_path) / 1e6))
    print("microsoft merge:", ms_stats)
    print("roads", len(roads), Counter(r["region"] for r in roads), Counter(r["class"] for r in roads).most_common(8))
    print("buildings", len(buildings), Counter(b["region"] for b in buildings), Counter(b["style"] for b in buildings))
    print("water", len(water), "areas", len(areas), Counter(a["kind"] for a in areas), "pois", len(pois))
    print("spawn", spawn)
    print("real streets: profiles", profile_stats)
    print("landmarks", sorted(lm_extra.keys()))


if __name__ == "__main__":
    main()
