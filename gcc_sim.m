function [summary,raw,sample,berCheck] = gcc_sim(c)
% Paired block Monte Carlo. Two active SVD modes for any antenna count.
% Each call generates synthetic QPSK symbols. All links have independent noise.
arguments
    c struct
end
assert(c.antennas>=2 && mod(c.antennas,1)==0 && c.blocks>=2 && ...
    mod(c.blocks,1)==0 && c.symbols>=1 && mod(c.symbols,1)==0);
assert(c.rho>=0 && c.rho<1 && c.pcImbalance>=0 && c.pcImbalance<=1);
assert(all(isfinite(c.snr)) && isscalar(c.nmse) && c.nmse<Inf);
assert(any(c.pcFilter==["first","matchedSum","eigen"]));
if ~isfield(c,'fcFilter'), c.fcFilter="eigen"; end
assert(any(c.fcFilter==["first","eigen"]));
if nargout>=4
    assert(c.rho==0 && ~c.fixedGeometry,'Analytic BER requires i.i.d. fading.');
    assert(isrow(c.berCheckSNR) && all(isfinite(c.berCheckSNR) | c.berCheckSNR==Inf));
    noiseVar=10.^(-c.berCheckSNR/10);
    nu=10^(c.nmse/10);
    berCheck=struct('snr',c.berCheckSNR,'bits',zeros(c.blocks,2), ...
        'errors',zeros(c.blocks,numel(noiseVar),2),'expected',zeros(c.blocks,numel(noiseVar),2));
end
stream = RandStream('mt19937ar','Seed',c.seed);
n=c.antennas; L=c.symbols; K=numel(c.snr);
root=sqrtm(toeplitz(c.rho.^(0:n-1)));
methods=["No-GCC","PC-GCC","FC-GCC"];
fields=["available","bitErrorsC","symbolErrorsC","bitErrorsB","bitsB", ...
    "rateCsum","rateBsum","phaseAbsSum","phaseCross","signalPower", ...
    "williePower","willieFourth","phaseBoundViolations","signalErrorSum", ...
    "boundSum","availablePowerSum"];
stats=zeros(c.blocks,numel(fields),3,K);
phaseEdges=-180:5:180; phaseCounts=zeros(72,3);
condition=zeros(c.blocks,1);
sample=struct('bob',[],'carol',[],'target',[],'observer',[],'phase',[], ...
    'method',[],'block',[],'snr',c.snr(1));
% Generate the same geometry for each independent data/noise block only in
% the conditional observer experiment. Ordinary trials use fresh channels.
fixed=cell(1,3);
if c.fixedGeometry
    fixed={root*cn(stream,n,n)*root,root*cn(stream,n,n)*root,cn(stream,1,n)};
