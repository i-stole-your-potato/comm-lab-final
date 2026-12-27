"""Cross-check exported results against block records and coherent QPSK theory."""
from pathlib import Path

import numpy as np
import pandas as pd
from scipy.io import loadmat
from scipy.special import ndtr

root=Path(__file__).resolve().parents[1]/"results"
table=pd.read_csv(root/"core.csv")
assert len(table)==90 and len(table.drop_duplicates(["SNR","NMSE","Method"]))==90
reference=None
for tag in range(1,7):
    raw=loadmat(root/f"grid_{tag:02}.mat",simplify_cells=True)["raw"]
    c=raw["config"]; a=raw["stats"]; B,_,M,K=a.shape; L=c["symbols"]
    assert B==10000 and L==64 and M==3 and K==5
    assert np.all(a[:,12,:,:]==0)
    np.testing.assert_allclose(a[:,9,:,:],L,rtol=0,atol=1e-10)
    np.testing.assert_allclose(raw["phaseCounts"].sum(axis=0),a[:,0,:,0].sum(axis=0))
    if reference is None: reference=a
    else: np.testing.assert_array_equal(a[:,:,0,:],reference[:,:,0,:])
    for k,snr in enumerate(c["snr"]):
        for m,name in enumerate(["No-GCC","PC-GCC","FC-GCC"]):
            row=table[(table.SNR==snr)&(table.NMSE==c["nmse"])&(table.Method==name)].iloc[0]
            n=a[:,:,m,k].sum(axis=0)
            np.testing.assert_allclose([row.RateB,row.BobCorrectBits,row.BobBER],
                [n[6]/(B*L),(n[4]-n[3])/(B*L),n[3]/n[4]])
            if m:
                np.testing.assert_allclose([row.Feasible,row.CarolBER,row.DeliveryFail],
                    [n[0]/(B*L),n[1]/(2*n[0]),1-(n[0]-n[2])/(B*L)])
        if tag==1:
            # The FC retained rate gives the stronger singular mode's SNR.
            # The ordinary sum-rate minus this gives the weaker mode's rate.
            strong=a[:,6,2,k]/L; weak=a[:,6,0,k]/L-strong
            ber=(ndtr(-np.sqrt(np.exp2(strong)-1))+ndtr(-np.sqrt(np.exp2(weak)-1)))/2
            delta=a[:,3,0,k]/(4*L)-ber
            assert abs(delta.mean())<4*delta.std(ddof=1)/np.sqrt(B)
            empirical=np.mean(a[:,3,0,k])/(4*L)
            print(f"{snr:2d} dB  baseline BER {empirical:.6f}, analytic {ber.mean():.6f}")
extra=loadmat(root/"high_snr.mat",simplify_cells=True)["raw"]["stats"]
np.testing.assert_array_equal(extra[:10000,:,:],reference[:,:,:,4])
assert len(pd.read_csv(root/"condition_quartiles.csv"))==48
print("All grid denominators, paired baselines, SNR references, phase counts and extended-run replay passed.")

# Compare the new analytic experiment to the original integer counts.
ber=pd.read_csv(root/"ber_theory.csv")
keys=["Method","NMSE","SNR"]
assert len(ber)==72 and not ber.duplicated(keys).any()
overlap=ber[ber.SNR.isin(table.SNR)].merge(table,on=keys,validate="one_to_one")
assert len(overlap)==40
np.testing.assert_array_equal(overlap.FeasibleBits,2*overlap.Available)
np.testing.assert_array_equal(overlap.Errors,overlap.CarolBitErrors)
np.testing.assert_allclose(ber.SimBER,ber.Errors/ber.FeasibleBits)
np.testing.assert_allclose(ber.Difference,ber.SimBER-ber.TheoryBER,atol=1e-14)
for (_,nmse),g in ber.groupby(["Method","NMSE"]):
    g=g.sort_values("SNR")
    assert (g.TheoryBER.diff().dropna()<=1e-13).all() and np.isposinf(g.SNR.iloc[-1])
    if np.isneginf(nmse):
        assert g.TheoryBER.iloc[-1]==0 and g.Errors.iloc[-1]==0
fixed=pd.read_csv(root/"pc_feasibility_theory.csv")
independent=fixed[fixed.Filter=="first"]
np.testing.assert_allclose(independent.Theory,np.arcsin(independent.Delta)/(2*np.pi))
assert fixed.loc[fixed.Filter!="first","Theory"].isna().all()
assert ((independent.FeasibleLo<=independent.Theory)&(independent.Theory<=independent.FeasibleHi)).all()
control=pd.read_csv(root/"combiner_control.csv")
assert len(control)==8 and not control.duplicated(["Method","NMSE","Combiner"]).any()
np.testing.assert_allclose(control.Feasible,control.Available/control.Attempts)
std=control[((control.Method=="PC-GCC")&(control.Combiner=="first"))|
            ((control.Method=="FC-GCC")&(control.Combiner=="eigen"))].merge(table,on=keys)
np.testing.assert_array_equal(std.Available_x,std.Available_y)
np.testing.assert_array_equal(std.CarolBitErrors_x,std.CarolBitErrors_y)
print("PC feasibility, crossed receiver controls, 40 original BER cells and all 72 analytic BER rows verified.")
