"""FC delivery failure by array size and by the true Carol channel condition number."""
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd

root = Path(__file__).resolve().parents[1]
out = root / "figures/marp"
corr = pd.read_csv(root / "results/correlation.csv")
quartiles = pd.read_csv(root / "results/condition_quartiles.csv")
colors = ["#007672", "#b85a23"]

def panel(title, ymax):
    fig, ax = plt.subplots(figsize=(5.8, 3.8), layout="constrained")
    ax.set(title=title, ylabel="FC delivery failures (%)", ylim=(0, ymax))
    ax.spines[["right", "top"]].set_visible(False)
    ax.grid(axis="y", alpha=.18)
    ax.set_axisbelow(True)
    return fig, ax

fig, ax = panel("Antenna count across correlations", 65)
for n, color in zip([2, 4], colors):
    g = corr[(corr.Method == "FC-GCC") & (corr.Antennas == n)].sort_values("Rho")
    ax.plot(g.Rho, 100*g.DeliveryFail, "-o", color=color, label=f"{n} × {n}")
ax.set(xticks=[0, .5, .9], xlabel="Spatial correlation ρ")
ax.legend(frameon=False)
fig.savefig(out / "fc-array.png", dpi=170)
plt.close(fig)

fig, ax = panel("Condition number at ρ = 0.5 (2 × 2)", 40)
g = quartiles.query("Method == 'FC-GCC' and Antennas == 2 and Rho == .5 and ConditionQuartile in [1, 4]").sort_values("ConditionQuartile")
bars = ax.bar(["Lowest quartile", "Highest quartile"], 100*g.DeliveryFail, color=colors, width=.5)
labels = [str((Decimal(str(v))*100).quantize(Decimal(".01"), rounding=ROUND_HALF_UP))+"%" for v in g.DeliveryFail]
ax.bar_label(bars, labels=labels, padding=2)
ax.set(yticks=[0, 10, 20, 30, 40], xlabel="Quartile of κ(H) at Carol")
fig.savefig(out / "fc-condition.png", dpi=170)
plt.close(fig)
