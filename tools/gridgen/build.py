# /// script
# requires-python = ">=3.12"
# ///

import json
import math
import random
from collections import deque
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SPEC = HERE / "spec.json"
MODS = ROOT / "content" / "grid_mods.json"
OUT = ROOT / "content" / "grid.json"
STAT_KEYS = {"max_hp", "max_sp", "attack", "magic", "defense", "resistance", "speed", "crit"}


def polar(radius: float, degrees: float) -> list[float]:
    angle = math.radians(degrees)
    return [round(radius * math.cos(angle), 3), round(radius * math.sin(angle), 3)]


def number(value: float) -> str:
    text = f"{value:.1f}".rstrip("0").rstrip(".")
    return text.replace(".", ",")


class Grid:
    def __init__(self, labels: dict):
        self.labels = labels
        self.nodes: dict[str, dict] = {}
        self.links: set[tuple[str, str]] = set()
        self.starts: dict[str, str] = {}

    def add(self, node_id: str, kind: str, pos: list[float], sector: str, effect: dict | None = None, name: str = "", **extra) -> str:
        effect = effect or {}
        node = {"id": node_id, "kind": kind, "sector": sector, "pos": pos, "name": name or self.describe(effect),
                "stats": dict(effect.get("stats", {})), "mods": dict(effect.get("mods", {}))}
        node.update(extra)
        self.nodes[node_id] = node
        return node_id

    def link(self, a: str, b: str) -> None:
        self.links.add((a, b) if a < b else (b, a))

    def describe(self, effect: dict) -> str:
        merged = {**effect.get("stats", {}), **effect.get("mods", {})}
        if not merged:
            return ""
        key, value = next(iter(merged.items()))
        label = self.labels[key]
        shown = value * label.get("scale", 1)
        pattern = label.get("format_one", label["format"]) if abs(shown) == 1 else label["format"]
        text = pattern.replace("%s", number(abs(shown) if not label.get("signed") else shown)).replace("%%", "%")
        return f"{label['name']} {text}".strip()

    def check_spacing(self, sizes: dict, spacing: float) -> None:
        items = list(self.nodes.values())
        clashes = []
        for i, a in enumerate(items):
            for b in items[i + 1:]:
                room = sizes[a["kind"]] + sizes[b["kind"]] + spacing
                gap = math.dist(a["pos"], b["pos"])
                if gap < room:
                    clashes.append(f"{a['id']} / {b['id']} : {gap:.2f} < {room:.2f}")
        if clashes:
            raise SystemExit("nœuds trop proches :\n" + "\n".join(clashes[:30]) + f"\n({len(clashes)} en tout)")

    def check(self) -> None:
        for key in {k for node in self.nodes.values() for k in list(node["stats"]) + list(node["mods"])}:
            if key not in self.labels:
                raise SystemExit(f"effet inconnu : {key}")
        for node in self.nodes.values():
            if set(node["stats"]) - STAT_KEYS:
                raise SystemExit(f"{node['id']} : stat inconnue")
        adjacency = self.adjacency()
        first = next(iter(self.starts.values()))
        seen = {first}
        queue = deque([first])
        while queue:
            for nxt in adjacency[queue.popleft()]:
                if nxt not in seen:
                    seen.add(nxt)
                    queue.append(nxt)
        if len(seen) != len(self.nodes):
            raise SystemExit(f"toile coupée : {len(self.nodes) - len(seen)} nœuds isolés")

    def adjacency(self) -> dict[str, list[str]]:
        adjacency: dict[str, list[str]] = {node_id: [] for node_id in self.nodes}
        for a, b in self.links:
            adjacency[a].append(b)
            adjacency[b].append(a)
        return adjacency

    def export(self, spec: dict) -> dict:
        sectors = spec["sectors"]
        adjacency = self.adjacency()
        nodes = []
        for node_id in sorted(self.nodes):
            node = dict(self.nodes[node_id])
            node["links"] = sorted(adjacency[node_id])
            node = {k: v for k, v in node.items() if v not in ({}, "", None)}
            nodes.append(node)
        shown = [{"id": sector["id"], "name": sector["name"], "color": sector["color"], "angle": sector["angle"]} for sector in sectors]
        return {"points_per_level": spec["points_per_level"], "sizes": spec["layout"]["sizes"], "mechanics": spec.get("mechanics", {}),
                "sectors": shown, "starts": dict(sorted(self.starts.items())), "nodes": nodes}


