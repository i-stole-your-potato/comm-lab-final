"""Rebuild the ten planned figures and derived tables from MATLAB output."""
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from scipy.io import loadmat

ROOT = Path(__file__).resolve().parent
DATA = ROOT / "results"
FIG = ROOT / "figures"
FIG.mkdir(exist_ok=True)
core = pd.read_csv(DATA / "core.csv")
corr = pd.read_csv(DATA / "correlation.csv")
obs = pd.read_csv(DATA / "observer.csv")
colors = {"No-GCC": "#394d67", "PC-GCC": "#bd5629", "FC-GCC": "#007c78"}
plt.rcParams.update({"font.size": 10, "axes.spines.top": False, "axes.spines.right": False,
                     "axes.labelcolor": "#273d50", "axes.titleweight": "bold",
                     "legend.frameon": False, "figure.facecolor": "white",
                     "axes.grid": True, "grid.alpha": .16, "savefig.dpi": 175})


def load(tag):
    return loadmat(DATA / (tag + ".mat"), simplify_cells=True)


def save(fig, name):
    fig.savefig(FIG / f"{name}.png", bbox_inches="tight", pad_inches=.12)
    plt.close(fig)


def lines(ax, data, metric, x="SNR", percent=False):
    for method, group in data.groupby("Method", sort=False):
        group = group.sort_values(x)
        if group[metric].isna().all():
            continue
        axis = np.arange(len(group)) if x == "NMSE" else group[x]
        factor = 100 if percent else 1
        ax.plot(axis, factor * group[metric], ".-", lw=2, ms=8,
                label=method, color=colors[method])
        ax.fill_between(axis, factor * group[metric+"Lo"], factor * group[metric+"Hi"],
                        color=colors[method], alpha=.14)
        if x == "NMSE":
            ax.set_xticks(axis, ["Ideal", "−40", "−30", "−20", "−10", "0"])
    ax.set_xlabel("CSI NMSE (dB)" if x == "NMSE" else "Transmit SNR (dB)")
    ax.legend(fontsize=9)


def pair():
    return plt.subplots(1, 2, figsize=(10.1, 3.6), layout="constrained")


# Signal-flow schematic. The upper dashed path supplies estimates to the design.
fig, ax = plt.subplots(figsize=(9.5, 3), layout="constrained")
ax.set(xlim=(0, 10), ylim=(0, 4)); ax.axis("off")
def node(x, y, label):
    ax.text(x, y, label, ha="center", va="center", fontsize=11,
            bbox=dict(boxstyle="round,pad=.55", fc="#edf4f5", ec="#94b5ba"))
def arrow(x, y, a, b, dashed=False):
    ax.annotate("", (a, b), (x, y), arrowprops=dict(arrowstyle="->", lw=1.5,
                linestyle="--" if dashed else "-", color="#486373"))
node(1.2, 1.9, "Bob QPSK data\nCarol target")
node(4.3, 1.9, "Alice\ncontrol + SVD precoder")
node(4.3, 3.5, "Bob CSI and estimated Carol CSI")
node(8.4, 3.2, "Bob\nretained payload")
node(8.4, 1.9, "Carol\ncombine + decide")
node(8.4, .6, "Observer\nconditional samples")
arrow(2.15,1.9,3.0,1.9); arrow(4.3,3.2,4.3,2.35,True)
for y in (3.2,1.9,.6):
    arrow(5.68,1.9,7.3,y)
ax.text(6.4, .32, "True channels + AWGN", ha="center", color="#486373")
save(fig, "01_system")

sample = load("corr_n2_r0")["sample"]
fig, axes = plt.subplots(2, 2, figsize=(7, 6), layout="constrained")
for row, method in enumerate(["PC-GCC", "FC-GCC"]):
    mask = sample["method"] == row+2
    for ax, key in zip(axes[row], ["bob", "carol"]):
        z = sample[key][mask]
        target = sample["target"][mask]
        group = (target.real>0).astype(int) + 2*(target.imag>0)
        ax.scatter(z.real, z.imag, s=3, alpha=.45,
                   c=group if key=="carol" else colors[method],
                   **({"cmap":"viridis"} if key=="carol" else {}))
        ax.set(title=f"{method} · {key.capitalize()}", xlim=(-2.5,2.5), ylim=(-2.5,2.5),
               xlabel="In-phase", ylabel="Quadrature", aspect="equal")
save(fig, "02_constellations")

ideal = core[np.isneginf(core.NMSE)]
at15 = core[core.SNR==15]
fig, axs = pair()
for ax, metric, title in zip(axs, ["RateC","RateB"], ["Carol","Bob"]):
    lines(ax, ideal, metric); ax.set(title=title, ylabel="Rate proxy (bit/s/Hz)")
save(fig, "03_rate")
fig, axs = pair()
for ax, metric, title in zip(axs, ["CarolBER","BobBER"], ["Carol · generated symbols","Bob · retained bits"]):
    lines(ax, ideal, metric, percent=True); ax.set(title=title, ylabel="Bit errors (%)")
save(fig, "04_ber_snr")
fig, axs = pair()
for ax, metric, title in zip(axs, ["CarolBER","PhaseCross"], ["Carol conditional BER","Noise-free QPSK boundary crossings"]):
    lines(ax, at15, metric, x="NMSE", percent=True); ax.set(title=title, ylabel="Percent")
