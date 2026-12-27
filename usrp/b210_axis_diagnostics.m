function T=b210_axis_diagnostics(captureRoot)
% Replay complete frames with the original slicer and verify every error count.
root=fileparts(mfilename('fullpath'));
if nargin==0, captureRoot=fullfile(root,'captures'); end
files=dir(fullfile(captureRoot,'**','iq.mat'));
rows=cell(0,1);
for k=1:numel(files)
    folder=files(k).folder;
    s=load(fullfile(folder,'iq.mat'));
    if s.cfg.Source~="USRP-N2xx", continue; end
    if ~isfield(s.cfg,'PayloadSeed'),s.cfg.PayloadSeed=20261201;end
    f=b210_fixture(s.cfg.Mu,s.cfg.TxGain_dB,s.cfg.PayloadSeed);
    base=readtable(fullfile(folder,'summary.csv'));
    axisErrors=[0 0]; count=0;
    pilotRatios=[]; payloadRatios=[];
    x=[ones(size(f.bits,1),1),2*f.bits-1];
    for j=1:numel(s.lengths)
        if s.overflow(j) || s.lengths(j)==0, continue; end
        [v,p]=b210_decode(s.iq(1:s.lengths(j),j),f);
        frames=reshape(p,size(f.bits,1),[]);
        iErrors=sum((real(frames)>0)~=f.bits(:,1),1);
        qErrors=sum((imag(frames)>0)~=f.bits(:,2),1);
        assert(isequal((iErrors+qErrors).',v.BitErrors));
        axisErrors=axisErrors+[sum(iErrors),sum(qErrors)];
        count=count+numel(frames);
        % Retrospective fit to known payload labels, for a pilot consistency check.
        coef=x\frames;
        payloadRatios=[payloadRatios; (abs(coef(2,:))./abs(coef(3,:))).'.^2]; %#ok<AGROW>
        pilotRatios=[pilotRatios; v.EffectivePowerRatio]; %#ok<AGROW>
    end
    checked=base.BitErrors;
    if ismember('QuadrantIErrors',base.Properties.VariableNames)
        checked=base.QuadrantIErrors+base.QuadrantQErrors;
    end
    assert(2*count==base.Bits && sum(axisErrors)==checked);
    parts=split(string(folder),filesep);id=parts(end);
    rows{end+1,1}=table(string(id),s.cfg.Fixture,s.cfg.Mu,s.cfg.TxGain_dB,count, ...
        axisErrors(1),axisErrors(2),axisErrors(1)/count,axisErrors(2)/count, ...
        10*log10(median(pilotRatios)),10*log10(median(payloadRatios)), ...
        'VariableNames',{'Capture','Fixture','Mu','TxGain_dB','BitsPerAxis', ...
        'IErrors','QErrors','IBER','QBER','PilotRatio_dB','PayloadFitRatio_dB'}); %#ok<AGROW>
end
T=vertcat(rows{:});
end
