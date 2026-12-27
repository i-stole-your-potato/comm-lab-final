function f = b210_fixture(mu,txGain,payloadSeed)
% Published deterministic I/Q calibration pattern for a two-TX bench test.
arguments
    mu (1,1) double {mustBeMember(mu,[0.25 0.5 1 4])} = 1
    txGain (1,1) double {mustBeInteger,mustBeInRange(txGain,0,54)} = 50
    payloadSeed (1,1) double {mustBeInteger,mustBeInRange(payloadSeed,0,4294967295)} = 20261201
end
f.mu=mu; f.txGain=txGain; f.fs=400e3; f.fc=915e6; f.sps=2;
f.clock=20e6; f.factor=f.clock/f.fs;
% Unit-energy root raised cosine over ten symbols (time in symbol periods).
beta=0.5; t=(-5*f.sps:5*f.sps)'/f.sps;
edge=abs(t)==1/(4*beta);
ordinary=t~=0 & ~edge;
u=t(ordinary);
h=zeros(size(t));
h(ordinary)=(sin(pi*u*(1-beta))+4*beta*u.*cos(pi*u*(1+beta))) ...
    ./(pi*u.*(1-(4*beta*u).^2));
h(t==0)=1-beta+4*beta/pi;
h(edge)=beta/sqrt(2)*((1+2/pi)*sin(pi/(4*beta))+(1-2/pi)*cos(pi/(4*beta)));
f.rrc=h/norm(h);
f.weight=sqrt([mu 1]/(1+mu));
syncSeed=8100+100*find([0.25 0.5 1 4]==mu)+txGain;
syncStream=RandStream('mt19937ar','Seed',syncSeed);
dataStream=RandStream('mt19937ar','Seed',20261201);
bpsk=@(s,n) 2*randi(s,[0 1],n,1)-1;
barker=[1 1 1 1 1 -1 -1 1 1 -1 1 -1 1].';
f.lead=repmat(barker,8,1); f.sync=bpsk(syncStream,63);
f.pilot=bpsk(dataStream,48);
if payloadSeed~=20261201
    dataStream=RandStream('mt19937ar','Seed',payloadSeed);
end
f.bits=randi(dataStream,[0 1],256,2);
data=2*f.bits-1; f.target=(data(:,1)+1i*data(:,2))/sqrt(2);
single1=@(a) [a zeros(size(a))]; single2=@(a) [zeros(size(a)) 1i*a];
guard=zeros(16,2);
symbols=[guard;single1(f.lead);single1(f.sync);single1(f.pilot); ...
    single2(f.pilot);[data(:,1) 1i*data(:,2)];single1(f.pilot);guard];
f.nSymbols=size(symbols,1);
f.syncAt=size(guard,1)+numel(f.lead)+1;
f.firstPilot=f.syncAt+numel(f.sync); f.secondPilot=f.firstPilot+numel(f.pilot);
f.dataAt=f.secondPilot+numel(f.pilot); f.tailAt=f.dataAt+size(f.bits,1);
u=zeros(f.nSymbols*f.sps,2);u(1:f.sps:end,:)=symbols.*f.weight;
% Symmetric zero guards absorb pulse-shaping transients between repetitions.
f.wave=single(0.5*conv2(u,f.rrc,'same'));
assert(max(abs(f.wave),[],'all')<1);
end
