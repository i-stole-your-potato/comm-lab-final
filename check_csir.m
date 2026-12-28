function check_csir()
c=gcc_config(); c.snr=[5 15 25 100];c.blocks=500;
[t,a]=csir_only(c);disp(t)
assert(t.JointBER(end)==0 && t.JointBER(2)<t.QuadrantBER(2))
assert(all(abs(sum(abs(a.tx).^2,1)-1)<1e-12))
c.nmse=-10;[v,b]=csir_only(c);disp(v)
assert(isequal(a.tx,b.tx) && isequal(a.rx,b.rx) && ~isequal(a.estimate,b.estimate))
c.rho=.9;[~,d]=csir_only(c);assert(isequal(a.tx,d.tx))
app=gcc_demo('off');guard=onCleanup(@() close(app.figure));
app.setCase('CSIR only',15,-10,0,2,500,20261201);
app.setCase('FC-GCC',15,-Inf,0,2,50,20261201);
app.setCase('CSIR only',15,-Inf,0,2,500,20261201);
assert(~isempty(findall(app.figure,'Type','bar')))
disp('CSIR checks passed')
end
