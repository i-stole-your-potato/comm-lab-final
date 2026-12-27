"""Summarize b210_timing_trials. Run from any directory after acquisition."""
from pathlib import Path
import argparse

import numpy as np
import pandas as pd


def pilot_delay(folder, frames):
    """Fit TX2 lag in ADC samples using only pre-payload training samples.

    For each trial lag, compare a known TX2 pilot segment after subtracting
    TX1 training. Restrict both templates and observations to training, leaving
    10 samples for the transmit pulse at each payload boundary.
    """
    tx = np.fromfile(folder / "tx.f32", "<c8").reshape(2, -1)
    rx = np.fromfile(folder / "rx.f32", "<c8")
    sps, lead, sync, pilot = 2, 104, 63, 48
    sync_at = (16 + lead) * sps
    pilot2 = sync_at + (sync + pilot) * sps
    data_at = pilot2 + pilot * sps
    lags = np.arange(-72, 73)
    offsets = np.arange(2, 78)
    obs = pilot2 + lags[:, None] + offsets
    keep = obs < data_at - 10
    ref = tx[1, pilot2 + offsets] * keep
    norm = np.sum(abs(ref)**2, axis=1)
    train = slice(40, pilot2 - 82)
    t = np.arange(data_at)
    estimates = []
    for f in frames.iloc[::8].itertuples():
        start = (f.ReadIndex-1)*32768 + round(f.SyncSample)-1-sync_at
        z = rx[start:start+data_at] * np.exp(-2j*np.pi*f.CarrierHz*t/400000)
        h1 = np.vdot(tx[0, train], z[train]) / np.vdot(tx[0, train], tx[0, train])
        residual = z - h1 * tx[0, :data_at]
        observed = residual[np.minimum(obs, data_at-1)] * keep
        # Normalized correlation avoids favoring a shorter/louder pilot segment.
        energy = np.sum(abs(observed)**2, axis=1)
        score = abs(np.sum(ref.conj()*observed,axis=1))**2 / np.maximum(norm*energy, 1e-30)
        estimates.append(lags[np.argmax(score)])
    return np.median(estimates)


def lock_opportunities(folder, frames, samples):
    # SyncSample is a one-based sync-word position within a 32768-sample read.
    period = (folder / "tx.f32").stat().st_size // 16
    starts = ((frames.ReadIndex-1)*32768 + frames.SyncSample-1-240).to_numpy()
    cycles = np.rint((starts-starts[0])/period).astype(int)
    step, origin = np.polyfit(cycles, starts, 1)
    assert len(np.unique(cycles)) == len(starts) and abs(step-period)<0.1
    assert np.max(abs(starts-origin-step*cycles)) < 0.5
    indices = np.arange(np.floor(-origin/step)-1, np.ceil((samples-origin)/step)+1)
    positions = origin+step*indices
    whole = (positions>=0) & (positions+period-1<=samples-1)
    within_read = np.rint(positions).astype(int)%32768
    eligible = whole & (within_read>=8) & (within_read+period-2+8<32768)
    assert set(cycles).issubset(indices[eligible])
    return dict(CompleteSlots=int(whole.sum()), ReadEligible=int(eligible.sum()))


