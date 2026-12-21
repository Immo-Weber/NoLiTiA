function test_upo_significance()
% No fixture files or Python installation needed.
state=rng;
cleanup=onCleanup(@() rng(state));
rng(42);
curves=[8 4 0;1 1 1;1 8 2;0 2 1;1 2 0]/16;
test=nta_upo_peak_test(curves,'aaft',0.05,zeros(4,1));
deviations=zeros(size(curves));
for i=1:5
    others=curves;
    others(i,:)=[];
    deviations(i,:)=curves(i,:)-mean(others,1);
end
maxima=max(deviations(2:end,:),[],2);
assert(max(abs(test.excess-deviations(1,:)))<1e-14);
assert(max(abs(test.null_maxima-maxima))<1e-14);
for i=1:3
    assert(test.adjusted_p(i)==(1+sum(maxima>=deviations(1,i)))/5);
end
ties=nta_upo_peak_test(ones(5,3)/8,'shuffle',0.05,zeros(4,1));
assert(all(ties.adjusted_p==1));
curves=rand(20,6);
ranks=zeros(1,20);
for i=1:20
    t=nta_upo_peak_test(circshift(curves,i,1),'shuffle',0.05,zeros(19,1));
    ranks(i)=t.global_p;
end
assert(isequal(sort(ranks),(1:20)/20));

for n=[255 256]
    x=floor((1:n)'/3);
    for method={'aaft','iaaft','shuffle','phase'}
        cfg=struct('mode',method{1},'verbose',0);
        rng(123);
        a=nta_surrogates(x,cfg);
        rng(123);
        b=nta_surrogates(x,cfg);
        assert(isequal(a.surr,b.surr) && ~isequal(a.surr,x));
        if strcmp(method{1},'phase')
            assert(norm(abs(fft(a.surr))-abs(fft(x)))/norm(x)<1e-10);
        else
            assert(isequal(sort(a.surr),sort(x)));
        end
    end
end
cfg=struct('tau',2,'numit',1,'perturbation',0,'bins',32,'verbose',0,...
           'plt',0,'verify',true,'numsurr',3);
x=randn(401,1);
for method={'aaft','iaaft','shuffle','phase'}
    cfg.surrmode=method{1};
    u=nta_upo(x,cfg);
    assert(strcmp(u.significance.method,method{1}));
    assert(u.significance.min_p==0.25 && all(u.significance.adjusted_p>=0.25));
    assert(isempty(u.orbits) || ~any([u.orbits.significant]));
    if strcmp(method{1},'phase'), assert(max(u.significance.spectral_errors)<1e-12); end
end
cfg=rmfield(cfg,'surrmode');
cfg.numsurr=0;
u=nta_upo(x,cfg);
assert(~isfield(u,'significance'));
cfg.numsurr=1;
reject(@() nta_upo(x,cfg));
cfg.numsurr=3;
cfg.surrmode=4;
reject(@() nta_upo(x,cfg));
cfg=rmfield(cfg,'surrmode');
cfg.alpha=0;
reject(@() nta_upo(x,cfg));

% A known unstable logistic cycle with MATLAB-generated AAFT draws.
cfg.alpha=0.05;
cfg.numsurr=19;
cfg.orbit_dim=1;
cfg.orbit_neighbors=64;
cfg.bins=48;
rng(42);
x=zeros(2000,1);
x(1)=0.421;
for i=2:numel(x), x(i)=4*x(i-1)*(1-x(i-1)); end
u=nta_upo(x,cfg);
assert(strcmp(u.significance.method,'aaft'));
two=u.orbits([u.orbits.period]==2);
assert(isscalar(two) && two.significant && two.p_value==0.05);
assert(two.p_value==u.significance.adjusted_p(two.peak_bin));
assert(u.significance.excess(two.peak_bin)>0);
% With only three draws even the strongest peak cannot pass at alpha=0.05.
cfg.numsurr=3;
cfg.numit=2;
cfg.perturbation=5;
u=nta_upo(x,cfg);
assert(~isempty(u.orbits) && ~any([u.orbits.significant]));
assert(all([u.orbits.p_value]>=0.25));
disp('UPO significance checks passed.');
end

function reject(f)
try
    f();
catch
    return
end
error('Invalid UPO test settings were accepted.');
end
