function out=gcc_usrp_plot(captures)
% No argument: original eight-pair simulation. A demo output directory:
% only the single, completed timed RF capture in that specific run.
base=fileparts(mfilename('fullpath'));
if nargin==0,captures=fullfile(base,'usrp','captures');end
c=gcc_config(); c.snr=15; c.nmse=-10;
singleRun=~isfolder(fullfile(captures,'timing_repair','validation'));
if singleRun
    f=dir(fullfile(captures,'timed','rx_ota-fixed_mu1_g20_*','frames.csv'));
    assert(isscalar(f),'Expected exactly one timed RF capture in %s',captures);
    folder=f.folder;
    meta=load(fullfile(folder,'iq.mat'),'cfg','overflow');
    cfg=meta.cfg;
    assert(cfg.TimedTxStart && cfg.Mu==1 && cfg.Fixture=="ota-fixed" && ...
        ~any(meta.overflow(:)),'Expected a continuous timed equal-power capture.');
    A=readtable(fullfile(folder,f.name));
    stat=readtable(fullfile(folder,'summary.csv'));
    assert(height(stat)==1 && stat.LockedFrames==height(A) && stat.Bits>0 && ...
        stat.OverrunReads==0 && stat.ClipFraction==0,'Check lock, clipping and overruns.');
    valid=find(isfinite(A.EffectivePowerRatio) & A.EffectivePowerRatio>0 & ...
        isfinite(A.RelativePhaseDeg));
    assert(numel(valid)>=2,'Need at least two locked frames with valid pilots.');
    c.blocks=min(48,numel(valid));
    ix=valid(round(linspace(1,numel(valid),c.blocks)));
    pilots=A(ix,{'ReadIndex','SyncSample','EffectivePowerRatio','RelativePhaseDeg'});
    pilots.Frame=ix(:);
    stamp=char(cfg.StartedUTC,'yyyy-MM-dd HH:mm:ss');
    caption=sprintf('Hybrid simulation  |  Timed pilots from %s UTC',stamp);
    fprintf('Using %d of %d frames from %s\n',c.blocks,height(A),folder);
    fprintf('TX %s / RX %s | median power ratio %.2f dB | circular mean phase %.2f deg\n', ...
        cfg.TxSerial,cfg.Serial,median(10*log10(pilots.EffectivePowerRatio)), ...
        rad2deg(angle(mean(exp(1i*deg2rad(pilots.RelativePhaseDeg))))));
    out=fullfile(base,'figures','02_hybrid_live.png');
else
    c.blocks=48;
    pilots=table;
    for k=1:8
        f=dir(fullfile(captures,'timing_repair','validation',sprintf('pair%02d',k),'timed','rx_ota-fixed_mu1_g20_*','frames.csv'));
        assert(isscalar(f),'Need one timed capture for pair %d under %s',k,captures);
        A=readtable(fullfile(f.folder,f.name));
        assert(height(A)>=6);
        ix=round(linspace(1,height(A),6));
        pilots=[pilots; A(ix,{'EffectivePowerRatio','RelativePhaseDeg'})]; %#ok<AGROW>
    end
    caption='Hybrid simulation | USRP pilot ratios + simulated channels';
    out=fullfile(base,'figures','02_hybrid_usrp.png');
end
% Recover h2/h1 using TX1 as phase reference, with mean power one.
r=exp(1i*deg2rad(pilots.RelativePhaseDeg))./sqrt(pilots.EffectivePowerRatio);
H=[ones(c.blocks,1),r].*sqrt(2./(1+abs(r).^2));
assert(all(isfinite(H),'all'));
c.carolReferenceRows=H;
[~,~,s]=gcc_sim(c);
fig=figure('Color','w','Position',[70 60 960 780],'Theme','light','Name','GCC hybrid');
tl=tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
title(tl,caption,'FontSize',15);
subtitle(tl,'Carol RX1: normalized pilot ratios   /   Bob and Carol RX2: simulated   /   nominal SNR 15 dB, NMSE -10 dB');
methods=["PC-GCC","FC-GCC"]; colors=[.75 .31 .14;0 .5 .5];
for m=1:2
    mask=s.method==m+1;
    for who=["Bob","Carol"]
        a=nexttile(tl);
        if who=="Bob"
            v=s.bob(mask);color=colors(m,:);
        else
            v=s.carol(mask);t=s.target(mask);
            color=double(real(t(:))>0)+2*double(imag(t(:))>0);
        end
        scatter(a,real(v),imag(v),10,color,'filled','MarkerFaceAlpha',.46);
        axis(a,'equal');xlim(a,[-2.5 2.5]);ylim(a,[-2.5 2.5]);grid(a,'on');
        xlabel(a,'In-phase');ylabel(a,'Quadrature');
        title(a,sprintf('%s  /  %s   (%d symbols)',methods(m),who,nnz(isfinite(v))));
    end
end
if ~isfolder(fileparts(out)),mkdir(fileparts(out));end
exportgraphics(fig,out,'Resolution',170);
if singleRun
    copyfile(out,fullfile(captures,'hybrid.png'));
    save(fullfile(captures,'hybrid.mat'),'cfg','c','pilots','s','folder');
    copyfile(fullfile(captures,'hybrid.mat'),fullfile(base,'figures','02_hybrid_live.mat'));
end
fprintf('Hybrid plot: %s\n',out);
end
