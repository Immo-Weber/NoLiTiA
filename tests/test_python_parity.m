function test_python_parity(folder)
% Compare with MAT fixtures exported by python_reference.py.
joint=dir(fullfile(folder,'joint_*.mat'));
orbit=dir(fullfile(folder,'orbit_*.mat'));
assert(numel(joint)>=12 && numel(orbit)>=5,'Missing reference fixtures.');
for i=1:numel(joint)
    ref=load(fullfile(folder,joint(i).name));
    fprintf('%s ',joint(i).name);
    if isfield(ref.cfg,'matrix'), ref.cfg.matrix=logical(ref.cfg.matrix); end
    cfg=as_double(ref.cfg);
    actual=nta_recurrence_distribution(ref.x,ref.radius,cfg);
    keys=fieldnames(ref.expected);
    worst=0;
    for j=1:numel(keys)
        name=keys{j};
        worst=max(worst,compare(actual.(name),ref.expected.(name),name));
    end
    fprintf('%d events, max error %.3g\n',size(actual.events,1),worst);
end
for i=1:numel(orbit)
    ref=load(fullfile(folder,orbit(i).name));
    fprintf('%s ',orbit(i).name);
    result=nta_upo(ref.x,as_double(ref.cfg));
    compare(result.counttrans/100,ref.transformed,'transformed');
    compare(sort(result.rejected_bins),sort(ref.rejected),'rejected_bins');
    assert(numel(result.orbits)==numel(ref.expected),'Different number of orbits.');
    worst=0;
    for j=1:numel(ref.expected)
        target=ref.expected{j};
        actual=result.orbits([result.orbits.peak_bin]==target.peak_bin);
        assert(isscalar(actual) && strcmp(actual.stability,target.stability),'Peak or stability mismatch.');
        keys={'period','states','spectral_radius','residual','fit_neighbors','fit_scatter'};
        for t=1:numel(keys)
            name=keys{t};
            worst=max(worst,compare(actual.(name),target.(name),name));
        end
        worst=max(worst,compare(sort(actual.multipliers(:)),sort(target.multipliers(:)),'multipliers'));
    end
    fprintf('%d orbits, max error %.3g\n',numel(result.orbits),worst);
end
disp('Python parity checks passed.');
end

function cfg=as_double(cfg)
keys=fieldnames(cfg);
for j=1:numel(keys)
    name=keys{j};
    if isnumeric(cfg.(name)), cfg.(name)=double(cfg.(name)); end
end
end

function err=compare(a,b,name)
if isvector(a) && isvector(b) && ~ismember(name,{'events','states','joint_counts','joint_probability','conditional_probability','bin_mean_amplitude','fit_neighbors','fit_scatter'})
    a=a(:); b=b(:);
end
if isempty(a) && isempty(b), err=0; return; end
assert(isequal(size(a),size(b)) && isequal(isnan(a),isnan(b)),['Shape or NaN mismatch for ' name]);
valid=~isnan(b);
diffs=abs(double(a(valid))-double(b(valid)));
err=max([0;diffs(:)]);
assert(all(diffs<=1e-9+1e-8*abs(double(b(valid)))),sprintf('%s error %.12g',name,err));
end
