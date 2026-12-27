function T=b210_preflight(outdir)
% Software-only tests. The channel acts directly on synthetic complex samples.
arguments
    outdir (1,1) string = ""
end
s=RandStream('mt19937ar','Seed',60421);
labels=["balanced","balanced","balanced","extra-pad-tx2","extra-pad-tx2", ...
    "relative-phase","fractional-delay","lower-SNR"];
mus=[1 4 0.25 1 0.5 1 1 1];
g2=[1 1 1 1/sqrt(2) 1/sqrt(2) exp(1i*0.3) 1 1];
cfo=[0 1200 -2350 4300 -5500 830 1800 2100];
snr=[40 40 40 40 40 35 30 2];
rows=cell(numel(mus),1); displays=cell(1,5);
for j=1:numel(mus)
    f=b210_fixture(mus(j),50);
    w=repmat(double(f.wave)*[1;g2(j)],22,1);
    t=(0:numel(w)-1)';
    if labels(j)=="fractional-delay"
        w=interp1(t,w,t*1.00002+0.35,'pchip',0); % 20 ppm sample-rate error
    end
    w=w.*exp(1i*(0.83+2*pi*cfo(j)*t/f.fs));
    sigma=sqrt(mean(abs(w).^2)*10^(-snr(j)/10)/2);
    w=w+sigma*(randn(s,size(w))+1i*randn(s,size(w)));
    % Unaligned capture with a truncated frame on both boundaries.
    iq=w(138:end-83);
    [v,pts]=b210_decode(iq,f);
    assert(height(v)>=18 && height(v)<=20,'Acquisition count failed for %s.',labels(j));
    bits=sum(v.Bits);ber=sum(v.BitErrors)/bits;
    evm=100*sqrt(sum(v.ErrorEnergy)/sum(v.Symbols));
    assert(abs(median(v.CarrierHz)-cfo(j))<180);
    rows{j}=table("synthetic-IQ",labels(j),mus(j),snr(j),cfo(j),height(v),bits, ...
        sum(v.BitErrors),ber,evm,median(v.EffectivePowerRatio),'VariableNames', ...
        {'Source','Case','Mu','SampleSNR_dB','InjectedCFO_Hz','LockedFrames','Bits', ...
        'BitErrors','BER','EVMpct','MeasuredTestSignalPowerRatio'});
    if j<=5,displays{j}=pts;end
end
T=vertcat(rows{:});
assert(T.BER(1)==0 && T.EVMpct(1)<3);
assert(all(abs(T.EVMpct(2:3)-100/3)<3));
assert(T.EVMpct(5)<3 && T.EVMpct(5)<T.EVMpct(4)/3);
assert(T.BER(7)==0 && T.EVMpct(7)<10 && T.BitErrors(8)>0, ...
    'Fractional-delay EVM %.3f%%, BER %.4g, noisy-case errors %d.',T.EVMpct(7),T.BER(7),T.BitErrors(8));
f=b210_fixture(1,50); other=b210_fixture(4,50);
wrongGain=b210_fixture(1,51);
same=repmat(double(f.wave)*[1;1],4,1);
assert(isempty(b210_decode(same,other)) && isempty(b210_decode(same,wrongGain)));
noise=randn(s,32768,1)+1i*randn(s,32768,1);
% A rotated, weaker TX2 makes some quadrant decisions ambiguous. Pilot
% centroids recover its bits without access to the transmitted payload labels.
mixed=repmat(double(f.wave)*[1;0.55*exp(1i*1.32)],8,1);
v=b210_decode(mixed,f);
assert(sum(v.BitErrors)>0 && sum(v.JointIErrors+v.JointQErrors)==0);
blind=f;blind.bits=1-f.bits;
vBlind=b210_decode(mixed,blind);
assert(isequal(v.SyncSample,vBlind.SyncSample) && ...
    sum(vBlind.JointIErrors+vBlind.JointQErrors)==sum(vBlind.Bits));
assert(isempty(b210_decode(noise,f)) && isempty(b210_decode(zeros(32768,1),f)));
assert(isempty(b210_decode(f.wave(1:200,1),f)));
if strlength(outdir)>0
    if ~isfolder(outdir),mkdir(outdir);end
    writetable(T,fullfile(outdir,'synthetic_preflight.csv'));
    fig=figure('Visible','off','Position',[50 50 1000 675],'Theme','light');
    closeFig=onCleanup(@() close(fig));
    t=tiledlayout(fig,2,2,'TileSpacing','compact');title(t,'Synthetic I/Q preflight  |  No radio connected');
    for i=[1 2 3 5]
        ax=nexttile(t);z=displays{i};
        plot(ax,real(z(1:2048)),imag(z(1:2048)),'.','Color',[.05 .52 .50]);hold(ax,'on');
        q=unique(f.target);plot(ax,real(q),imag(q),'k+','MarkerSize',9);
        if i==1
            key=legend(ax,{'Decoded test symbols','Ideal QPSK'},'Orientation','horizontal');
            key.Layout.Tile='south';
        end
        axis(ax,'equal');axis(ax,[-1.25 1.25 -1.25 1.25]);grid(ax,'on');
        xlabel(ax,'In-phase');ylabel(ax,'Quadrature');
        title(ax,sprintf('%s, mu = %g, EVM %.1f%%',labels(i),mus(i),T.EVMpct(i)));
    end
    exportgraphics(fig,fullfile(outdir,'synthetic_constellations.png'),'Resolution',140);
end
disp(T);
end
