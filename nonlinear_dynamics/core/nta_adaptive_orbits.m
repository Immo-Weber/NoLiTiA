function [orbits,rejected]=nta_adaptive_orbits(data,density,cfg)
% Verify density peaks using independent quadratic delay maps on two halves.
% density is the output of nta_upo. Peak indices are one-based in MATLAB.
if nargin<3, cfg=struct(); end
dim=option(cfg,'orbit_dim',2);
k=option(cfg,'orbit_neighbors',32);
tol=option(cfg,'orbit_tol',0.01);
margin=option(cfg,'stability_margin',0.05);
p=density.cfg.tau;
validateattributes(dim,{'numeric'},{'integer','positive','scalar'});
validateattributes(k,{'numeric'},{'scalar','integer','>',(dim+1)*(dim+2)/2});
validateattributes(tol,{'numeric'},{'scalar','real','>',0,'<',1});
validateattributes(margin,{'numeric'},{'scalar','real','>=',0,'<',1});
validateattributes(data,{'numeric'},{'vector','real','finite'});
x=double(data(:));
origin=min(x);
width=max(x)-origin;
assert(width>0,'Need a nonconstant series.');
x=(x-origin)/width;
split=ceil(numel(x)/2);
n=floor(numel(x)/2)-dim;
cut=floor(3*n/4);
assert(n+dim>=k+max(p,dim) && cut>=k && n-cut-dim>=8,...
    'Too few samples for adaptive orbit validation.');
train=x(1:split);
models={build_model(train,dim),build_model(x(split+1:end),dim)};
z=delay_states(train,dim);
dist=max(abs(z(1+p:end,:)-z(1:end-p,:)),[],2);
centers=(density.bincenters{1}(:)-origin)/width;
binwidth=centers(2)-centers(1);
h=diag(density.counttrans);
peaks=find(h>0 & h>=[-1;h(1:end-1)] & h>[h(2:end);-1]);
[~,order]=sort(h(peaks),'descend');
orbits=struct('period',{},'states',{},'multipliers',{},'spectral_radius',{},...
    'stability',{},'residual',{},'peak_bin',{},'fit_neighbors',{},'fit_scatter',{});
rejected=[];
for j=1:numel(order)
    peak=peaks(order(j));
    center=centers(peak);
    near=find(dist<=tol & abs(z(1:end-p,1)-center)<=binwidth);
    if isempty(near)
        rejected(end+1)=peak;
        continue
    end
    [~,best]=min(dist(near));
    start=near(best)+dim-1;
    seed=train(start:start+p-1);
    try
        local=fit_phases(models{1},states(seed,dim),k,tol);
        cycle=refine(seed,local,dim,tol);
        require_support(abs(cycle(1)-center)<=binwidth);
        d=primitive(cycle,tol);
        require_support(primitive(cycle,0.01*tol)==d);
        cycle=cycle(1:d);
        [~,first]=min(cycle);
        cycle=circshift(cycle,1-first);
        s=states(cycle,dim);
        a=assess(models{1},s,k,tol,margin);
        b=assess(models{2},s,k,tol,margin);
        actual=origin+width*s;
        duplicate=false;
        for i=1:numel(orbits)
            if orbits(i).period==d && max(abs(orbits(i).states(:,1)-actual(:,1)))<=tol*width
                duplicate=true;
                break
            end
        end
        if duplicate, continue; end
        status=a.stability;
        if ~strcmp(status,b.stability) || abs(a.radius-b.radius)>0.2*max(1,a.radius)
            status='inconclusive';
        end
        orbits(end+1)=struct('period',d,'states',actual,'multipliers',a.multipliers,...
            'spectral_radius',a.radius,'stability',status,'residual',width*max(a.residual,b.residual),...
            'peak_bin',peak,'fit_neighbors',[a.count;b.count],'fit_scatter',width*[a.scatter;b.scatter]);
    catch err
        if ~strcmp(err.identifier,'NoLiTiA:UnsupportedOrbit'), rethrow(err); end
        rejected(end+1)=peak;
    end
end
end

function v=option(cfg,key,fallback)
if isfield(cfg,key), v=cfg.(key); else, v=fallback; end
end

function require_support(ok)
if ~ok, error('NoLiTiA:UnsupportedOrbit','Insufficient support for this orbit.'); end
end

