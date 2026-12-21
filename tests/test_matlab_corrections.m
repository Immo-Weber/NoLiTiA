function test_matlab_corrections()
% Run after adding the toolbox and tests to the MATLAB path.
state=rng;
cleanup=onCleanup(@() rng(state));
rng(42);
z=struct('verbose',0,'plt',0,'tau',2,'dim',3,'mass',3,'numbin',2,...
         'dims',[2 3],'taus',[1 2],'maxlag',5,'metric','maximum');
x=randn(1,96);
y=0.3*x+randn(size(x));
X=[0 0;3 4;6 8];
assert(isequal(nta_neighsearch(X,[3 1],1),[10 0;5 5;0 10]));
assert(isequal(nta_neighsearch(X,[1;2],2),[0 4;4 0;8 4]));
failed=false;
try
    nta_neighsearch(X,0,1);
catch
    failed=true;
end
assert(failed,'Invalid index accepted.');

% Paired NaNs and asymmetric marginals.
a=nta_MIbin([0 NaN 0 0 1 1 NaN 1],[0 1 0 1 1 1 0 NaN]',z);
expected=log2([10/6 10/6 5/9 5/3 5/3]);
assert(max(abs(a.lMI-expected))<1e-12 && abs(a.MI-mean(expected))<1e-12);
two=nta_MImatrix([x' y'],z);
three=nta_MImatrix([x' y' x'],z);
assert(abs(two.MImanorm(1,2)-three.MImanorm(1,2))<1e-12);
r=nta_amutibin(repmat([0 0 1 1],1,10),struct('numbin',2,'plt',0,'verbose',0,'maxlag',4));
assert(isequal(r.lags,0:4) && r.firstmin==1);
assert(max(abs(r.ami-[1 0 1 0 1]))<1e-12);
% Direct KSG counts for embeddings starting at different times.
a=nta_MIkraskov(x,y,z);
u=[x(5:end);x(4:end-1)];
v=[y(5:end);y(3:end-2);y(1:end-4)];
for i=1:size(u,2)
    dx=max(abs(bsxfun(@minus,u,u(:,i))),[],1);
    dy=max(abs(bsxfun(@minus,v,v(:,i))),[],1);
    radius=sort(max(dx,dy));
    ref=psi(3)+psi(size(u,2))-psi(sum(dx<radius(4)))-psi(sum(dy<radius(4)));
    assert(abs(ref-a.lMI(i))<1e-11);
end
auto=z; auto.taus=[1 0];
a=nta_MIkraskov(x,y,auto);
assert(a.cfg.taus(2)>=1);
a=nta_AIS(x,z);
z.maxlag=2;
b=nta_amutiembknn(x,z);
assert(abs(a.AIS-b.embAMI(2))<1e-11);

for n=[95 96]
    sample=x(1:n)+3;
    s=nta_surrogates(sample,struct('mode',2,'verbose',0));
    assert(max(abs(abs(fft(sample(:)))-abs(fft(s.surr))))<1e-10);
    s=nta_surrogates(sample,struct('mode',3,'numit',4,'verbose',0));
    assert(isequal(sort(s.surr),sort(sample(:))));
end
t=nta_timerev(1:20,struct('lag',[1 2],'numsurr',9,'verbose',0));
assert(max(abs(t.Qt-([1 2]/std(1:20)).^3))<1e-12);
assert(isequal(size(t.Qtsurr),[2 9]) && all(t.p>=0.1 & t.p<=1));
assert(max(abs(nta_crosscorr(x,10)-nta_crosscorr(x',10)))<1e-12);
assert(isequal(nta_crosscorr([1 -1 0],2,[0 1 -1])>0,[false true]));
for mode={'simple','projection'}
    c=z; c.filter=mode{1}; c.en=0; c.Q=1;
    f=nta_phasespace(x,c);
    assert(max(abs(f.filtTS-x))<1e-12);
end
r=z; r.dims=[2 3]; r.taus=[1 2]; r.mode='samples'; r.numran=0; r.th=2;
a=nta_ragwitz(x,r);
b=nta_ragwitz(7*x,r);
assert(max(abs(a.rmspe(:)-b.rmspe(:)))<1e-12);
f=nta_fnn(x,z);
assert(all(f.fnn(1,:)>=0 & f.fnn(1,:)<=100));
p=z; p.en=60; p.rr=0; p.minmaxRecPD=[2 20];
a=nta_recurrenceplot(x,p);
assert(numel(a.gaco)==numel(x)-4 && a.gaco(1)==1 && all(isfinite(a.gaco)));
w=nta_waveform_shape(sin(2*pi*(0:512)*10/512),struct('fs',512,'width',5,'freq',0));
assert(isfinite(w.sharp_ratio));
% The tau-step map of this affine recurrence has one known fixed point.
u=z; u.bins=[12 12]; u.numit=1; u.perturbation=0; u.numsurr=0;
v=[-1 0 1 0.8];
for i=5:24
    v(i)=0.3*v(i-2)-0.6*v(i-4)+0.26;
end
a=nta_upo(v,u);
idx=1+floor(12*(0.2-min(v))/(max(v)-min(v)));
assert(abs(a.counttrans(idx,idx)-100)<1e-10 && nnz(a.counttrans)==1);
u.numsurr=3; u.perturbation=5;
a=nta_upo(x,u);
assert(isequal(size(a.countsurr),[12 12 3]) && abs(sum(a.counttrans(:))-100)<1e-10);

m=struct('method','test','outputvar','v','numperm',39,'vars',1,'verbose',0,'plt',0);
for i=1:10
    da{i}.methods.methodnames='test';
    da{i}.methods.results{1}{1}.v=i;
    ca{i}=da{i}; cb{i}=da{i};
    ca{i}.methods.results{1}{1}.v=[i i+2 i+2 i-2 i-2];
    cb{i}.methods.results{1}{1}.v=[i i i i i]+i/100;
end
a=nta_nolitia_monte(da,da,m);
assert(a.p==1 && ~a.sig);
for mode={'sumt','sizec'}
    m.maxcluster=mode{1};
    a=nta_nolitia_cbpa(ca,cb,m);
    assert(all(a.pos_cluster.p>=1/40) && all(a.neg_cluster.p>=1/40));
    assert(~isempty(a.pos_cluster.ids) && ~isempty(a.neg_cluster.ids));
end
disp('MATLAB numerical regression checks passed.');
end