def radii_for(layout: dict) -> list[float]:
    radii = []
    radius = layout["lane_start"]
    while radius <= layout["lane_end"] + 1e-6:
        radii.append(radius)
        radius += layout["lane_step"]
    return radii


def pick(rng: random.Random, minors: list[dict]) -> dict:
    total = sum(entry.get("weight", 1) for entry in minors)
    roll = rng.uniform(0, total)
    for entry in minors:
        roll -= entry.get("weight", 1)
        if roll <= 0:
            return entry
    return minors[-1]


def build(spec: dict, labels: dict) -> Grid:
    grid = Grid(labels)
    layout = spec["layout"]
    sectors = sorted(spec["sectors"], key=lambda s: s["angle"])
    count = len(sectors)
    half = 180.0 / count
    inner: list[str] = []
    lanes: dict[str, list[list[str]]] = {}
    for sector in sectors:
        sid = sector["id"]
        rng = random.Random(sid)
        angle = sector["angle"]
        minors = sector["minors"]
        pair = []
        for side in (-1, 1):
            pair.append(grid.add(f"{sid}_inner_{side + 1}", "minor", polar(layout["inner_radius"], angle + side * half * 0.5), sid, pick(rng, minors)))
        inner.extend(pair)
        if sector.get("start"):
            start = grid.add(f"{sid}_start", "start", polar(layout["start_radius"], angle), sid, name=sector["name"], job=sector["start"])
            grid.starts[sector["start"]] = start
        else:
            start = grid.add(f"{sid}_gate", "minor", polar(layout["start_radius"], angle), sid, pick(rng, minors))
        for node in pair:
            grid.link(start, node)

        radii = radii_for(layout)
        skills = dict(zip(layout["skill_slots"], sector.get("skills", [])))
        sector_lanes = []
        lane_angles = []
        for lane, offset in enumerate((-layout["lane_spread"], 0.0, layout["lane_spread"])):
            ids = []
            angles = []
            for index, r in enumerate(radii):
                wave = 0.0 if lane == 1 else layout["lane_wave"] * math.sin(index * 0.55 + lane * 1.3)
                lane_angle = angle + offset + wave
                node_id = f"{sid}_l{lane}_{index:02d}"
                if lane == 1 and index in skills:
                    grid.add(node_id, "skill", polar(r, lane_angle), sid, skill=skills[index])
                else:
                    grid.add(node_id, "minor", polar(r, lane_angle), sid, pick(rng, minors))
                grid.link(ids[-1] if ids else start, node_id)
                ids.append(node_id)
                angles.append(lane_angle)
            sector_lanes.append(ids)
            lane_angles.append(angles)
        lanes[sid] = (sector_lanes, lane_angles)

        notables = list(sector["notables"])
        for number_, wheel in enumerate(layout["wheels"]):
            left, right = wheel["between"]
            index = wheel["lane"]
            r = radii[index]
            middle = (lane_angles[left][index] + lane_angles[right][index]) * 0.5
            center = polar(r + 0.3, middle)
            notable = notables.pop(0)
            hub = grid.add(f"{sid}_notable_w{number_}", "notable", center, sid, notable, name=notable["name"])
            ring = []
            for step in range(wheel["size"]):
                theta = step / wheel["size"] * math.tau
                at = [round(center[0] + wheel["radius"] * math.cos(theta), 3), round(center[1] + wheel["radius"] * math.sin(theta), 3)]
                ring.append(grid.add(f"{sid}_w{number_}_{step}", "minor", at, sid, pick(rng, minors)))
            for step in range(wheel["size"]):
                grid.link(ring[step], ring[(step + 1) % wheel["size"]])
            grid.link(hub, ring[0])
            grid.link(hub, ring[wheel["size"] // 2])

            def nearest(target: list[float]) -> str:
                return min(ring, key=lambda node_id: math.dist(grid.nodes[node_id]["pos"], target))

            for lane in (left, right):
                anchor = sector_lanes[lane][index]
                grid.link(anchor, nearest(grid.nodes[anchor]["pos"]))
        for number_, (slot, talent) in enumerate(zip(layout["talent_slots"], sector.get("talents", []))):
            left, right = slot["between"]
            index = slot["lane"]
            middle = (lane_angles[left][index] + lane_angles[right][index]) * 0.5
            talent_id = grid.add(f"{sid}_talent_{number_}", "talent", polar(radii[index], middle), sid, talent, name=talent["name"],
                                 icon=talent["icon"], text=talent.get("text", ""))
            for lane in (left, right):
                grid.link(sector_lanes[lane][index], talent_id)
        for lane in (0, 2):
            notable = notables.pop(0)
            tip = sector_lanes[lane][-1]
            at = polar(layout["lane_end"] + layout["keystone_gap"] * 0.6, lane_angles[lane][-1] + (lane - 1) * 3.0)
            grid.add(f"{sid}_notable_{lane}b", "notable", at, sid, notable, name=notable["name"])
            grid.link(tip, f"{sid}_notable_{lane}b")
        keystone = sector["keystone"]
        at = polar(layout["lane_end"] + layout["keystone_gap"], angle)
        grid.add(f"{sid}_keystone", "keystone", at, sid, keystone, name=keystone["name"], text=keystone.get("text", ""), icon=keystone.get("icon", ""))
        grid.link(sector_lanes[1][-1], f"{sid}_keystone")

    for i in range(len(inner)):
        grid.link(inner[i], inner[(i + 1) % len(inner)])
    for i, sector in enumerate(sectors):
        following = sectors[(i + 1) % count]
        rng = random.Random(sector["id"] + following["id"])
        own_lanes, own_angles = lanes[sector["id"]]
        next_lanes, next_angles = lanes[following["id"]]
        for index in layout["ring_lanes"]:
            r = radii_for(layout)[index]
            a0 = own_angles[2][index]
            a1 = next_angles[0][index] + (360.0 if following["angle"] < sector["angle"] else 0.0)
            steps = max(1, int(round(r * math.radians(a1 - a0) / layout["lane_step"])) - 1)
            previous = own_lanes[2][index]
            for step in range(steps):
                at = polar(r, a0 + (a1 - a0) * (step + 1) / (steps + 1))
                pool = sector["minors"] if step < steps / 2 else following["minors"]
                node_id = grid.add(f"{sector['id']}_ring_{index:02d}_{step}", "minor", at, sector["id"], pick(rng, pool))
                grid.link(previous, node_id)
                previous = node_id
            grid.link(previous, next_lanes[0][index])
    return grid


def main() -> None:
    spec = json.loads(SPEC.read_text())
    labels = json.loads(MODS.read_text())
    grid = build(spec, labels)
    grid.check()
    grid.check_spacing(spec["layout"]["sizes"], spec["layout"]["spacing"])
    OUT.write_text(json.dumps(grid.export(spec), ensure_ascii=False, indent="\t") + "\n")
    kinds: dict[str, int] = {}
    for node in grid.nodes.values():
        kinds[node["kind"]] = kinds.get(node["kind"], 0) + 1
    print(f"{len(grid.nodes)} nœuds, {len(grid.links)} liens, {kinds}")


if __name__ == "__main__":
    main()
