function [summary,folder]=uhd_bench_capture(executable,batch,txSerial,rxIP,rxSerial,mu,gain,fixture,payloadSeed,timed)
% Capture the project's public two-channel test frame with native UHD.
arguments
    executable (1,1) string
    batch (1,1) string
    txSerial (1,1) string
    rxIP (1,1) string
    rxSerial (1,1) string
    mu (1,1) double
    gain (1,1) double
    fixture (1,1) string {mustBeMember(fixture,["ota-fixed","ota-pad-tx2","ota-digital-3db-tx2","ota-tx1-only","ota-tx2-only","ota-muted"])}
    payloadSeed (1,1) double = 20261201
    timed (1,1) logical = true
end
assert(isfile(executable) && matches(txSerial,alphanumericsPattern) && ...
    matches(rxIP,digitsPattern+"."+digitsPattern+"."+digitsPattern+"."+digitsPattern));
f=b210_fixture(mu,gain,payloadSeed);
if ~isfolder(batch),mkdir(batch);end
[~,id]=fileparts(tempname(batch));
folder=fullfile(batch,sprintf('rx_%s_mu%g_g%d_%s',fixture,mu,gain,id));
mkdir(folder);
cfg=struct('Source',"USRP-N2xx",'Role',"rx",'Serial',rxSerial,'TxSerial',txSerial, ...
    'IPAddress',rxIP,'Fixture',fixture,'Mu',mu,'TxGain_dB',gain,'RxGain_dB',25, ...
    'Carrier_Hz',f.fc,'SampleRate_Hz',f.fs,'StartedUTC',datetime('now','TimeZone','UTC'));
fid=fopen(fullfile(folder,'tx.f32'),'wb');
cfg.Tx2DigitalLoss_dB=0;
cfg.PayloadSeed=payloadSeed;
if fixture=="ota-digital-3db-tx2"
    cfg.Tx2DigitalLoss_dB=3;
    f.wave(:,2)=f.wave(:,2)*10^(-cfg.Tx2DigitalLoss_dB/20);
elseif fixture=="ota-tx1-only" || fixture=="ota-tx2-only"
    probe=sum(f.wave,2);
    f.wave(:)=0;
    f.wave(:,1+(fixture=="ota-tx2-only"))=probe;
elseif fixture=="ota-muted"
    f.wave(:)=0;
end
wave=f.wave(:);
assert(fwrite(fid,[real(wave).';imag(wave).'],'single')==2*numel(wave));
fclose(fid);
old=pwd; restore=onCleanup(@() cd(old));
cd(folder);
extra="";
if ~timed, extra=" --untimed-control"; end
cmd=sprintf('"%s" %s %s %d %.0f%s > uhd.log 2>&1',executable,txSerial,rxIP,gain,f.fc,extra);
status=system(cmd);
if status~=0
    error('uhd:transport','Capture failed (%d). %s',status,fileread('uhd.log'));
end
cfg.TimedTxStart=contains(fileread('uhd.log'),'TX timed start=');
fid=fopen('rx.f32','rb'); raw=fread(fid,[2,Inf],'single=>single'); fclose(fid);
assert(size(raw,2)==16*32768);
iq=reshape(complex(raw(1,:),raw(2,:)),32768,16);
lengths=repmat(32768,16,1); overflow=false(16,1); % native transport rejects any discontinuity
save('iq.mat','cfg','iq','lengths','overflow');
cd(old); clear restore
if cfg.TimedTxStart~=timed
    error('uhd:timingMode','TX timing differs from the request. Rebuild uhd_capture.c. Raw I/Q saved in %s.',folder);
end
summary=b210_analyze_capture(fullfile(folder,'iq.mat'));
end
