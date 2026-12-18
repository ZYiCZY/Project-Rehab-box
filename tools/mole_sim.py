#!/usr/bin/env python3
"""記憶打地鼠模擬起始版：讀 assets/mole_params.json（與 app 共用參數），
固定種子虛擬玩家，檢查聯合成功率是否收斂到目標（75%/85%）、
反應/記憶估計是否分開追蹤真實能力。
用法: python3 tools/mole_sim.py [--seed 42] [--target 0.75] [--sessions 30]
注意：成功率是反應與記憶同時成功的聯合機率，模型假設兩者條件獨立，
這是假設不是已驗證事實。虛擬玩家能力為連續值，估計只有 7 級，
會有解析度下限。"""
import argparse, json, math, pathlib, random

ROOT = pathlib.Path(__file__).resolve().parent.parent
P = json.loads((ROOT / "assets/mole_params.json").read_text(encoding="utf-8"))
LEVELS = P["levels"]; N = P["skillLevels"]

def chance(skill, load): return 0.02 + 0.96 / (1 + math.exp(load - skill))
def predict(w, load): return sum(wi * chance(i, load) for i, wi in enumerate(w))
def update(w, load, hits, trials):
    w = [wi * chance(i, load) ** hits * (1 - chance(i, load)) ** (trials - hits)
         for i, wi in enumerate(w)]
    t = sum(w); return [x / t for x in w]
def mem_load(c): return c["positions"] - 2 + (c["kinds"] - 1) * 0.25
def rea_load(c): return (4000 - c["reactionWindowMs"]) / 500
def choose(rw, mw, target, probe):
    # 與 Dart MolePosterior.choose 相同公式；先算好各載荷預測值加速 sweep。
    r_preds = [predict(rw, rea_load(t)) for t in LEVELS]
    m_preds = [predict(mw, mem_load(m)) for m in LEVELS]
    best, choice = 1e9, LEVELS[0]
    for ti, t in enumerate(LEVELS):
        for mi, m in enumerate(LEVELS):
            r, p = r_preds[ti], m_preds[mi]
            loss = abs(r - .5) + abs(p - .95) if probe else abs(r * p - target) + .08 * abs(r - p)
            if loss < best:
                best = loss
                choice = {"positions": m["positions"], "kinds": m["kinds"],
                          "reactionWindowMs": t["reactionWindowMs"]}
    return choice
def mean_level(w): return sum(wi * (i + 1) for i, wi in enumerate(w))

def run(seed, target, sessions, true_r, true_m):
    rng = random.Random(seed)
    rw = mw = [1 / N] * N
    joint_hist, pred_hist = [], []
    for s in range(sessions):
        for rnd in range(1, P["roundsPerSession"] + 1):
            c = LEVELS[0] if (s == 0 and rnd == 1) else choose(rw, mw, target, rnd == P["probeRound"])
            pr, pm = chance(true_r, rea_load(c)), chance(true_m, mem_load(c))
            hits = sum(rng.random() < pr for _ in range(P["reactionTrialsPerRound"]))
            corr = sum(rng.random() < pm for _ in range(c["positions"]))
            pred_hist.append(predict(rw, rea_load(c)) * predict(mw, mem_load(c)))
            joint_hist.append((hits / P["reactionTrialsPerRound"]) * (corr / c["positions"]))
            rw = update(rw, rea_load(c), hits, P["reactionTrialsPerRound"])
            mw = update(mw, mem_load(c), corr, c["positions"])
        # 跨場次保留 0.98（與 app 相同）
        rw = [0.98 * x + 0.02 / N for x in rw]
        mw = [0.98 * x + 0.02 / N for x in mw]
    tail = joint_hist[-25:]
    result = {
        "predicted": sum(pred_hist[-25:]) / len(pred_hist[-25:]),
        "observed": sum(tail) / len(tail),
        "est_r": mean_level(rw), "est_m": mean_level(mw),
    }
    print(f"seed={seed} target={target} sessions={sessions} "
          f"true reaction={true_r} memory={true_m} (0-6 scale)")
    print(f"  predicted joint (last 25 rounds avg): {result['predicted']:.3f}")
    print(f"  observed joint  (last 25 rounds avg): {result['observed']:.3f}")
    print(f"  estimate reaction level: {result['est_r']:.2f}/7 (true {true_r+1:.1f})")
    print(f"  estimate memory   level: {result['est_m']:.2f}/7 (true {true_m+1:.1f})")
    return result

def sweep(sessions=30, seeds=20):
    """8 種虛擬玩家 x 兩種目標，檢查難度範圍是否追得到目標。"""
    players = [(0,0),(1,1),(2,2),(3,3),(3,2),(2,4),(5,5),(6,6)]
    import contextlib, io
    for target in (0.75, 0.85):
        print(f"== target {target} (sessions={sessions}, seeds={seeds}) ==")
        for tr, tm in players:
            obs, pred = [], []
            for seed in range(seeds):
                with contextlib.redirect_stdout(io.StringIO()):
                    r = run(1000 + seed, target, sessions, float(tr), float(tm))
                obs.append(r["observed"]); pred.append(r["predicted"])
            print(f"  (r={tr},m={tm}) observed {sum(obs)/len(obs):.3f} "
                  f"predicted {sum(pred)/len(pred):.3f}")

if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("--seed", type=int, default=42)
    a.add_argument("--target", type=float, default=0.75)
    a.add_argument("--sessions", type=int, default=30)
    a.add_argument("--true-reaction", type=float, default=3.0)
    a.add_argument("--true-memory", type=float, default=2.0)
    a.add_argument("--sweep", action="store_true", help="8 種虛擬玩家 x 75%%/85%%")
    args = a.parse_args()
    if args.sweep:
        sweep(sessions=args.sessions)
    else:
        run(args.seed, args.target, args.sessions, args.true_reaction, args.true_memory)
