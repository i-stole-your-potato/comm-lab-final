function [ber,control,feasibility,floorCI] = run_theory_lab(blocks,outputFolder)
% Recompute the report validation with base MATLAB. Short runs return tables.
arguments
    blocks (1,1) double {mustBeInteger,mustBeGreaterThan(blocks,1)} = 10000
    outputFolder (1,1) string = ""
end
base=fullfile(fileparts(mfilename('fullpath')),'results');
core=readtable(fullfile(base,'core.csv'),'TextType','string');
sens=readtable(fullfile(base,'pc_sensitivity.csv'),'TextType','string');
fixed=core(core.Method=="PC-GCC" & core.SNR==15,:);
names={'NMSE','Attempts','Available','Feasible','FeasibleLo','FeasibleHi'};
feasibility=[fixed(:,names);sens(sens.Method=="PC-GCC",names)];
feasibility.Filter=[repmat("first",height(fixed),1);sens.PCFilter(sens.Method=="PC-GCC")];
feasibility.Delta=[repmat(0.3,height(fixed),1);sens.PCImbalance(sens.Method=="PC-GCC")];
feasibility.Theory=asin(feasibility.Delta)/(2*pi);
feasibility.Theory(feasibility.Filter~="first")=NaN;

c=gcc_config(); c.blocks=blocks; c.snr=15;
c.berCheckSNR=[5:5:25 35 45 60 Inf];
ber=table(); control=table(); floorCI=table();
for nmse=[-Inf -20 -10 0]
    c.nmse=nmse; c.pcFilter="first"; c.fcFilter="eigen";
    fprintf('Theory check: NMSE %g dB, %d blocks\n',nmse,blocks);
    [standard,~,~,d]=gcc_sim(c);
    for m=1:2
        name=standard.Method(m+1); bits=d.bits(:,m);
        observed=d.errors(:,:,m); expected=d.expected(:,:,m);
        assert(sum(bits)>0,'Increase the number of blocks for a conditional estimate.');
        sim=sum(observed,1)/sum(bits); pred=sum(expected,1)/sum(bits);
        % Linearized paired ratio interval, with the fading block as the cluster.
        gap=sim-pred;
        se=std(observed-expected-bits.*gap,0,1)/(sqrt(blocks)*mean(bits));
        k=numel(d.snr);
        addition=table(repmat(name,k,1),repmat(nmse,k,1),d.snr(:), ...
            repmat(blocks,k,1),repmat(sum(bits),k,1),sum(observed,1).',sim.',pred.', ...
            gap.',(gap-1.96*se).',(gap+1.96*se).','VariableNames', ...
            {'Method','NMSE','SNR','Blocks','FeasibleBits','Errors','SimBER','TheoryBER', ...
            'Difference','DifferenceLo','DifferenceHi'});
        ber=[ber;addition]; %#ok<AGROW>
        if isfinite(nmse)
            zeroNoise=isinf(d.snr);
            limits=bootstrapFloor(bits,observed(:,zeroNoise),expected(:,zeroNoise));
            limits=[addition(zeroNoise,{'Method','NMSE','Blocks','FeasibleBits','Errors', ...
                'SimBER','TheoryBER','Difference'}),limits];
            floorCI=[floorCI;limits]; %#ok<AGROW>
        end
        if blocks==10000
            old=sortrows(core(core.Method==name & core.NMSE==nmse,:),'SNR');
            assert(isequal(old.Available*2,addition.FeasibleBits(1:5)) && ...
                isequal(old.CarolBitErrors,addition.Errors(1:5)), ...
                'Original core.csv counts did not replay.');
        end
    end
    if nmse==-Inf || nmse==-10
        % Same seed replays channels, data and noise. Cross the two filters
        % so each common-filter pair can be read against the original run.
        c.pcFilter="eigen"; c.fcFilter="first"; crossed=gcc_sim(c);
        selected={'Method','SNR','NMSE','Blocks','Attempts','Available','Feasible', ...
            'FeasibleLo','FeasibleHi','CarolBitErrors','CarolBER','DeliveryFail'};
        paired=[standard(2,selected);crossed(3,selected);crossed(2,selected);standard(3,selected)];
        paired.Combiner=["first";"first";"eigen";"eigen"];
        control=[control;paired]; %#ok<AGROW>
    end
end
if strlength(outputFolder)>0
    if ~isfolder(outputFolder),mkdir(outputFolder);end
    writetable(ber,fullfile(outputFolder,'ber_theory.csv'));
    writetable(control,fullfile(outputFolder,'combiner_control.csv'));
    writetable(feasibility,fullfile(outputFolder,'pc_feasibility_theory.csv'));
    writetable(floorCI,fullfile(outputFolder,'ber_floor_bootstrap.csv'));
end
end

function limits=bootstrapFloor(bits,errors,expected)
% Keep a block's denominators, observed errors and expected errors paired.
% Include blocks with no feasible symbols in the original sampling frame.
seed=20261202; repeats=2000; n=numel(bits);
stream=RandStream('mt19937ar','Seed',seed);
rates=nan(repeats,2);
for k=1:repeats
    index=randi(stream,n,n,1);
    totalBits=sum(bits(index));
    if totalBits>0
        actual=sum(errors(index));
        rates(k,:)=[actual,actual-sum(expected(index))]/totalBits;
    end
end
valid=all(isfinite(rates),2);
bounds=nan(2);
if any(valid)
    bounds=prctile(rates(valid,:),[2.5 97.5],1);
end
limits=table(seed,repeats,nnz(valid),bounds(1,1),bounds(2,1),bounds(1,2),bounds(2,2), ...
    'VariableNames',{'BootstrapSeed','Replicates','ValidReplicates','SimBERLo','SimBERHi', ...
    'DifferenceLo','DifferenceHi'});
end
