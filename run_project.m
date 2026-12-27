function run_project()
% Run from GCC_Final. Each MAT contains the per-block sufficient statistics.
base=fileparts(mfilename('fullpath')); out=fullfile(base,'results');
if ~isfolder(out),mkdir(out);end
c=gcc_config(); grid=[-Inf -40 -30 -20 -10 0];
main=cell(size(grid));
for j=1:numel(grid)
    c.nmse=grid(j); tag=sprintf('grid_%02d',j);
    main{j}=runCase(c,out,tag);
end
writetable(vertcat(main{:}),fullfile(out,'core.csv'));
c.nmse=-10; c.snr=15; panels={};
for n=[2 4]
    for rho=[0 0.5 0.9]
        c.antennas=n; c.rho=rho;
        panels{end+1}=runCase(c,out,sprintf('corr_n%d_r%d',n,round(10*rho))); %#ok<AGROW>
    end
end
writetable(vertcat(panels{:}),fullfile(out,'correlation.csv'));
c=gcc_config(); c.snr=15; c.fixedGeometry=true;
observer=runCase(c,out,'observer'); writetable(observer,fullfile(out,'observer.csv'));
c=gcc_config(); c.snr=15;
c.pcImbalance=1; loose=runCase(c,out,'pc_unrestricted');
c.pcImbalance=0.3; c.pcFilter="matchedSum"; matched=runCase(c,out,'pc_matched');
loose.PCFilter=repmat("first",height(loose),1); loose.PCImbalance=ones(height(loose),1);
matched.PCFilter=repmat("matchedSum",height(matched),1); matched.PCImbalance=0.3*ones(height(matched),1);
writetable([loose;matched],fullfile(out,'pc_sensitivity.csv'));
c=gcc_config(); c.snr=25; c.blocks=50000;
extra=runCase(c,out,'high_snr'); writetable(extra,fullfile(out,'high_snr.csv'));
run_theory_lab(10000,out);
fid=fopen(fullfile(out,'run_info.txt'),'w');
fprintf(fid,'MATLAB %s\nSeed %d\nCore blocks 10000\n25 dB precision check %d blocks\nSymbols/block %d\n', ...
    version,c.seed,c.blocks,c.symbols); fclose(fid);
end
function T=runCase(c,out,tag)
fprintf('%s: %d blocks ... ',tag,c.blocks); timer=tic;
[T,raw,sample]=gcc_sim(c);
save(fullfile(out,[tag '.mat']),'raw','sample','-v7');
fprintf('%.1f s\n',toc(timer));
end
