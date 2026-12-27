function T=b210_gain_sweep(fixture,rxSerial,rxGain,folder)
% Pool bit counts for one physical fixture, carrier, RX serial and RX gain.
arguments
    fixture (1,1) string {mustBeMember(fixture,["balanced","extra-pad-tx2","ota-fixed","ota-pad-tx2"])}
    rxSerial (1,1) string
    rxGain (1,1) double
    folder (1,1) string = fullfile(fileparts(mfilename('fullpath')),'captures')
end
files=dir(fullfile(folder,'rx_*','summary.csv'));rows=table();
for k=1:numel(files)
    opt=detectImportOptions(fullfile(files(k).folder,files(k).name),'TextType','string');
    opt=setvartype(opt,'RxSerial','string');
    v=readtable(fullfile(files(k).folder,files(k).name),opt);
    if any(v.Source==["USRP-B210","USRP-N2xx"]) && v.RxSerial==rxSerial && v.Fixture==fixture && ...
            v.RxGain_dB==rxGain && v.Carrier_Hz==915e6
        rows=[rows;v]; %#ok<AGROW>
    end
end
if isempty(rows),error('b210:noMeasurements','No matching hardware capture summaries.');end
[group,mu,gain]=findgroups(rows.Mu,rows.TxGain_dB);
bits=splitapply(@sum,rows.Bits,group); errors=splitapply(@sum,rows.BitErrors,group);
runs=splitapply(@numel,rows.Bits,group);unlocked=splitapply(@sum,rows.Bits==0,group);
T=table(mu,gain,runs,unlocked,bits,errors,errors./bits,'VariableNames', ...
    {'Mu','TxGain_dB','Runs','NoLockRuns','Bits','BitErrors','BER'});
prefix=fullfile(folder,sprintf('gain_sweep_%s_%s_rx%g',fixture,rxSerial,rxGain));
writetable(T,prefix+".csv");
fig=figure('Visible','off','Theme','light');closeFig=onCleanup(@() close(fig));hold on;
for m=unique(mu).'
    g=T(T.Mu==m,:);plot(g.TxGain_dB,g.BER,'-o','DisplayName',sprintf('mu = %g',m));
end
grid on;legend('Location','best');xlabel('TX gain setting (dB)');ylabel('BER of locked test frames');
title(sprintf('USRP: %s, RX gain %g dB',fixture,rxGain));exportgraphics(fig,prefix+".png");
end
