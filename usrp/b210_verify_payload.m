function b210_verify_payload(batch)
% Replay paired captures twice; inverted labels must complement every axis count.
if nargin==0,batch=fullfile(fileparts(mfilename('fullpath')),'captures','timing_repair','validation');end
files=dir(fullfile(batch,'pair*','*','rx_ota-fixed_*','iq.mat'));
assert(numel(files)==16);
count=0;timedBits=0;timedErrors=0;
for k=1:numel(files)
    s=load(fullfile(files(k).folder,files(k).name));
    f=b210_fixture(s.cfg.Mu,s.cfg.TxGain_dB,s.cfg.PayloadSeed);
    flipped=f; flipped.bits=1-f.bits; flipped.target=-f.target;
    expected=readtable(fullfile(files(k).folder,'summary.csv'));
    bits=0;errors=0;
    for j=1:numel(s.lengths)
        if s.overflow(j) || ~s.lengths(j),continue;end
        iq=s.iq(1:s.lengths(j),j);
        [a,p]=b210_decode(iq,f);[b,q]=b210_decode(iq,flipped);
        assert(isequal(p,q) && isequal(a.SyncSample,b.SyncSample));
        assert(isequal(a.EffectivePowerRatio,b.EffectivePowerRatio) && ...
            isequal(a.RelativePhaseDeg,b.RelativePhaseDeg));
        for field=["IErrors","QErrors","JointIErrors","JointQErrors"]
            assert(all(a.(field)+b.(field)==a.Bits/2));
        end
        bits=bits+sum(a.Bits);errors=errors+sum(a.JointIErrors+a.JointQErrors);
        count=count+height(a);
    end
    assert(bits==expected.Bits && errors==expected.JointIErrors+expected.JointQErrors);
    if s.cfg.TimedTxStart,timedBits=timedBits+bits;timedErrors=timedErrors+errors;end
end
fprintf('Label audit passed: %d captures, %d frames. Timed joint BER: %d/%d = %.6f%%.\n', ...
    numel(files),count,timedErrors,timedBits,100*timedErrors/timedBits);
end
