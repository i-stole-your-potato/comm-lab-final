function app=gcc_demo(visible)
% Launch with gcc_demo. Run a new batch after changing the controls.
if nargin<1,visible='on';end
fig=uifigure('Name','GCC Performance Simulator','Position',[60 70 1080 650], ...
    'Color',[0.97 0.98 0.99],'Visible',visible);
layout=uigridlayout(fig,[5 1],'RowHeight',{45,72,'1x',80,25},'Padding',[18 12 18 10]);
uilabel(layout,'Text','GCC Performance Simulator','FontSize',26,'FontWeight','bold');
controls=uigridlayout(layout,[2 8],'RowHeight',{20,29}, ...
    'ColumnWidth',{'1.3x','1x','1x','1x','1x','1x','1.1x','1.4x'},'Padding',0);
for name=["Method","SNR (dB)","CSI NMSE (dB)","Correlation","Antennas","Blocks","Seed",""]
    uilabel(controls,'Text',name);
end
method=uidropdown(controls,'Items',{'No-GCC','PC-GCC','FC-GCC','CSIR only'},'Value','FC-GCC');
snr=uidropdown(controls,'Items',{'5','10','15','20','25'},'Value','15');
nmse=uidropdown(controls,'Items',{'Ideal','-40','-30','-20','-10','0'});
rho=uidropdown(controls,'Items',{'0','0.5','0.9'});
ant=uidropdown(controls,'Items',{'2','4'});
blocks=uieditfield(controls,'numeric','Limits',[2 10000],'RoundFractionalValues','on','Value',200);
seed=uieditfield(controls,'numeric','Limits',[0 2^32-1],'RoundFractionalValues','on', ...
    'ValueDisplayFormat','%.0f','Value',20261201);
