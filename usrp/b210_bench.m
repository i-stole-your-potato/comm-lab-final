function output=b210_bench(role,deviceID,mu,txGain,fixture,rxGain)
% Two separate MATLAB sessions: start TX, then RX during its 45 s run.
arguments
    role (1,1) string {mustBeMember(role,["tx","rx"])}
    deviceID (1,1) string {mustBeNonzeroLengthText}
    mu (1,1) double = 1
    txGain (1,1) double = 50
    fixture (1,1) string {mustBeMember(fixture,["balanced","extra-pad-tx2","ota-fixed","ota-pad-tx2"])} = "balanced"
    rxGain (1,1) double {mustBeInRange(rxGain,0,76)} = 25
end
f=b210_fixture(mu,txGain);
device=findsdru(char(deviceID),StatusOnly=false);
if ~isscalar(device) || ~strcmpi(device.Status,'Success')
    error('b210:deviceMissing','Radio %s is unavailable. Check findsdru on this host.',deviceID);
end
factor=f.factor;
if strcmp(device.Platform,'B210')
    source="USRP-B210";
    args={'Platform','B210','SerialNum',device.SerialNum,'MasterClockRate',f.clock};
elseif role=="rx" && strcmp(device.Platform,'N200/N210/USRP2')
    mustBeInRange(rxGain,0,31.5); % NI-2920 WBX receiver
    source="USRP-N2xx";
    args={'Platform',device.Platform,'IPAddress',device.IPAddress};
    factor=100e6/f.fs;
else
    error('b210:platform','Unsupported %s radio for %s.',device.Platform,role);
end
args=[args,{'CenterFrequency',f.fc}];
cfg=struct('Source',source,'Role',role,'Serial',string(device.SerialNum),'IPAddress',string(device.IPAddress),'Fixture',fixture, ...
    'Mu',mu,'TxGain_dB',txGain,'RxGain_dB',rxGain,'Carrier_Hz',f.fc, ...
    'SampleRate_Hz',f.fs,'Matlab',string(version),'StartedUTC',datetime('now','TimeZone','UTC'));
root=fullfile(fileparts(mfilename('fullpath')),'captures');
if ~isfolder(root),mkdir(root);end
[~,id]=fileparts(tempname(root));
output=fullfile(root,char(role+"_"+id));mkdir(output);
if role=="tx"
    radio=comm.SDRuTransmitter(args{:},'ChannelMapping',[1 2],'Gain',txGain, ...
        'InterpolationFactor',f.factor,'TransportDataType','int16');
    cleanup=onCleanup(@() release(radio));
    chunk=repmat(f.wave,16,1); flags=zeros(0,1,'logical');
    t=tic; flags(1,1)=logical(radio(chunk)); % first setup can take several seconds
    fprintf('TX running at mu=%g, gain=%g dB. Start the matching RX now.\n',mu,txGain);
    live=tic;
    while toc(live)<45
        flags(end+1,1)=logical(radio(chunk)); %#ok<AGROW>
    end
    release(radio);
    cfg.Elapsed_s=toc(t);cfg.Batches=numel(flags);cfg.UnderrunFlags=nnz(flags);
    save(fullfile(output,'tx_log.mat'),'cfg','flags');
else
    count=16; sizePerRead=32768;
    radio=comm.SDRuReceiver(args{:},'ChannelMapping',1,'ReceiveAntennaPort','RX2', ...
        'Gain',rxGain,'DecimationFactor',factor,'TransportDataType','int16', ...
        'SamplesPerFrame',sizePerRead,'OutputDataType','single');
    cleanup=onCleanup(@() release(radio));
    iq=complex(zeros(sizePerRead,count,'single'));lengths=zeros(count,1);overflow=false(count,1);
    for j=1:count
        [z,n,over]=radio();lengths(j)=double(n);overflow(j)=logical(over);
        iq(1:n,j)=z(1:n);
    end
    release(radio);
    save(fullfile(output,'iq.mat'),'cfg','iq','lengths','overflow');
    b210_analyze_capture(fullfile(output,'iq.mat'));
end
fprintf('Saved %s\n',output);
end
