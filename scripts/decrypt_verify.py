"""Decrypts the RTL output and compares it with the plaintext answer."""
import json
Q, N, SCALE, IDX = 998244353, 256, 2**18, 3

def load(n): return [int(x, 16) for x in open(f"data/{n}")]
sk, out = load("secret_key.hex"), load("rtl_output_ct.hex")
ref = json.load(open("data/sample_plaintext.json"))

lines, ok = ["edge,source,destination,decrypted,expected,error"], True
for e, ((s, d), exp) in enumerate(zip(ref["edges_src_dst"], ref["expected_edge_outputs"])):
    c0, c1 = out[2*e*N:(2*e+1)*N], out[(2*e+1)*N:(2*e+2)*N]
    v = c0[IDX]                                  # coefficient IDX of c0 + c1*s
    for i in range(N):
        v += c1[i] * sk[IDX - i] if i <= IDX else -c1[i] * sk[N + IDX - i]
    v %= Q
    if v > Q // 2: v -= Q
    got = v / SCALE
    ok &= abs(got - exp) < 0.01
    lines.append(f"{e},{s},{d},{got:.5f},{exp:.5f},{abs(got-exp):.2e}")
open("data/sample_output.csv", "w").write("\n".join(lines) + "\n")
print("\n".join(lines)); print("PASS" if ok else "FAIL")
raise SystemExit(0 if ok else 1)