function z=delay_states(x,dim)
z=reshape(x(bsxfun(@minus,(dim:numel(x))',0:dim-1)),[],dim);
end

function model=build_model(x,dim)
model.z=delay_states(x(1:end-1),dim);
model.y=x(dim+1:end);
end

function z=states(cycle,dim)
% Wrap each coordinate independently, even when the period is below dim.
indices=1+mod(bsxfun(@minus,(0:numel(cycle)-1)',0:dim-1),numel(cycle));
z=reshape(cycle(indices),[],dim);
end

function d=primitive(cycle,tol)
n=numel(cycle);
for d=1:n
    if mod(n,d)==0 && max(abs(cycle-repmat(cycle(1:d),n/d,1)))<=tol, return; end
end
end

function fits=fit_phases(model,centers,k,tol)
[n,dim]=size(model.z);
cut=floor(3*n/4);
sizes=unique(min(k*[1 2 4 8],max(k,floor(n/3))));
% Upper-triangular products in the same order as numpy.triu_indices.
[b,a]=find(tril(true(dim)));
fits=cell(size(centers,1),1);
for i=1:numel(fits)
    delta=bsxfun(@minus,model.z,centers(i,:));
    [dist,idx]=sort(sqrt(sum(delta.^2,2)));
    require_support(dist(1)<=tol && dist(sizes(end))>0);
    train=find(idx<=cut,sizes(end));
    valid=find(idx>cut+dim,max(12,floor(k/3)));
    radius=dist(sizes(end));
    ix=1:max([sizes(end);train;valid]);
    offsets=delta(idx(ix),:)/radius;
    design=[ones(numel(ix),1),offsets,offsets(:,a).*offsets(:,b)];
    y=model.y(idx(ix));
    errors=inf(size(sizes));
    for j=1:numel(sizes)
        rows=train(1:sizes(j));
        coef=robust_fit(design(rows,:),y(rows),dist(rows));
        if ~isempty(coef)
            errors(j)=median(abs(design(valid,:)*coef-y(valid)));
        end
    end
    best=min(errors);
    require_support(isfinite(best) && best<=tol*sqrt(numel(valid)));
    if best<1e-11
        count=min(sizes(errors<1e-11));
    else
        count=max(sizes(errors<=1.2*best));
    end
    rows=1:count;
    [coef,scatter,uncertainty]=robust_fit(design(rows,:),y(rows),dist(rows));
    require_support(~isempty(coef) && uncertainty<=tol);
    H=zeros(dim);
    H(sub2ind([dim dim],a,b))=coef(dim+2:end)/radius^2;
    fits{i}=struct('center',centers(i,:),'radius',dist(count),'value',coef(1),...
        'gradient',coef(2:dim+1)'/radius,'H',H+H','count',count,'scatter',scatter);
end
end

function [coef,scatter,uncertainty]=robust_fit(X,y,dist)
coef=[]; scatter=Inf; uncertainty=Inf;
if dist(end)<=0, return; end
spatial=(1-(dist/dist(end)).^3).^3;
weights=spatial;
for pass=1:3
    root=sqrt(weights);
    [U,S,V]=svd(bsxfun(@times,X,root),'econ');
    s=diag(S);
    if numel(s)<size(X,2) || s(end)<=1e-9*s(1)
        coef=[];
        return
    end
    linear=bsxfun(@times,bsxfun(@rdivide,V,s')*U',root');
    coef=linear*y;
    residual=abs(y-X*coef);
    mad=median(residual);
    if max(residual)<1e-12, break; end
    weights=spatial.*max(0,1-(residual/max(6*mad,1e-12)).^2).^2;
end
scatter=1.4826*mad;
uncertainty=scatter*norm(linear(1,:));
end

function cycle=refine(seed,local,dim,tol)
% Linearize simultaneous cycle closure. Sparse sums repeated coordinates.
cycle=seed;
p=numel(seed);
rows=repmat((1:p)',1,dim+1);
cols=1+mod(bsxfun(@minus,(0:p-1)',-1:dim-1),p);
for step=1:10
    s=states(cycle,dim);
    errorvec=circshift(cycle,-1);
    entries=[-ones(p,1),zeros(p,dim)];
    for j=1:p
        f=local{j};
        delta=s(j,:)-f.center;
        require_support(norm(delta)<=f.radius);
        change=delta*f.H;
        errorvec(j)=errorvec(j)-f.value-delta*(f.gradient+0.5*change)';
        entries(j,2:end)=f.gradient+change;
    end
    if max(abs(errorvec))<=tol*1e-8, return; end
    system=sparse(rows(:),cols(:),entries(:),p,p);
    cycle=cycle+system\errorvec;
    require_support(all(isfinite(cycle)) && max(abs(cycle-seed))<=2*tol);
end
require_support(false);
end

function result=assess(model,s,k,tol,margin)
[p,dim]=size(s);
fits=fit_phases(model,s,k,tol);
product=eye(dim);
shift=eye(dim);
next=circshift(s(:,1),-1);
result.residual=0;
for j=1:p
    f=fits{j};
    result.residual=max(result.residual,abs(next(j)-f.value));
    product=[f.gradient;shift(1:end-1,:)]*product;
    result.count(j)=f.count;
    result.scatter(j)=f.scatter;
end
require_support(result.residual<=tol && all(isfinite(product(:))));
result.multipliers=eig(product);
result.radius=max(abs(result.multipliers));
if result.radius>1+margin
    result.stability='unstable';
elseif result.radius<1-margin
    result.stability='stable';
else
    result.stability='inconclusive';
end
end
