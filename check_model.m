function check_model()
c=gcc_config(); c.blocks=128; c.snr=[5 15 25];
[t,r,s]=gcc_sim(c);
assert(all(abs(t.TxPower-1)<1e-10) && all(t.BoundViolations==0));
fc=t(t.Method=="FC-GCC",:); pc=t(t.Method=="PC-GCC",:);
base=t(t.Method=="No-GCC",:);
assert(all(fc.Feasible==1) && all(fc.EffectiveStreams==1));
assert(all(pc.Feasible>0 & pc.Feasible<0.4) && all(pc.EffectiveStreams==2));
assert(all(fc.PhaseMAE<1e-9) && all(pc.PhaseMAE<1e-9));
assert(all(diff(fc.RateC)>0) && all(diff(base.RateB)>0));
assert(all(pc.DeliveryFail>=1-pc.Feasible) && all(base.EffectiveStreams==2));
assert(max(abs(r.stats(:,5,3,1)-2*c.symbols))==0 && all(isnan(base.CarolBER)));
[t2,~,s2]=gcc_sim(c); assert(isequaln(t,t2)&&isequaln(s,s2));
c.nmse=0; c.rho=0.9;c.antennas=4; c.pcFilter="matchedSum";
t=gcc_sim(c); assert(all(t.BoundViolations==0) && all(t.PhaseMAE(t.Method=="FC-GCC")>1));
fprintf('Passed power, denominator, bound, SNR, stream, replay and 4-antenna checks.\n');
end
