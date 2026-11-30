"""Read ForeverDB's data files (GPL-3.0 + attribution, see NOTICE). Used by build_*.py."""
import re, os
A64 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
D = {c: i for i, c in enumerate(A64)}
def n1(s, p): return D[s[p]]
def n2(s, p): return D[s[p]] * 64 + D[s[p + 1]]
def n3(s, p): return (D[s[p]] * 64 + D[s[p + 1]]) * 64 + D[s[p + 2]]

def header(path):
    return open(path, encoding="utf-8").readline().rstrip("\n")

def routes(path):
    s = open(path, encoding="utf-8").read()
    cont = int(re.search(r"cont = (\d+)", s).group(1))
    zones = [int(z) for z in re.search(r"zones = \{([^}]*)\}", s).group(1).split(",") if z.strip()]
    nodes = re.search(r"nodes = \[==\[(.*?)\]==\]", s, re.S).group(1)
    edges = re.search(r"edges = \[==\[(.*?)\]==\]", s, re.S).group(1)
    N = []
    for p in range(0, len(nodes) // 8 * 8, 8):
        N.append((n3(nodes, p) / 2 - 32768, n3(nodes, p + 3) / 2 - 32768, n1(nodes, p + 6), n1(nodes, p + 7)))
    E = []
    for p in range(0, len(edges) // 9 * 9, 9):
        E.append((n3(edges, p), n3(edges, p + 3), n1(edges, p + 6), n2(edges, p + 7)))
    return cont, zones, N, E

def route_maps(path):
    out = {}
    for m in re.finditer(r"ns\.routeMaps\[(\d+)\] = \{ c = (\d+), t = ([-\d.]+), l = ([-\d.]+), h = ([-\d.]+), w = ([-\d.]+) \}\s*-- (.*)", open(path, encoding="utf-8").read()):
        out[int(m.group(1))] = dict(c=int(m.group(2)), t=float(m.group(3)), l=float(m.group(4)),
                                    h=float(m.group(5)), w=float(m.group(6)), name=m.group(7).strip())
    return out

def to_map(rm, wx, wy):
    return (rm["l"] - wy) / rm["w"], (rm["t"] - wx) / rm["h"]
