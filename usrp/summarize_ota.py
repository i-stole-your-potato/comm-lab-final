"""Summarize one bench session from its capture folders. Arguments: batch, output."""
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

batch, output = map(Path, sys.argv[1:])
output.mkdir(parents=True, exist_ok=True)
rows = []
for path in sorted(batch.glob("rx_*/summary.csv")):
    row = pd.read_csv(path).iloc[0].to_dict()
    frames = pd.read_csv(path.with_name("frames.csv"))
    assert len(frames) == row["LockedFrames"]
    assert frames.Bits.sum() == row["Bits"] and frames.BitErrors.sum() == row["BitErrors"]
    assert "RX received=524288" in path.with_name("uhd.log").read_text()
    assert "TX async_faults=0" in path.with_name("uhd.log").read_text()
    assert path.with_name("rx.f32").stat().st_size == 524288 * 8
    row["MedianRxPowerRatio_dB"] = 10 * np.log10(frames.EffectivePowerRatio.median())
    row["Capture"] = path.parent.name
    rows.append(row)
data = pd.DataFrame(rows).sort_values(["Fixture", "TxGain_dB", "Mu"])
data.to_csv(output / "measurements.csv", index=False)

fixed = data[data.Fixture == "ota-fixed"]
sweep = fixed[fixed.Mu.isin([1, 4])].groupby(["Mu", "TxGain_dB"], as_index=False).agg(
    Runs=("Mu", "size"), Bits=("Bits", "sum"), BitErrors=("BitErrors", "sum"))
sweep["BER"] = sweep.BitErrors / sweep.Bits
sweep.to_csv(output / "gain_sweep.csv", index=False)
fig, ax = plt.subplots(figsize=(7, 4), layout="constrained")
for mu, group in sweep.groupby("Mu"):
    ax.plot(group.TxGain_dB, 100 * group.BER, "-o", label=f"μ = {mu:g}")
ax.set(xlabel="TX gain setting (dB)", ylabel="BER among locked bits (%)", ylim=(0, max(1, 110*sweep.BER.max())),
       xticks=sorted(sweep.TxGain_dB.unique()), title="2901 → 2920 over the air · RX gain 25 dB")
ax.spines[["top", "right"]].set_visible(False)
ax.grid(axis="y", alpha=0.25)
ax.legend(frameon=False)
fig.savefig(output / "gain_sweep.png", dpi=180)
plt.close(fig)
print(data[["Fixture", "Mu", "TxGain_dB", "Bits", "BitErrors", "BER", "EVMpct",
            "MedianRxPowerRatio_dB", "ClipFraction"]].to_string(index=False))
