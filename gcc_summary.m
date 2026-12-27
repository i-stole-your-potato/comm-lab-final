function T=gcc_summary(raw)
% Ratio-of-sums intervals use independent blocks as clusters. For an endpoint
% proportion use a conservative one-sided bound based on independent blocks.
c=raw.config; L=c.symbols; B=c.blocks; attempts=repmat(L,B,1);
rows=cell(3*numel(c.snr),1); row=0;
for k=1:numel(c.snr)
    for m=1:3
        a=raw.stats(:,:,m,k); avail=a(:,1); bits=a(:,5);
        row=row+1;
        r=struct('Method',raw.methods(m),'SNR',c.snr(k),'NMSE',c.nmse, ...
            'Rho',c.rho,'Antennas',c.antennas,'Blocks',B,'SymbolsPerBlock',L, ...
            'Attempts',B*L,'Available',sum(avail),'CarolBitErrors',sum(a(:,2)), ...
            'BobBitErrors',sum(a(:,4)),'EffectiveStreams',mean(bits)/(2*L));
        names=["Feasible","CarolBER","DeliveryFail","BobBER","BobCorrectBits", ...
            "RateC","RateB","PhaseMAE","PhaseCross","ErrorMagnitude","ErrorBound","GainC"];
        numer={avail,a(:,2),attempts-avail+a(:,3),a(:,4),bits-a(:,4), ...
            a(:,6),a(:,7),a(:,8),a(:,9),a(:,14),a(:,15),a(:,16)};
        denom={attempts,2*avail,attempts,bits,attempts,attempts,attempts, ...
            avail,avail,avail,avail,avail};
        for j=1:numel(names)
            n=names(j);
            conditionalCap=0;
            if j==2,conditionalCap=2*L;elseif j==9,conditionalCap=L;end
            [v,lo,hi]=ratio(numer{j},denom{j},any(j==[1 2 3 4 9]),conditionalCap);
            if m==1 && any(j==[1 2 3 6 8 9 10 11 12]), v=NaN;lo=NaN;hi=NaN;end
            r.(n)=v; r.(n+"Lo")=lo; r.(n+"Hi")=hi;
        end
        r.TxPower=sum(a(:,10))/(B*L); r.ObserverPower=sum(a(:,11))/(B*L);
        r.ObserverMoment4=sum(a(:,12))/(B*L); r.MedianCondition=median(raw.condition);
        r.BoundViolations=sum(a(:,13)); rows{row}=struct2table(r);
    end
end
T=vertcat(rows{:});
end
function [v,lo,hi]=ratio(x,d,isProbability,conditionalCap)
if ~any(d),v=NaN;lo=NaN;hi=NaN;return;end
v=sum(x)/sum(d); n=numel(x);
se=std(x-v*d)/sqrt(n)/mean(d); lo=v-1.96*se; hi=v+1.96*se;
if isProbability
    lo=max(0,lo);hi=min(1,hi);
    % A block with any event contributes at most L events (2L bits).
    % For a random denominator, combine an upper bound on the probability
    % of an event-bearing block and a Hoeffding lower bound on E[D]/cap.
    if v==0 || v==1
        if conditionalCap==0
            bound=-expm1(log(0.05)/n);
        else
            lower=mean(d)/conditionalCap-sqrt(log(1/0.025)/(2*n));
            bound=1;
            if lower>0,bound=min(1,-expm1(log(0.025)/n)/lower);end
        end
        if v==0,hi=bound;else,lo=1-bound;end
    end
end
end
