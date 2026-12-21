function test_adaptive_and_joint()
% Standalone checks. Requires only the toolbox and base MATLAB.
previous=rng;
cleanup=onCleanup(@() rng(previous));
rng(42);
cfg=struct('dim',1,'amplitude_bins',[0 1 2 3]);
a=nta_recurrence_distribution([0 2 0 6 0],0,cfg);
assert(isequal(a.events,[1 3;3 5]));
assert(isequal(a.joint_counts(1,:),[0 1 1]));
assert(isequal(a.event_amplitudes,[1;3]));
assert(a.amplitude_std(1)==1);
assert(isequal(a.joint_probability(1,:),[0 0.5 0.5]));
b=nta_recurrence_distribution(1:10,0);
assert(all(isnan(b.joint_probability(:))) && ~any(b.joint_counts(:)));
cfg.amplitude_bins=[0 0.5];
expect_error(@() nta_recurrence_distribution([0 2 0],0,cfg));
cfg=struct('first_only',false,'normalize',true,'amplitude_bins',7);
a=nta_recurrence_distribution(randn(180,1),0.7,cfg);
assert(abs(sum(a.joint_probability(:))-1)<1e-12);
assert(max(abs(sum(a.joint_probability,2)-a.probability))<1e-12);
moment=sum(a.joint_probability.*a.bin_mean_amplitude,2);
assert(max(abs(moment-a.weighted_amplitude))<1e-12);
empty=a.conditional_probability(a.probability==0,:);
assert(all(isnan(empty(:))));

% The logistic map at r=4 has a known primitive two-cycle with multiplier -4.
x=zeros(5000,1);
x(1)=0.421;
for i=2:numel(x), x(i)=4*x(i-1)*(1-x(i-1)); end
cfg=struct('orbit_fit','adaptive','orbit_dim',1,'orbit_neighbors',64,...
    'tau',2,'numit',1,'bins',48,'verbose',0,'plt',0);
u=nta_upo(x,cfg);
two=u.orbits([u.orbits.period]==2);
assert(isscalar(two) && strcmp(two.stability,'unstable'));
assert(max(abs(two.states-[(5-sqrt(5))/8;(5+sqrt(5))/8]))<1e-7);
assert(abs(two.multipliers+4)<1e-6);
assert(isequal(size(two.fit_neighbors),[2 2]));
assert(all(two.fit_neighbors(:)>=cfg.orbit_neighbors));
assert(all(two.fit_scatter(:)>=0));
expect_error(@() nta_upo(x(1:80),cfg));
cfg.verify=false;
u=nta_upo(x(1:200),cfg);
assert(~isfield(u,'orbits'));
disp('Adaptive orbit and joint recurrence checks passed.');
end

function expect_error(f)
failed=false;
try
    f();
catch
    failed=true;
end
assert(failed,'Expected invalid input to be rejected.');
end
