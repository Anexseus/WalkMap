"""Zone crossings from ForeverDB's walk graph: where a walkable (not swimming) path goes from one zone into the next."""
import math, fdb
from collections import defaultdict
WATER, DEEP, ROAD, ONEWAY = 1, 32, 4, 2
def build(path, rm, MERGE=220, AHEAD=70):
    """Per pair of zones: road crossings if there are any; else other walkable ones; else (only a river
    between them) the one wading place most paths use. Never swimming."""
    cont, Z, N, E = fdb.routes(path)
    zone = [Z[n[2] - 1] if n[2] else 0 for n in N]
    adj = defaultdict(list)
    kind = {}
    for i, j, fl, dg in E:
        if fl & DEEP: continue
        k = 2 if fl & ROAD else (0 if fl & WATER else 1)
        adj[i].append(j); kind[(i, j)] = max(kind.get((i, j), -1), k)
        if not fl & ONEWAY: adj[j].append(i); kind[(j, i)] = max(kind.get((j, i), -1), k)
    # Nodes outside every zone (bridges, gates): a short run of them between two zones still counts.
    def far(start, came, z, limit):
        """Walk on from `start` inside zone z away from `came`, up to `limit` yards; returns the end point."""
        sx, sy = N[came][0], N[came][1]
        cur, best = start, start
        seen = {start}
        for _ in range(30):
            nxt = None; bd = math.hypot(N[cur][0] - sx, N[cur][1] - sy)
            for k in adj[cur]:
                if k in seen or zone[k] not in (z, 0): continue
                d = math.hypot(N[k][0] - sx, N[k][1] - sy)
                if d > bd: nxt, bd = k, d
            if nxt is None or bd > limit: break
            seen.add(nxt); cur = nxt
            if zone[cur] == z: best = cur
        return best
    raw = []
    def add(u, v, k):
        a, b = zone[u], zone[v]
        if not a or not b or a == b or a not in rm or b not in rm: return
        fwd = far(v, u, b, AHEAD); back = far(u, v, a, AHEAD)
        raw.append((a, b, u, v, back, fwd, k))
    for i in list(adj):
        for j in adj[i]:
            if zone[i] and zone[j] and zone[i] != zone[j]: add(i, j, kind[(i, j)])
            elif zone[i] and not zone[j]:
                # through no-zone nodes (at most 6 hops, 150 yd) to another zone
                frontier, seen = [(j, 0, kind[(i, j)])], {i, j}
                while frontier:
                    k, h, kk = frontier.pop()
                    if h > 6 or math.hypot(N[k][0] - N[i][0], N[k][1] - N[i][1]) > 150: continue
                    for m in adj[k]:
                        if m in seen: continue
                        seen.add(m)
                        km = min(kk, kind[(k, m)])
                        if zone[m] == 0: frontier.append((m, h + 1, km))
                        elif zone[m] != zone[i]: add(i, m, km)
    # cluster per ordered pair
    out = []
    for (a, b), items in group(raw).items():
        best = max(it[6] for it in items)
        items = [it for it in items if it[6] == best]
        clusters = []
        for it in items:
            u = it[2]
            for c in clusters:
                if math.hypot(N[c[0][2]][0] - N[u][0], N[c[0][2]][1] - N[u][1]) < MERGE:
                    c.append(it); break
            else: clusters.append([it])
        if best == 0: clusters = [max(clusters, key=len)]
        for c in clusters:
            # the one closest to the cluster's middle
            mx = sum(N[i[2]][0] for i in c) / len(c); my = sum(N[i[2]][1] for i in c) / len(c)
            it = min(c, key=lambda i: math.hypot(N[i[2]][0] - mx, N[i[2]][1] - my))
            ax, ay = fdb.to_map(rm[a], N[it[2]][0], N[it[2]][1])
            bx, by = fdb.to_map(rm[a], N[it[5]][0], N[it[5]][1])
            cx, cy = fdb.to_map(rm[a], N[it[4]][0], N[it[4]][1])
            dx, dy = (bx - cx) * rm[a]["w"], (by - cy) * rm[a]["h"]
            if dx == 0 and dy == 0: continue
            if not (0 < ax < 1 and 0 < ay < 1): continue
            out.append((a, round(ax * 100, 1), round(ay * 100, 1), b, round(math.atan2(-dy, dx), 2), len(c)))
    return cont, out
def group(raw):
    g = defaultdict(list)
    for r in raw: g[(r[0], r[1])].append(r)
    return g
