function [T,S]=csir_only(c)
% USRP-like reference: two fixed TX ports, RX1, synchronized symbols.
% The receiver's independent Gaussian estimation error models noisy pilots.
% No Bob signal, precoding, channel feedback, or GCC feasibility test.
assert(c.blocks>=1 && c.symbols>=1 && c.rho>=0 && c.rho<1);
assert(isscalar(c.nmse) && (isfinite(c.nmse)||c.nmse==-Inf));
B=c.blocks; L=c.symbols; snr=c.snr(:); K=numel(snr);
stream=RandStream('mt19937ar','Seed',c.seed);
cn=@(n) (randn(stream,1,n)+1i*randn(stream,1,n))/sqrt(2);
bits=[-1 -1;-1 1;1 -1;1 1];
E=zeros(K,4); S=struct;
for b=1:B
    % Same payload and noise for both detectors and across NMSE settings.
    x=2*randi(stream,[0 1],2,L)-1;
    tx=[x(1,:);1i*x(2,:)]/sqrt(2);
    g=cn(2);
    h=[g(1),c.rho*g(1)+sqrt(1-c.rho^2)*g(2)];
    he=h+10^(c.nmse/20)*cn(2);
    noise=cn(L);
    means=(bits(:,1)*he(1)+1i*bits(:,2)*he(2))/sqrt(2);
    common=sum(he)/sqrt(2);
    for k=1:K
        y=h*tx+10^(-snr(k)/20)*noise;
        z=y*conj(common)/max(abs(common)^2,realmin);
        [~,idx]=min(abs(y-means).^2,[],1);
        q=([real(z);imag(z)]>0)~=(x>0);
        j=bits(idx,:).'~=x;
        E(k,:)=E(k,:)+[nnz(q),nnz(j),nnz(any(q,1)),nnz(any(j,1))];
        if b==1 && k==1
            S=struct('tx',tx,'rx',y,'target',sum(tx,1),'centers',means, ...
                'quadError',any(q,1),'jointError',any(j,1),'h',h,'estimate',he);
        end
    end
end
N=B*L;
T=table(snr,repmat(c.nmse,K,1),repmat(N,K,1),E(:,1)/(2*N),E(:,2)/(2*N), ...
    E(:,3)/N,E(:,4)/N,'VariableNames',{'SNR','NMSE','Symbols','QuadrantBER','JointBER','QuadrantSER','JointSER'});
end

