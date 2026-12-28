function [T,work]=usrp_demo(mode,tx,ip,rx)
% usrp_demo replays pair01. Only explicit "live" transmits at 915 MHz.
arguments
    mode (1,1) string {mustBeMember(mode,["replay","live"])} = "replay"
    tx (1,1) string = ""
    ip (1,1) string = ""
    rx (1,1) string = ""
end
root=fileparts(mfilename('fullpath'));
if mode=="live",addpath(fileparts(root));end
work=tempname; mkdir(work); fprintf('Output: %s\n',work);
if mode=="replay"
    base=fullfile(root,'captures');
    pair=fullfile('timing_repair','validation','pair01');
    if ~isfolder(fullfile(base,pair))
        archive=fullfile(root,'..','..','USRP_IQ_Captures.zip');
        assert(isfile(archive),'Missing USRP_IQ_Captures.zip');
        base=fullfile(tempdir,'gcc_iq_demo','GCC_Final','usrp','captures');
        if ~isfolder(fullfile(base,pair))
            unzip(archive,fullfile(tempdir,'gcc_iq_demo'));
        end
    end
else
    assert(all(strlength([tx ip rx])>0),'Supply TX serial, RX IP and RX serial.');
    setenv('PATH',['C:\Program Files\UHD\bin;' getenv('PATH')]);
    exe=fullfile(tempdir,'uhd_gcc_timed.exe');
    assert(isfile(exe),'Build uhd_gcc_timed.exe first.');
    disp('Live RF: 915 MHz, TX gain 20 dB. Check approved setup and antennas.');
    assert(strcmp(input('Type TX to transmit twice: ','s'),'TX'),'Cancelled');
end
names=["untimed";"timed"]; data=zeros(2,4);
for k=1:2
    batch=fullfile(work,names(k));
    if mode=="live"
        [s,folder]=uhd_bench_capture(exe,batch,tx,ip,rx,1,20,"ota-fixed",81031,k==2);
    else
        f=dir(fullfile(base,pair,names(k),'rx_*','iq.mat'));
        assert(isscalar(f),'Missing or duplicate IQ file.');
        folder=batch; mkdir(folder);
        path=fullfile(folder,'iq.mat');
        copyfile(fullfile(f.folder,f.name),path);
        s=b210_analyze_capture(path);
    end
    assert(s.Bits>0 && s.LockedFrames>0,'No locked frames. Check the link.');
    data(k,:)=[s.LockedFrames s.Bits 100*s.QuadrantBER 100*s.JointBER];
    imgs{k}=imread(fullfile(folder,'constellation.png'));
end
T=table(names,data(:,1),data(:,2),data(:,3),data(:,4),'VariableNames', ...
    {'Start','Frames','Bits','Quadrant_pct','Joint_pct'});
writetable(T,fullfile(work,'comparison.csv'));
figure('Name',char("USRP "+mode),'Color','w');
tiledlayout(1,2,'Padding','compact');
for k=1:2
    nexttile; image(imgs{k}); axis image off
    title(sprintf('%s | Quadrant %.4f%% | Joint %.4f%%',char(names(k)),data(k,3:4)));
end
if mode=="live"
    % Pass this invocation's unique directory. Never search for older runs.
    gcc_usrp_plot(work);
end
end