end
for b=1:c.blocks
    if c.fixedGeometry
        hb=fixed{1}; hc=fixed{2}; hw=fixed{3};
    else
        hb=root*cn(stream,n,n)*root; hc=root*cn(stream,n,n)*root; hw=cn(stream,1,n);
    end
    if isfield(c,'carolReferenceRows')
        assert(nargout<4 && ~c.fixedGeometry && c.rho==0 && n==2 && ...
            isequal(size(c.carolReferenceRows),[c.blocks,2]),'Invalid hybrid setup');
        hc(1,:)=c.carolReferenceRows(b,:);
    end
    err=10^(c.nmse/20)*cn(stream,n,n);
    [~,S,V]=svd(hb); V=V(:,1:2); sigma=diag(S); sigma=sigma(1:2);
    G=hc*V; est=(hc+err)*V; condition(b)=cond(hc);
    xb=qpsk(stream,2,L); target=qpsk(stream,1,L);
    nc=cn(stream,n,L); nb=cn(stream,2,L); nw=cn(stream,1,L);
    nominal=xb/sqrt(2);
    % Use the same two candidate combiners in the crossed receiver control.
    M=est(:,2)*est(:,2)'-est(:,1)*est(:,1)';
    [U,D]=eig((M+M')/2,'vector'); [~,imax]=max(real(D));
    first=zeros(n,1); first(1)=1; eigen=U(:,imax);
    fpc=first;
    if c.pcFilter=="matchedSum"
        fpc=sum(est,2); fpc=fpc/norm(fpc);
    elseif c.pcFilter=="eigen"
        fpc=eigen;
    end
    [txPC,okPC]=powerControl(fpc'*est,xb,target,c.pcImbalance);
    % Sacrifice Bob's weaker active mode. eta=1 for two active streams.
    ffc=eigen;
    if c.fcFilter=="first", ffc=first; end
    [txFC,okFC]=phaseControl(ffc'*est,nominal,target);
    txs={nominal,txPC,txFC}; filters={fpc,fpc,ffc};
    available={false(1,L),okPC,okFC};
    errBound=norm(err,2);
    for m=1:3
        tx=txs{m}; ok=available{m}; f=filters{m}; kept=1:(2-(m==3));
        clean=f'*G*tx; estimated=f'*est*tx; carrierNoise=f'*nc;
        if nargout>=4 && m>1 && any(ok)
            a=abs(estimated(ok)).';
            den=sqrt(nu/(1+nu)+noiseVar);
            % At perfect CSI and zero noise all strictly positive amplitudes decode.
            q=zeros(numel(a),numel(den)); pos=den>0;
            q(:,pos)=0.5*erfc((a/(1+nu))./(sqrt(2)*den(pos)));
            received=clean(ok).'+carrierNoise(ok).'.*sqrt(noiseVar);
            berCheck.bits(b,m-1)=2*numel(a);
            berCheck.errors(b,:,m-1)=sum(bitErrors(received,target(ok).'),1);
            berCheck.expected(b,:,m-1)=2*sum(q,1);
        end
        assert(max(abs(sum(abs(tx).^2,1)-1))<1e-9,'Power conservation failed.');
        if any(ok)
            assert(max(abs(angle(estimated(ok).*conj(target(ok)))))<1e-7);
            assert(all(abs(estimated(ok))>0));
        end
        phase=angle(clean(ok).*conj(target(ok)))*180/pi;
        gap=abs(clean(ok)-estimated(ok)); 
        phaseCounts(:,m)=phaseCounts(:,m)+histcounts(phase,phaseEdges)';
        bobClean=sigma(kept).*tx(kept,:); ws=hw*V*tx;
        for k=1:K
            variance=10^(-c.snr(k)/10);
            yc=clean+sqrt(variance)*carrierNoise;
            yb=bobClean+sqrt(variance)*nb(kept,:);
            yw=ws+sqrt(variance)*nw;
            ce=bitErrors(yc(ok),target(ok)); be=bitErrors(yb,xb(kept,:));
            stats(b,:,m,k)=[sum(ok),sum(ce),nnz(ce),sum(be,'all'),2*numel(be), ...
                sum(log2(1+abs(clean(ok)).^2/variance)), ...
                sum(log2(1+abs(bobClean).^2/variance),'all'),sum(abs(phase)), ...
                nnz(abs(phase)>45),sum(abs(tx).^2,'all'),sum(abs(yw).^2), ...
                sum(abs(yw).^4),nnz(gap>errBound+1e-9),sum(gap),errBound*sum(ok), ...
                sum(abs(clean(ok)).^2)];
            if b<=min(48,c.blocks) && k==1
                % Normalize Bob's strongest stream by its positive signal amplitude.
                v=yb(1,:)./max(abs(bobClean(1,:)),1e-12);
                cv=yc; cv(~ok)=NaN;
                ph=nan(1,L); ph(ok)=phase;
                sample.bob=[sample.bob,v]; sample.carol=[sample.carol,cv];
                sample.target=[sample.target,target]; sample.observer=[sample.observer,yw];
                sample.phase=[sample.phase,ph]; sample.method=[sample.method,repmat(m,1,L)];
                sample.block=[sample.block,repmat(b,1,L)];
            end
        end
    end
end
raw=struct('config',c,'fields',fields,'stats',stats,'condition',condition, ...
    'phaseEdges',phaseEdges,'phaseCounts',phaseCounts,'methods',methods);
summary=gcc_summary(raw);
end

function z=cn(s,r,k)
z=(randn(s,r,k)+1i*randn(s,r,k))/sqrt(2);
end
function x=qpsk(s,r,k)
x=((2*randi(s,[0 1],r,k)-1)+1i*(2*randi(s,[0 1],r,k)-1))/sqrt(2);
end
function e=bitErrors(y,x)
e=double((real(y)>0)~=(real(x)>0))+double((imag(y)>0)~=(imag(x)>0));
end
function [tx,ok]=powerControl(g,xb,target,limit)
% In the target's frame, cancel the imaginary components with nonnegative weights.
a=(g.'.*xb).*conj(target); u=imag(a(1,:)); v=imag(a(2,:));
w=[abs(v);abs(u)]; len=hypot(w(1,:),w(2,:)); collinear=len<1e-13;
w=w./max(len,realmin); w(:,collinear)=1/sqrt(2);
z=sum(w.*a,1);
ok=(u.*v<=0 | collinear) & real(z)>1e-10 & abs(imag(z))<1e-9 & ...
    abs(w(1,:).^2-w(2,:).^2)<=limit+1e-12;
w(:,~ok)=1/sqrt(2); % Unavailable Carol symbols use ordinary Bob transmission.
tx=w.*xb;
end
function [tx,ok]=phaseControl(g,nominal,target)
% The outer intersection of the target ray and the rotating stream's circle.
p=(g(1)*nominal(1,:)).*conj(target); s=g(2)*nominal(2,:);
d=abs(s).^2-imag(p).^2; radius=real(p)+sqrt(max(d,0));
ok=d>=-1e-12 & radius>1e-10 & abs(s)>1e-12;
rotation=ones(size(s)); rotation(ok)=(radius(ok)-p(ok)).*target(ok)./s(ok);
rotation(ok)=rotation(ok)./abs(rotation(ok));
tx=nominal; tx(2,:)=tx(2,:).*rotation;
end
