function b210_timing_constellation
% Display equal-sized samples from the first paired validation trial.
root=fileparts(mfilename('fullpath'));
fig=figure('Visible','off','Position',[50 50 1040 425],'Theme','light');
cleanup=onCleanup(@() close(fig));
layout=tiledlayout(fig,1,2,'TileSpacing','compact','Padding','compact');
colors=[.13 .38 .65;.83 .35 .10;.13 .60 .41;.56 .29 .65];
for mode=["untimed","timed"]
    files=dir(fullfile(root,'captures','timing_repair','validation','pair01',mode,'rx_*','iq.mat'));
    assert(isscalar(files)); s=load(fullfile(files.folder,files.name));
    f=b210_fixture(s.cfg.Mu,s.cfg.TxGain_dB,s.cfg.PayloadSeed);
    assert(~s.overflow(1));
    [v,p]=b210_decode(s.iq(1:s.lengths(1),1),f);
    assert(height(v)>=8); p=p(1:8*256);
    labels=repmat(2*f.bits(:,1)+f.bits(:,2),8,1);
    ax=nexttile(layout); hold(ax,'on');
    for j=0:3
        q=p(labels==j);
        scatter(ax,real(q),imag(q),8,colors(j+1,:),'filled','MarkerFaceAlpha',.48);
    end
    axis(ax,'equal'); xlim(ax,[-2.5 2.5]); ylim(ax,[-2.5 2.5]); grid(ax,'on');
    assert(all(abs(real(p))<2.5 & abs(imag(p))<2.5));
    xlabel(ax,'In-phase'); ylabel(ax,'Quadrature'); ax.FontSize=12;
    if mode=="timed", title(ax,'Common hardware start'); else, title(ax,'Untimed start'); end
end
lg=legend(ax,{'00','01','10','11'},'Orientation','horizontal'); lg.Layout.Tile='south';
lg.Title.String='Transmitted I,Q bits';
exportgraphics(fig,fullfile(root,'results','ota_20261208','timing','paired_constellation.png'),'Resolution',150);
end
