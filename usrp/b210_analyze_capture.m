function summary=b210_analyze_capture(file)
% Replay the saved hardware I/Q. Exclude reads marked discontinuous by UHD.
s=load(file,'cfg','iq','lengths','overflow');
if ~isfield(s.cfg,'PayloadSeed'),s.cfg.PayloadSeed=20261201;end
f=b210_fixture(s.cfg.Mu,s.cfg.TxGain_dB,s.cfg.PayloadSeed);
assert(any(s.cfg.Source==["USRP-B210","USRP-N2xx","synthetic-IQ"]) && s.cfg.Role=="rx");
folder=fileparts(file); [frames,points]=b210_decode([],f);
frames.ReadIndex=zeros(0,1); clip=0; cleanSamples=0;
for k=1:numel(s.lengths)
    if s.overflow(k) || s.lengths(k)==0,continue;end
    z=s.iq(1:s.lengths(k),k); cleanSamples=cleanSamples+numel(z);
    clip=clip+nnz(abs(real(z))>=0.999 | abs(imag(z))>=0.999);
    [v,p]=b210_decode(z,f);v.ReadIndex=repmat(k,height(v),1);
    frames=[frames;v];points=[points;p]; %#ok<AGROW>
end
frames.QuadrantIErrors=frames.IErrors;
frames.QuadrantQErrors=frames.QErrors;
frames.QuadrantSymbolErrors=frames.SymbolErrors;
detector="quadrant";
if isfield(s.cfg,'TimedTxStart') && s.cfg.TimedTxStart
    detector="pilot-joint";
    frames.IErrors=frames.JointIErrors;
    frames.QErrors=frames.JointQErrors;
    frames.BitErrors=frames.IErrors+frames.QErrors;
    frames.SymbolErrors=frames.JointSymbolErrors;
end
bits=sum(frames.Bits); errors=sum(frames.BitErrors); symbols=sum(frames.Symbols);
summary=table(s.cfg.Source,s.cfg.Fixture,s.cfg.Mu,s.cfg.TxGain_dB,s.cfg.RxGain_dB, ...
    height(frames),bits,errors,errors/bits,sum(frames.SymbolErrors)/symbols, ...
    100*sqrt(sum(frames.ErrorEnergy)/symbols),nnz(s.overflow),clip/cleanSamples, ...
    'VariableNames',{'Source','Fixture','Mu','TxGain_dB','RxGain_dB','LockedFrames', ...
    'Bits','BitErrors','BER','SER','EVMpct','OverrunReads','ClipFraction'});
summary.RxSerial=s.cfg.Serial;summary.Carrier_Hz=s.cfg.Carrier_Hz;
summary.Detector=detector;
summary.QuadrantIErrors=sum(frames.QuadrantIErrors);summary.QuadrantQErrors=sum(frames.QuadrantQErrors);
summary.QuadrantBER=(summary.QuadrantIErrors+summary.QuadrantQErrors)/bits;
summary.JointIErrors=sum(frames.JointIErrors);summary.JointQErrors=sum(frames.JointQErrors);
summary.JointBER=(summary.JointIErrors+summary.JointQErrors)/bits;
summary.JointSER=sum(frames.JointSymbolErrors)/symbols;
summary.Status="locked";
if bits==0,summary.Status="no-frame-lock";end
writetable(frames,fullfile(folder,'frames.csv')); writetable(summary,fullfile(folder,'summary.csv'));
plotFile=fullfile(folder,'constellation.png');
if ~isempty(points) || isfile(plotFile)
    fig=figure('Visible','off','Theme','light');closeFig=onCleanup(@() close(fig));
    if isempty(points)
        axis([0 1 0 1]);text(0.5,0.5,'No complete locked frames','HorizontalAlignment','center');
    else
        plot(real(points),imag(points),'.','Color',[0 .47 .47]);hold on;
        plot(real(f.target),imag(f.target),'k+');axis equal;grid on;
    end
    title(sprintf('%s: %s, power ratio %g',s.cfg.Source,s.cfg.Fixture,s.cfg.Mu));
    xlabel('In-phase');ylabel('Quadrature');exportgraphics(fig,plotFile);
end
disp(summary);
end