def summarize(batch, out, archive=None):
    rows = []
    for file in sorted(batch.glob("pair*/*/rx_*/summary.csv")):
        folder, mode, pair = file.parent, file.parents[1].name, file.parents[2].name
        s = pd.read_csv(file).iloc[0]
        log = (folder / "uhd.log").read_text()
        assert "TX async_faults=0" in log and "RX received=524288" in log
        assert s.OverrunReads == 0 and s.ClipFraction == 0
        assert ("TX timed start=" in log) == (mode != "untimed")
        iq = np.fromfile(folder / "rx.f32", "<c8").astype(complex)
        assert len(iq) == 524288
        power = np.mean(abs(iq - iq.mean())**2)
        dual = s.Fixture == "ota-fixed"
        assert (s.Bits > 0) == (s.Fixture != "ota-muted")
        frames = pd.read_csv(folder / "frames.csv")
        delay = pilot_delay(folder, frames) if dual else np.nan
        slots = lock_opportunities(folder,frames,len(iq)) if dual else {}
        rows.append(dict(Pair=int(pair[4:]), Capture=folder.name, Mode=mode,
                         Fixture=s.Fixture, Frames=s.LockedFrames, Bits=s.Bits,
                         QuadI=s.QuadrantIErrors, QuadQ=s.QuadrantQErrors,
                         JointI=s.JointIErrors, JointQ=s.JointQErrors,
                         Lag_samples=delay, ReceivedPower=power, **slots))
    data = pd.DataFrame(rows)
    dual = data.loc[data.Fixture == "ota-fixed"]
    assert len(dual)==16 and all(dual.groupby(["Pair","Mode"]).size()==1)
    assert set(dual.Pair)==set(range(1,9)) and set(dual.Mode)=={"timed","untimed"}
    controls = data.loc[data.Mode=="controls"]
    grouped = controls.groupby(["Pair","Fixture"]).size().unstack()
    assert set(grouped.index)=={1,4,8} and (grouped["ota-muted"]==2).all()
    assert (grouped[["ota-tx1-only","ota-tx2-only"]]==1).all().all()
    for pair, group in controls.groupby("Pair"):
        noise = group.loc[group.Fixture=="ota-muted","ReceivedPower"].mean()
        sel = (data.Pair==pair) & (data.Fixture!="ota-muted")
        power = data.loc[sel,"ReceivedPower"]
        data.loc[sel,"SINR_dB"] = 10*np.log10((power-noise)/noise)
    out.mkdir(parents=True, exist_ok=True)
    data.to_csv(out/"captures.csv",index=False)
    results = []
    for mode, group in dual.groupby("Mode"):
        for detector, cols in [("quadrant",["QuadI","QuadQ"]),("joint",["JointI","JointQ"])]:
            total = group[cols].sum()
            bits = int(group.Bits.sum())
            results.append(dict(Mode=mode,Detector=detector,Frames=group.Frames.sum(),Bits=bits,
                                IErrors=total.iloc[0],QErrors=total.iloc[1],BER=total.sum()/bits,
                                LagMin=group.Lag_samples.min(),LagMax=group.Lag_samples.max()))
    table = pd.DataFrame(results)
    table.to_csv(out/"detectors.csv",index=False)
    print(table.to_string(index=False))
    # Paired cluster bootstrap, pooling error and bit counts in each resample.
    legacy=dual[dual.Mode=="untimed"].sort_values("Pair")
    fixed=dual[dual.Mode=="timed"].sort_values("Pair")
    rng = np.random.default_rng(20261208)
    sample = rng.integers(0,len(fixed),(20000,len(fixed)))
    def rate(frame, cols):
        errors=frame[cols].sum(axis=1).to_numpy()
        bits=frame.Bits.to_numpy()
        return errors.sum()/bits.sum(), errors[sample].sum(axis=1)/bits[sample].sum(axis=1)
    a, boot_a=rate(legacy,["QuadI","QuadQ"])
    b, boot_b=rate(fixed,["JointI","JointQ"])
    lo,hi=np.quantile(100*(boot_a-boot_b),[0.025,0.975])
    print(f"Paired BER reduction (percentage points): {100*(a-b):.5f} [{lo:.5f}, {hi:.5f}]")
    pd.DataFrame([dict(Pairs=len(fixed),Resamples=len(sample),Reduction_pp=100*(a-b),
                       Low95_pp=lo,High95_pp=hi,FinalBER=b,FinalLo95=np.quantile(boot_b,.025),
                       FinalHi95=np.quantile(boot_b,.975),Ratio=a/b,RelativeReduction=1-b/a)
                      ]).to_csv(out/"paired_interval.csv",index=False)
    print(data.loc[data.Mode=="controls",["Pair","Fixture","Bits","JointI","JointQ","SINR_dB"]].to_string(index=False))
    if archive:
        historical = []
        for file in sorted(archive.glob("ota_20261208*/**/frames.csv")):
            frames=pd.read_csv(file)
            historical.append(dict(Capture=file.parent.name, Frames=len(frames),
                                   Lag_samples=pilot_delay(file.parent,frames)))
        pd.DataFrame(historical).to_csv(out/"historical_delays.csv",index=False)


if __name__=="__main__":
    root = Path(__file__).resolve().parent
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--batch",type=Path,default=root/"captures/timing_repair/validation")
    parser.add_argument("--out",type=Path,default=root/"results/ota_20261208/timing")
    parser.add_argument("--archive",type=Path,default=root/"captures")
    args=parser.parse_args()
    summarize(args.batch,args.out,args.archive)
