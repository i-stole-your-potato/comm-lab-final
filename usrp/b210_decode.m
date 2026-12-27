function [frames,points] = b210_decode(iq,f)
% Independent acquisition of complete frames within one contiguous capture.
% Positive sample positions refer to the group-delay-compensated matched filter.
iq=double(iq(:)); points=complex(zeros(0,1));
names={'SyncSample','SyncScore','CarrierHz','EffectivePowerRatio','RelativePhaseDeg', ...
    'Bits','BitErrors','Symbols','SymbolErrors','ErrorEnergy','EVMpct', ...
    'IErrors','QErrors','JointIErrors','JointQErrors','JointSymbolErrors'};
frames=array2table(zeros(0,numel(names)),'VariableNames',names);
if numel(iq)<f.nSymbols*f.sps || any(~isfinite(iq)),return;end
y=conv(iq,f.rrc,'same');
score=zeros(size(y)); coarseHz=zeros(size(y)); nSync=numel(f.sync);
for phase=1:f.sps
    lane=y(phase:f.sps:end);
    energy=conv(abs(lane).^2,ones(nSync,1),'valid');
    pos=phase+f.sps*(0:numel(energy)-1).';
    for hz=-6000:1000:6000
        template=f.sync.*exp(2i*pi*hz*(0:nSync-1)'*f.sps/f.fs);
        v=abs(conv(lane,flipud(conj(template)),'valid'))./sqrt(max(energy*nSync,eps));
        change=v>score(pos); score(pos(change))=v(change);coarseHz(pos(change))=hz;
    end
end
% Pick the strongest timing phase once per sync word. Do not infer losses
% from a cropped frame at the beginning or end of the capture.
candidate=find(score>=0.72);
[~,order]=sort(score(candidate),'descend');
blocked=false(size(y)); starts=zeros(size(candidate)); count=0;
for k=order(:).'
    p=candidate(k);
    if blocked(p),continue;end
    count=count+1;starts(count)=p;
    blocked(max(1,p-2*nSync):min(numel(y),p+2*nSync))=true;
end
for p=sort(starts(1:count)).'
    first=p-(f.syncAt-1)*f.sps;
    index=first+(0:f.nSymbols-1)'*f.sps;
    taps=-8:8;
    if index(1)+taps(1)<1 || index(end)+taps(end)>numel(y),continue;end
    % Refine the best integer sample using the known sync word. A fractional
    % offset otherwise adds substantial pulse-shape EVM at two samples/symbol.
    syncIx=p+(0:nSync-1)'*f.sps;
    windows=y(syncIx+taps);
    offsets=-0.5:0.125:0.5;
    lag=offsets-taps.';
    interpSinc=ones(size(lag));
    nonzero=lag~=0;
    interpSinc(nonzero)=sinpi(lag(nonzero))./(pi*lag(nonzero));
    kernel=interpSinc.*(0.5+0.5*cos(pi*taps.'/9));
    kernel=kernel./sum(kernel,1);
    trials=windows*kernel; ref=f.sync.*exp(2i*pi*coarseHz(p)*(syncIx-p)/f.fs);
    fitScore=abs(ref'*trials)./sqrt(max(nSync*sum(abs(trials).^2,1),eps));
    [bestScore,best]=max(fitScore);
    time=(index-p)/f.fs; z=(y(index+taps)*kernel(:,best)).*exp(-2i*pi*coarseHz(p)*time);
    known=[f.lead;f.sync;f.pilot];
    idx=f.syncAt-numel(f.lead)+(0:numel(known)-1).';
    % Average despread training symbols before unwrapping to limit noise slips.
    block=8; n=floor(numel(idx)/block)*block; idx=idx(1:n);
    despread=reshape(z(idx).*known(1:n),block,[]);
    t=mean(reshape(time(idx),block,[]),1);
    fit=polyfit(t,unwrap(angle(mean(despread,1))),1);
    z=z.*exp(-1i*fit(1)*time);
    off=(0:numel(f.pilot)-1).';
    h1=mean(z(f.firstPilot+off).*f.pilot); hEnd=mean(z(f.tailAt+off).*f.pilot);
    h2=mean(z(f.secondPilot+off).*conj(1i*f.pilot));
    % Track residual common rotation between the two channel-1 pilots.
    slope=angle(hEnd*conj(h1))/(f.tailAt-f.firstPilot);
    center=f.firstPilot+mean(off);
    h2=h2*exp(-1i*slope*(f.secondPilot-f.firstPilot));
    common=(h1+h2)/sqrt(2);
    if abs(common)<1e-12,continue;end
    payload=(f.dataAt:f.tailAt-1).';
    received=z(payload).*exp(-1i*slope*(payload-center));
    symbol=received/common;
    % Equiprobable bit pairs with synchronous paths and circular Gaussian noise.
    % Fit the four received means from the two pilots, then score against bits.
    labels=[0 0;0 1;1 0;1 1];
    signs=2*labels-1;
    means=signs(:,1)*h1+1i*signs(:,2)*h2;
    [~,nearest]=min(abs(received-means.').^2,[],2);
    % Ground truth enters only after acquisition, equalization and decisions.
    errors=([real(symbol)>0 imag(symbol)>0]~=f.bits);
    jointErrors=labels(nearest,:)~=f.bits;
    squaredError=sum(abs(symbol-f.target).^2);
    row=[p+offsets(best) bestScore coarseHz(p)+(fit(1)+slope*f.fs/f.sps)/(2*pi), ...
        (abs(h1)/max(abs(h2),eps))^2,angle(h2*conj(h1))*180/pi, ...
        numel(errors),nnz(errors),numel(symbol),nnz(any(errors,2)), ...
        squaredError,100*sqrt(squaredError/numel(symbol)),sum(errors,1), ...
        sum(jointErrors,1),nnz(any(jointErrors,2))];
    frames(end+1,:)=num2cell(row); %#ok<AGROW>
    points=[points;symbol]; %#ok<AGROW>
end
end
