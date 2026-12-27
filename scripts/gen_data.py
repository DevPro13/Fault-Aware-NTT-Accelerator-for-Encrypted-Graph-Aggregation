"""Golden model: builds sample inputs, encrypts them, and computes expected outputs.
It uses schoolbook polynomial multiplication, independent of the RTL's NTT."""
import json, os, random

Q, N, G = 998244353, 256, 3
D_IN, D_W = 2**10, 2**8          # fixed-point scales
rng = random.Random(2026)        # fixed seed for reproducibility, NOT secure

# 3 accounts, 4 transactions, 4 features (already normalised, illustrative values)
EDGES = [(0, 1), (2, 1), (1, 2), (0, 2)]          # (source, destination)
FEATURES = [[0.50,  1.20, -0.30, 0.80],
            [1.50,  0.25,  0.60, -1.00],
            [-0.75, 0.90,  1.10, 0.40],
            [0.20, -0.50,  0.70, 1.30]]
WEIGHTS = [0.75, -0.50, 1.25, 0.25]

def brv(i): return int(format(i, "08b")[::-1], 2)
psi = pow(G, (Q - 1) // (2 * N), Q)

def polymul(a, b):                               # mod X^N + 1
    out = [0] * N
    for i, x in enumerate(a):
        for j, y in enumerate(b):
            if i + j < N: out[i + j] = (out[i + j] + x * y) % Q
            else:         out[i + j - N] = (out[i + j - N] - x * y) % Q
    return out

def ntt_direct(a):                               # bit-reversed output order
    return [sum(a[j] * pow(psi, (2 * brv(k) + 1) * j, Q) for j in range(N)) % Q
            for k in range(N)]

def add(a, b): return [(x + y) % Q for x, y in zip(a, b)]
def sub(a, b): return [(x - y) % Q for x, y in zip(a, b)]

def save(name, values):
    with open(f"data/{name}", "w") as f:
        f.writelines(f"{v:08x}\n" for v in values)

os.makedirs("data", exist_ok=True)
sk = [rng.choice([-1, 0, 1]) % Q for _ in range(N)]

cts = []
for feat in FEATURES:                            # ct = (-a*s + e + m, a)
    m = [0] * N
    for i, x in enumerate(feat): m[i] = round(x * D_IN) % Q
    a = [rng.randrange(Q) for _ in range(N)]
    e = [rng.randint(-3, 3) % Q for _ in range(N)]
    cts.append((add(sub(e, polymul(a, sk)), m), a))

wpoly = [0] * N                                  # reversed, so coeff 3 = dot product
for i, w in enumerate(WEIGHTS): wpoly[len(WEIGHTS) - 1 - i] = round(w * D_W) % Q

nodes = []
for v in range(3):
    node = []
    for p in (0, 1):
        total = [0] * N
        for ct, (_, dst) in zip(cts, EDGES):
            if dst == v: total = add(total, ct[p])
        node.append(polymul(total, wpoly))
    nodes.append(node)

save("input_ct.hex",    [c for ct in cts for poly in ct for c in poly])
save("expected_ct.hex", [c for s, d in EDGES for p in (0, 1) for c in sub(nodes[d][p], nodes[s][p])])
save("weights_ntt.hex", ntt_direct(wpoly))
save("edge_src.hex",    [s for s, _ in EDGES])
save("edge_dst.hex",    [d for _, d in EDGES])
save("psi.hex",         [pow(psi, brv(i), Q) for i in range(N)])
save("ipsi.hex",        [pow(psi, -brv(i), Q) for i in range(N)])

r = [rng.randrange(1, Q) for _ in range(N)]
s = [sum(r[k] * pow(psi, (2 * brv(k) + 1) * j, Q) for k in range(N)) % Q for j in range(N)]
save("check_r.hex", r); save("check_s.hex", s)
save("secret_key.hex", sk)                       # client side only, never loaded into RTL

agg = [[sum(f[i] for f, (_, d) in zip(FEATURES, EDGES) if d == v) for i in range(4)] for v in range(3)]
y = [sum(a * w for a, w in zip(row, WEIGHTS)) for row in agg]
with open("data/sample_plaintext.json", "w") as f:
    json.dump({"edges_src_dst": EDGES, "features": FEATURES, "weights": WEIGHTS,
               "expected_node_values": y,
               "expected_edge_outputs": [y[d] - y[s] for s, d in EDGES]}, f, indent=2)
print("data written")
