function export_measured_iq(captures,out)
% Re-decode all eight pairs using the same receiver as the hardware demo.
here=fileparts(mfilename('fullpath'));
addpath(fileparts(here));
if nargin<1,captures=fullfile(fileparts(here),'captures');end
if nargin<2,out=fullfile(here,'measured.mat');end
modes=["untimed","timed"];
n=0;
for k=1:8
    for m=1:2
        pat=fullfile(captures,'timing_repair','validation',sprintf('pair%02d',k),modes(m),'rx_*','iq.mat');
        src=dir(pat); assert(isscalar(src),'Expected one capture: %s',pat);
        s=load(fullfile(src.folder,src.name));assert(~any(s.overflow));
        f=b210_fixture(s.cfg.Mu,s.cfg.TxGain_dB,s.cfg.PayloadSeed);
        assert(s.cfg.TimedTxStart==(m==2));
        frames=table; z=[];
        for j=1:numel(s.lengths)
            [a,b]=b210_decode(s.iq(1:s.lengths(j),j),f);
            frames=[frames;a]; z=[z;b];
        end
        assert(numel(z)==height(frames)*256)
        n=n+1;
        errors(n,:)=[sum(frames.IErrors),sum(frames.QErrors),sum(frames.JointIErrors),sum(frames.JointQErrors)];
        ser(n,:)=[sum(frames.SymbolErrors),sum(frames.JointSymbolErrors)];
        edges=-180:5:180;
        target=repmat(f.target,height(frames),1);
        phase(n,:)=histcounts(rad2deg(angle(z.*conj(target))),edges);
        if k==1
            samples(:,m)=z(1:32*256);
            labels(:,m)=repmat(2*f.bits(:,1)+f.bits(:,2),32,1);
            power(:,m)=abs(double(s.iq(:))).^2;
            if m==2
                ratio=exp(1i*deg2rad(frames.RelativePhaseDeg(1)))/sqrt(frames.EffectivePowerRatio(1));
                centers=sqrt(2)*([-1;-1;1;1]+1i*ratio*[-1;1;-1;1])/(1+ratio);
            end
        end
        fprintf('Pair %d  %s  %d frames\n',k,modes(m),height(frames));
    end
end
save(out,'samples','labels','power','phase','edges','errors','ser','centers','-v7')
end