save(fig, "05_csi")
fig, axs = pair()
failure = at15.copy()
failure["GenFail"]=1-at15.Feasible
failure["GenFailLo"]=1-at15.FeasibleHi; failure["GenFailHi"]=1-at15.FeasibleLo
for ax, metric, title in zip(axs, ["GenFail","DeliveryFail"], ["Unavailable at design time","Unavailable or decoded incorrectly"]):
    lines(ax, failure, metric, x="NMSE", percent=True); ax.set(title=title, ylabel="Attempts (%)", ylim=(-4,104))
save(fig, "06_failure")

fig, axs = pair()
for ax, m in zip(axs,[1,2]):
    for tag, label, color in [("grid_04","−20 dB","#62788e"),("grid_05","−10 dB","#007c78"),("grid_06","0 dB","#bd5629")]:
        raw=load(tag)["raw"]; edges=raw["phaseEdges"]; counts=raw["phaseCounts"][:,m]
        ax.stairs(counts/counts.sum()*100,edges,color=color,label=label)
    for boundary in [-45,45]: ax.axvline(boundary,ls=":",color="#6e7480",lw=1)
    ax.set(title=["PC-GCC","FC-GCC"][m-1], xlabel="Signed error (degrees)",ylabel="Generated symbols per 5° bin (%)")
    ax.legend()
save(fig,"07_phase")
fig, axs = pair()
for ax, m in zip(axs,["PC-GCC","FC-GCC"]):
    mat=core[core.Method==m].pivot(index="NMSE",columns="SNR",values="DeliveryFail").sort_index()*100
    im=ax.imshow(mat,vmin=0,vmax=100,cmap="viridis",aspect="auto")
    ax.grid(False); ax.set(title=m,xlabel="Transmit SNR (dB)",ylabel="CSI NMSE (dB)")
    ax.set_xticks(range(5),mat.columns);ax.set_yticks(range(6),["Ideal","−40","−30","−20","−10","0"])
    for i,j in np.ndindex(mat.shape):
        v=mat.iloc[i,j];ax.text(j,i,f"{v:.1f}",ha="center",va="center",color="white" if v<54 else "#17283c",fontsize=8)
fig.colorbar(im,ax=axs,label="Delivery failures (%)",shrink=.75)
save(fig,"08_heatmap")

fig, axs = pair()
for method in ["PC-GCC","FC-GCC"]:
    for n,style in [(2,"-"),(4,"--")]:
        g=corr[(corr.Method==method)&(corr.Antennas==n)].sort_values("Rho")
        axs[0].plot(g.Rho,100*g.DeliveryFail,style+"o",color=colors[method],label=f"{method} · {n} antennas")
        axs[1].plot(g.MedianCondition,g.GainC,style+"o",color=colors[method],label=f"{method} · {n} antennas")
axs[0].set(xlabel="Spatial correlation",ylabel="Delivery failures (%)")
axs[1].set(xlabel="Median Carol channel condition number",ylabel="Mean generated signal power")
axs[0].legend(fontsize=8); axs[1].set_xscale("log");save(fig,"09_correlation")
quantiles=[]
for n in [2,4]:
    for rho in [0,5,9]:
        raw=load(f"corr_n{n}_r{rho}")["raw"]; stats=raw["stats"]; cond=raw["condition"]
        for q, indices in enumerate(np.array_split(np.argsort(cond),4),1):
            for m, method in [(1,"PC-GCC"),(2,"FC-GCC")]:
                a=stats[indices,:,m]; avail=a[:,0].sum(); attempts=64*len(indices)
                quantiles.append([n,rho/10,q,method,len(indices),np.median(cond[indices]),
                                  avail/attempts,a[:,1].sum()/(2*avail),
                                  (attempts-avail+a[:,2].sum())/attempts])
pd.DataFrame(quantiles,columns=["Antennas","Rho","ConditionQuartile","Method","Blocks",
    "MedianCondition","Feasible","CarolBER","DeliveryFail"]).to_csv(DATA/"condition_quartiles.csv",index=False)

ob=load("observer"); s=ob["sample"]; a=ob["raw"]["stats"]
fig, axs = pair(); derived=[]
for m, row in obs.iterrows():
    z=s["observer"][s["method"]==m+1]; pow2=row.ObserverPower
    normpow=np.sort(abs(z)**2/pow2)
    axs[0].step(normpow,np.arange(1,len(z)+1)/len(z),where="post",
                label=row.Method,color=colors[row.Method])
    # Ratio influence and paired block SE for the normalized fourth moment.
    p2=a[:,10,m]/64; p4=a[:,11,m]/64; moment=p4.mean()/p2.mean()**2
    influence=(p4-p4.mean())/p2.mean()**2-2*moment*(p2-p2.mean())/p2.mean()
    if m==0: base_moment,base_inf=moment,influence
    delta=moment-base_moment; half=1.96*np.std(influence-base_inf,ddof=1)/np.sqrt(len(p2))
    derived.append([row.Method,pow2,moment,delta,delta-half,delta+half])
    axs[1].scatter(z.real[::8],z.imag[::8],s=5,alpha=.26,color=colors[row.Method],label=row.Method)
axs[0].set(xlabel="Observed power / full-run mean power",ylabel="Empirical cumulative probability",xlim=(0,2.6))
axs[0].legend();axs[1].set(xlabel="In-phase",ylabel="Quadrature",aspect="equal",title="One fixed channel geometry")
save(fig,"10_observer")
pd.DataFrame(derived,columns=["Method","MeanPower","NormalizedFourth","DeltaVsH0","DeltaLo","DeltaHi"]).to_csv(DATA/"observer_shape.csv",index=False)
