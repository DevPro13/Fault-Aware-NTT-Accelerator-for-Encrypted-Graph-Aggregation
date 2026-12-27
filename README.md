# Fault-Aware NTT Accelerator for Encrypted Graph Aggregation
<p>A SystemVerilog design that performs one graph aggregation step on encrypted transaction data, inspired by research on <b>Privacy-Preserving GNN Inference on Financial Transaction Graphs via Homomorphic Encryption (Bilgi et al., 2026), DOI:</b> https://doi.org/10.48550/arXiv.2610.18054. Design uses a configurable NTT core (1, 2 or 4 butterflies) for polynomial multiplication and a random linear check to detect faults in the forward NTT.</p>

# Hardware Block Diagram
```mermaid
flowchart TB
    IN["Encrypted transactions"] --> AGG["Add per account"]
    AGG --> MUL["NTT multiplier<br/>apply weights"]
    MUL --> SUB["Subtract<br/>receiver - sender"]
    SUB --> OUT["Encrypted output"]
    CHK["Fault checker"] -. monitors forward NTT .-> MUL
 
    classDef io fill:#dbeafe,stroke:#1d4ed8,color:#111827
    classDef logic fill:#ede9fe,stroke:#6d28d9,color:#111827
    classDef ntt fill:#ccfbf1,stroke:#0f766e,color:#111827
    classDef sec fill:#ffe4d6,stroke:#c2410c,color:#111827
 
    class IN,OUT io
    class AGG,SUB logic
    class MUL ntt
    class CHK sec
```

```mermaid
flowchart TB
    CT[("Ciphertext RAM<br/>ct_mem")] --> AGG["Modular adder<br/>aggregate incoming edges"]
    EDGE[("Edge table<br/>src_mem, dst_mem")] --> AGG
    AGG --> COEF
 
    subgraph NTT["NTT core (ntt_core.sv)"]
        COEF[("Coefficient memory")] <--> BF["Butterfly units x1/2/4"]
        ROM[("Twiddle ROMs")] --> BF
    end
 
    COEF --> PW["Pointwise multiplier<br/>u_pw"]
    W[("Weight RAM<br/>w_mem")] --> PW
    PW -- write back --> COEF
 
    COEF --> NODE[("Node RAM<br/>node_mem")]
    NODE --> SUB["Modular subtractor<br/>destination - source"]
    EDGE --> SUB
    SUB --> OUT[("Output RAM<br/>out_mem")]
 
    AGG -- NTT input --> CHK["Fault checker"]
    COEF -- NTT output --> CHK
    RS[("Check RAMs<br/>r_mem, s_mem")] --> CHK
    CHK --> ERR(["fault_error"])
 
    FSM["Controller FSM"]
    FSM -. read address .-> CT
    FSM -. accumulate .-> AGG
    FSM -. start, inverse .-> NTT
    NTT -. done .-> FSM
    FSM -. multiply, write back .-> PW
    FSM -. clear, valid, check .-> CHK
    FSM -. write .-> NODE
    FSM -. edge, address .-> SUB
    FSM -. write .-> OUT
 
    classDef mem fill:#dbeafe,stroke:#1d4ed8,color:#111827
    classDef logic fill:#ede9fe,stroke:#6d28d9,color:#111827
    classDef ntt fill:#ccfbf1,stroke:#0f766e,color:#111827
    classDef sec fill:#ffe4d6,stroke:#c2410c,color:#111827
    classDef ctrl fill:#fef3c7,stroke:#b45309,color:#111827
 
    class CT,EDGE,W,NODE,OUT mem
    class AGG,PW,SUB logic
    class COEF,BF,ROM ntt
    class CHK,RS,ERR sec
    class FSM ctrl
    style NTT fill:#f0fdfa,stroke:#0f766e,color:#111827
```


<!-- **Colors:** blue = memory, purple = arithmetic, teal = NTT core, orange = security, yellow = control.

## Data flow
1. Add the encrypted edges arriving at each node.
2. Run the forward NTT, multiply by the weights, then run the inverse NTT on the same core.
3. Store node results, then subtract source from destination for each edge.

The fault checker covers the forward NTT only. -->