run=uibutton(controls,'Text','Run simulation','ButtonPushedFcn',@(~,~) refresh());
plots=uigridlayout(layout,[1 3],'Padding',0,'ColumnWidth',{'1x','1x','1x'});
axB=uiaxes(plots); axC=uiaxes(plots); axP=uiaxes(plots);
metrics=uilabel(layout,'FontSize',17,'WordWrap','on');
progress=uilabel(layout,'FontSize',13);
savedAnt=ant.Value;
method.ValueChangedFcn=@(~,~) updateAntennas();
app=struct('figure',fig,'setCase',@setCase,'run',@refresh);
refresh();
    function setCase(m,s,e,r,n,b,sd)
        method.Value=char(m); snr.Value=num2str(s);
        if isinf(e),nmse.Value='Ideal';else,nmse.Value=num2str(e);end
        rho.Value=num2str(r); ant.Value=num2str(n); blocks.Value=b; seed.Value=sd;
        refresh();
    end
    function updateAntennas()
        if strcmp(method.Value,'CSIR only')
            if ~strcmp(ant.Value,'2 TX / 1 RX')
                savedAnt=ant.Value;
                ant.Items={'2','4','2 TX / 1 RX'};
                ant.Value='2 TX / 1 RX';
            end
            ant.Enable='off';
        else
            if strcmp(ant.Value,'2 TX / 1 RX'),ant.Value=savedAnt;end
            ant.Items={'2','4'};
            ant.Enable='on';
        end
    end
    function refresh()
        updateAntennas();
        run.Enable='off'; cleanup=onCleanup(@() set(run,'Enable','on'));
        progress.Text='Generating independent channel blocks ...';drawnow;
        c=gcc_config(); c.snr=str2double(snr.Value); c.rho=str2double(rho.Value);
        if ~strcmp(method.Value,'CSIR only'),c.antennas=str2double(ant.Value);end
        c.blocks=blocks.Value; c.seed=seed.Value;
        if strcmp(nmse.Value,'Ideal'),c.nmse=-Inf;else,c.nmse=str2double(nmse.Value);end
        if strcmp(method.Value,'CSIR only')
            timer=tic; [t,s]=csir_only(c);
            lim=max(1.2,1.15*max(abs([s.rx,s.centers.'])));
            clouds(axB,s.target,[],'TX: intended I/Q pairs',1.3);
            clouds(axC,s.rx,s.target,'RX1: estimated centers (+)',lim);
            hold(axC,'on');
            plot(axC,real(s.centers),imag(s.centers),'+','Color',[.95 .49 .06],'LineWidth',2,'MarkerSize',12);
            hold(axC,'off');
            cla(axP,'reset');
            bar(axP,100*[t.QuadrantBER t.QuadrantSER;t.JointBER t.JointSER]);
            xticks(axP,[1 2]);xticklabels(axP,{'Quadrant','Joint'});
            ylabel(axP,'Errors (%)');title(axP,'All blocks');grid(axP,'on');
            legend(axP,{'BER','SER'},'Location','best');
            metrics.Text=sprintf(['2 TX / 1 RX    |    Quadrant BER %.4f%%    |    Joint BER %.4f%%    |    Joint SER %.4f%%\n' ...
                'Direct I/Q payload, no Bob stream or GCC feasibility test. NMSE applies to RX only.'], ...
                100*t.QuadrantBER,100*t.JointBER,100*t.JointSER);
            progress.Text=sprintf('First block shown. All %d symbols scored. Same samples for both detectors. %.2f s',t.Symbols,toc(timer));
            drawnow; return
        end
        legend(axP,'off');cla(axP,'reset');
        timer=tic; [T,R,S]=gcc_sim(c); elapsed=toc(timer);
        m=find(R.methods==string(method.Value)); use=S.method==m; row=T(m,:);
        clouds(axB,S.bob(use),[],'Bob: strongest stream',2.4);
        clouds(axC,S.carol(use),S.target(use),'Carol: generated targets',3);
        cla(axP); bar(axP,R.phaseEdges(1:end-1)+2.5,100*R.phaseCounts(:,m)/max(1,sum(R.phaseCounts(:,m))), ...
            1,'FaceColor',[0.05 .50 .48],'EdgeColor','none');
        xlim(axP,[-180 180]); xlabel(axP,'Phase error (degrees)');ylabel(axP,'Generated symbols (%)');
        title(axP,'Noise-free phase error');grid(axP,'on');
        if m==1
            metrics.Text=sprintf('Bob BER %.4f     |     Bob correct bits/use %.3f     |     Two original data streams',row.BobBER,row.BobCorrectBits);
            text(axC,0,0,'No Carol target','HorizontalAlignment','center');
        else
            metrics.Text=sprintf(['Carol conditional BER %.4f     |     Feasible %.2f%%     |     Delivery failure %.2f%%\n' ...
                'Bob retained BER %.4f     |     Correct original bits/use %.3f     |     Active original streams %d'], ...
                row.CarolBER,100*row.Feasible,100*row.DeliveryFail,row.BobBER,row.BobCorrectBits,row.EffectiveStreams);
        end
        progress.Text=sprintf('%s   /   %d blocks × %d symbols   /   %d attempts   /   %.2f s   /   Scatter uses up to 48 blocks; colors identify target quadrants.', ...
            row.Method,c.blocks,c.symbols,row.Attempts,elapsed);drawnow;
    end
end
function clouds(ax,z,key,label,lim)
cla(ax);
if isempty(key)
    scatter(ax,real(z),imag(z),7,[.21 .39 .62],'filled','MarkerFaceAlpha',0.25);
else
    group=1+(real(key)>0)+2*(imag(key)>0);
    scatter(ax,real(z),imag(z),8,group,'filled','MarkerFaceAlpha',0.46);
    colormap(ax,[.07 .53 .52;.78 .35 .16;.25 .38 .69;.57 .3 .58]);clim(ax,[1 4]);
end
axis(ax,'square');xlim(ax,[-lim lim]);ylim(ax,[-lim lim]);grid(ax,'on');
xlabel(ax,'In-phase');ylabel(ax,'Quadrature');title(ax,label);
end
