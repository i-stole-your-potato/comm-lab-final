"""Plot conditional BER at finite SNR alongside the noise-free limit."""
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D
import numpy as np
import pandas as pd

root = Path(__file__).resolve().parents[1]
rows = pd.read_csv(root / "results/ber_theory.csv")
fig, axes = plt.subplots(1, 2, figsize=(9.0, 3.85), sharey=True)
colors = ["#263b56", "#007672", "#b85a23", "#79528a"]
markers = ["o", "s", "^", "D"]
labels = ["Perfect CSI", "−20 dB", "−10 dB", "0 dB"]
for ax, method in zip(axes, ["PC-GCC", "FC-GCC"]):
    for nmse, color, marker in zip([-np.inf, -20, -10, 0], colors, markers):
        group = rows[(rows.Method == method) & (rows.NMSE == nmse)]
        finite = group[np.isfinite(group.SNR)].sort_values("SNR")
        floor = group.loc[np.isposinf(group.SNR), "TheoryBER"].item()
        ax.plot(finite.SNR, finite.TheoryBER, color=color, lw=1.6)
        ax.plot(finite.SNR, finite.SimBER, color=color,
                marker=marker, mfc="white", mew=1.1, ms=4.4, ls="none", zorder=4)
        if floor > 0:
            ax.hlines(floor, 29, 66, color=color, ls=":", lw=1.4)
    ax.set_yscale("symlog", linthresh=1e-5, linscale=.55)
    ax.set(title=method, xlabel="Transmit SNR (dB)",
           xlim=(2, 67), xticks=[5, 15, 25, 35, 45, 60], ylim=(-1e-6, .65))
    ax.set_yticks([0, 1e-5, 1e-4, 1e-3, 1e-2, 1e-1],
                  ["0", "10⁻⁵", "10⁻⁴", "10⁻³", "10⁻²", "10⁻¹"])
    ax.grid(axis="y", alpha=.2)
    ax.spines[["right", "top"]].set_visible(False)
axes[0].set_ylabel("Conditional bit error rate")
legend = [Line2D([], [], color=c, marker=m, mfc="white", ms=4.4, label=label)
          for c, m, label in zip(colors, markers, labels)]
fig.legend(handles=legend, loc="lower center", ncol=4, frameon=False)
fig.suptitle("BER vs. SNR under imperfect CSI", fontsize=13, fontweight="semibold", y=.99)
fig.text(.5,.895,"Open markers: simulation     Solid: amplitude-averaged theory     Dotted: theoretical floor",
         ha="center",fontsize=9,color="#3d5160")
fig.subplots_adjust(left=.091, right=.985, top=.77, bottom=.23, wspace=.13)
fig.savefig(root / "figures/11_ber_theory.png", dpi=210, bbox_inches="tight", pad_inches=.08)
plt.close(fig)

floor = rows[(rows.NMSE == -10) & np.isposinf(rows.SNR)].set_index("Method")
fig, ax = plt.subplots(figsize=(4.9, 3.85), layout="constrained")
x = np.arange(2)
for field, offset, color, label in [
        ("TheoryBER", -.18, "#007672", "Theory"),
        ("SimBER", .18, "#b85a23", "Noise-free simulation")]:
    values = 100 * floor.loc[["PC-GCC", "FC-GCC"], field]
    bars = ax.bar(x + offset, values, .34, color=color, label=label)
    ax.bar_label(bars, fmt="%.2f%%", padding=3, fontsize=10)
ax.set(xticks=x, xticklabels=["PC-GCC", "FC-GCC"], ylim=(0, 16),
       yticks=[0, 4, 8, 12, 16], ylabel="Conditional BER (%)",
       title="Error floor at −10 dB NMSE")
ax.legend(loc="upper center", bbox_to_anchor=(.5, -.09), ncol=2, frameon=False)
ax.spines[["right", "top"]].set_visible(False)
fig.savefig(root / "figures/12_floor_comparison.png", dpi=180)
plt.close(fig)

# A typeset equation for the PowerPoint export mirrors the Marp equation.
fig = plt.figure(figsize=(5.8, 1.05))
fig.text(.5, .5, r"$P_{b,\infty}(a)=Q\!\left(\frac{a}{\sqrt{\nu(1+\nu)}}\right)$",
         ha="center", va="center", fontsize=25, color="#006d68",
         bbox=dict(facecolor="#eef5f4", edgecolor="#007672", pad=6))
fig.savefig(root / "figures/marp/floor-equation.png", dpi=200, transparent=True)
plt.close(fig)
