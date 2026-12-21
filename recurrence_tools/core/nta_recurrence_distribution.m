function out=nta_recurrence_distribution(data,radius,cfg)
% Joint recurrence mass P(T,A). Radius is absolute, fs is in Hz.
% Rows are periods in samples. Columns use cfg.amplitude_bins (count or edges).
% Events contain one-based start and return indices in the embedded series.
if nargin<3, cfg=struct(); end
assert(~isfield(cfg,'waveforms') || ~cfg.waveforms,'Waveforms are unavailable for joint distributions.');
defaults=struct('dim',2,'tau',1,'fs',1,'metric','euclidean','min_period',2,...
    'max_period',[],'first_only',true,'normalize',false,'amplitude','diameter',...
    'amplitude_bins',32,'matrix',[],'template',[]);
names=fieldnames(defaults);
for j=1:numel(names)
    key=names{j};
    if ~isfield(cfg,key), cfg.(key)=defaults.(key); end
end
validateattributes(data,{'numeric'},{'real','finite','vector','nonempty'});
validateattributes(radius,{'numeric'},{'real','scalar','finite','nonnegative'});
validateattributes(cfg.fs,{'numeric'},{'real','scalar','positive','finite'});
validateattributes(cfg.dim,{'numeric'},{'scalar','integer','positive'});
validateattributes(cfg.tau,{'numeric'},{'scalar','integer','positive'});
assert(any(strcmp(cfg.metric,{'maximum','euclidean'})),'Invalid metric.');
assert(any(strcmp(cfg.amplitude,{'diameter','paper','variance'})),'Invalid amplitude.');
if ~isempty(cfg.template)
    validateattributes(cfg.template,{'numeric'},{'real','finite','vector'});
    assert(max(cfg.template)>min(cfg.template),'Constant template.');
end
n=numel(data)-(cfg.dim-1)*cfg.tau;
if isempty(cfg.max_period), cfg.max_period=n-1; end
validateattributes(cfg.min_period,{'numeric'},{'scalar','integer','>=',2});
validateattributes(cfg.max_period,{'numeric'},{'scalar','integer','>=',cfg.min_period,'<',n});
if ~isempty(cfg.matrix)
    assert(islogical(cfg.matrix) && isequal(size(cfg.matrix),[n n]),...
        'Expected an aligned logical recurrence matrix (true for a hit).');
end
embedded=nta_phasespace(double(data),struct('dim',cfg.dim,'tau',cfg.tau,'verbose',0));
z=embedded.embTS;
% Stream one column at a time to avoid storing a full distance matrix.
pairs=cell(n,1);
for col=1:n
    if isempty(cfg.matrix)
        delta=bsxfun(@minus,z(col:end,:),z(col,:));
        if strcmp(cfg.metric,'maximum')
            distance=max(abs(delta),[],2);
        else
            distance=sqrt(sum(delta.^2,2));
        end
        hits=find(distance<=radius)+col-1;
    else
        hits=find(cfg.matrix(col:end,col))+col-1;
    end
    gaps=find(diff(hits)>1);
    if isempty(gaps), continue; end
    if cfg.first_only, gaps=gaps(1); end
    period=hits(gaps+1)-hits(gaps);
    gaps=gaps(period>=cfg.min_period & period<=cfg.max_period);
    if ~isempty(gaps), pairs{col}=[hits(gaps),hits(gaps+1)]; end
end
events=reshape(vertcat(pairs{:}),[],2);
values=zeros(size(events,1),1);
for i=1:numel(values)
    segment=z(events(i,1):events(i,2),:);
    values(i)=event_amplitude(segment,cfg);
end
edges=bin_edges(values,cfg.amplitude_bins);
T=(cfg.min_period:cfg.max_period)';
shape=[numel(T),numel(edges)-1];
rows=diff(events,1,2)-T(1)+1;
[~,cols]=histc(values,edges);
cols(cols==numel(edges))=numel(edges)-1;
counts=accumarray([rows,cols(:)],ones(size(values)),shape);
sums=accumarray([rows,cols(:)],values,shape);
totals=sum(counts,2);
weights=totals;
if cfg.normalize, weights=weights./(n-T); end
prob=weights/sum(weights);
raw=accumarray(rows,values,[numel(T),1])./max(totals,1);
fractions=bsxfun(@rdivide,counts,max(totals,1));
out.periods=T;
out.frequencies=cfg.fs./T;
out.amplitude_edges=edges;
out.joint_counts=counts;
out.joint_probability=bsxfun(@times,prob,fractions);
fractions(totals==0,:)=NaN;
out.conditional_probability=fractions;
out.probability=prob;
out.raw_amplitude=raw;
out.weighted_amplitude=prob.*raw;
ss=accumarray(rows,(values-raw(rows)).^2,[numel(T),1]);
out.amplitude_std=sqrt(ss./totals);
out.bin_mean_amplitude=sums./max(counts,1);
out.events=events;
out.event_amplitudes=values;
end

function a=event_amplitude(z,cfg)
span=max(max(z,[],1)-min(z,[],1));
switch cfg.amplitude
    case 'diameter'
        a=span/2;
    case 'variance'
        a=max(eig(cov(z)));
    case 'paper'
        a=span;
        if strcmp(cfg.metric,'euclidean')
            for j=1:size(z,1)-1
                delta=bsxfun(@minus,z(j+1:end,:),z(j,:));
                a=max(a,sqrt(max(sum(delta.^2,2))));
            end
        end
end
if ~isempty(cfg.template)
    wave=z(1:end-1,1);
    wave=wave-mean(wave);
    n=numel(wave);
    ref=interp1(linspace(0,1,numel(cfg.template)),cfg.template(:),linspace(0,1,5*n));
    best=0;
    for j=1:numel(ref)-n+1
        segment=ref(j:j+n-1);
        segment=segment(:)-mean(segment);
        scale=norm(segment)*norm(wave);
        if scale>0, best=max(best,(segment'*wave)/scale); end
    end
    a=a*min(1,best)^5;
end
end

function edges=bin_edges(values,bins)
validateattributes(bins,{'numeric'},{'real','finite','vector','nonempty'});
if isscalar(bins)
    validateattributes(bins,{'numeric'},{'positive','integer'});
    if isempty(values)
        edges=linspace(0,1,bins+1);
    else
        lo=min(values); hi=max(values);
        scale=max([1;abs(values)]);
        if hi-lo<=2*bins*eps(scale)
            center=lo+(hi-lo)/2;
            edges=linspace(center-scale/2,center+scale/2,bins+1);
            if mod(bins,2)==0, edges=edges+scale/(2*bins); end
        else
            edges=linspace(lo,hi,bins+1);
        end
    end
else
    edges=bins(:)';
end
assert(all(diff(edges)>0) && all(values>=edges(1) & values<=edges(end)),...
    'Edges must increase strictly and cover every event amplitude.');
end
