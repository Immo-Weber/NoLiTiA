function [results] = nta_nolitia_cbpa(data1,data2,cfg)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
verbose=1;
if isfield(cfg,'verbose'), verbose=cfg.verbose; end
method=cfg.method;
outputvar=cfg.outputvar;
if isfield(cfg,'numperm')==1
    numperm=cfg.numperm;
else
    numperm=1000;
    if verbose==1
        disp('No number of permutations specified! Assigning default: 1000 permutations.')
    end
end

if isfield(cfg,'vars')==1
    vars=cfg.vars;
else
    vars=1;
    if verbose==1
        disp('No variables specified! Assigning default: first')
    end
end

if isfield(cfg,'alpha')==1
    alpha=cfg.alpha;
else
    alpha=0.05;
    if verbose==1
        disp('No total alpha level specified! Assigning default: 0.05')
    end
end

if isfield(cfg,'clustalpha')==1
    clustalpha=cfg.clustalpha;
else
    clustalpha=0.05;
    if verbose==1
        disp('No alpha level for clusters specified! Assigning default: 0.05')
    end
end

if isfield(cfg,'maxcluster')==1
    maxcluster=cfg.maxcluster;
else
    maxcluster='sumt';
    %     if verbose==1
    %         disp('No alpha level specified! Assigning default: 0.05')
    %     end
end

if isfield(cfg,'plt')==1
    plt=cfg.plt;
else
    plt=0;
    if verbose==1
        disp('Plotting options not specified! Assigning default: no plotting.')
    end
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
numdatasets=length(data1);
assert(numdatasets==numel(data2),'Paired samples required.');
assert(any(strcmpi(maxcluster,{'sizec','sumt'})),'Invalid cluster statistic.');
for numvar=1:numel(vars)
    a=observations(data1,method,vars(numvar),outputvar);
    b=observations(data2,method,vars(numvar),outputvar);
    n=size(a,1);
    observed=nta_nolitia_t_values(a,b,1,n);
    threshold=tinv(1-clustalpha/2,n-1);
    [pos,posIds]=clusters(squeeze(observed.stat),threshold,maxcluster);
    [neg,negIds]=clusters(-squeeze(observed.stat),threshold,maxcluster);
    if numvar==1
        signs=1-2*(rand(n,numperm)<0.5);
    end
    null=zeros(1,numperm);
    delta=a-b;
    for k=1:numperm
        shuffled=bsxfun(@times,delta,signs(:,k));
        t=nta_nolitia_t_values(shuffled,zeros(size(delta)),1,n);
        values=squeeze(t.stat);
        null(k)=max([0,clusters(values,threshold,maxcluster), ...
                         clusters(-values,threshold,maxcluster)]);
    end
    results.pos_cluster(numvar)=evaluate(pos,posIds,null,alpha);
    results.neg_cluster(numvar)=evaluate(neg,negIds,null,alpha);
    results.averages(:,1,numvar)=reshape(mean(a,1),[],1);
    results.averages(:,2,numvar)=reshape(mean(b,1),[],1);
end
    results.cfg=cfg;
    
    
    if plt==1
        for numvar=1:length(vars)
            figure
            minval=min(min(results.averages(:,:,numvar)));
            maxval=max(max(results.averages(:,:,numvar)));
            plot(results.averages(:,1,numvar),'r');
            hold on
            plot(results.averages(:,2,numvar),'g');
            xlabel('Time [samples]','Fontsize',12)
            ylabel('Variable','Fontsize',12)
            title('Cluster-statistics')
            legend('group 1', 'group 2')
            
            if isfield(results,'pos_cluster')==1
                sigind=find(results.pos_cluster(numvar).sig==1);
                for i=1:length(sigind)
                    patch([results.pos_cluster(numvar).ids{sigind(i)}(1) results.pos_cluster(numvar).ids{sigind(i)}(end) results.pos_cluster(numvar).ids{sigind(i)}(end) results.pos_cluster(numvar).ids{sigind(i)}(1)],[minval minval maxval maxval],'g','FaceAlpha',.3)
                    text(results.pos_cluster(numvar).ids{sigind(i)}(1),maxval,['pos. cluster ' num2str(i) ': p=' num2str(results.pos_cluster(numvar).p(sigind(i)))] )
                end
            end
            
            if isfield(results,'neg_cluster')==1
                sigind=find(results.neg_cluster(numvar).sig==1);
                for i=1:length(sigind)
                    patch([results.neg_cluster(numvar).ids{sigind(i)}(1) results.neg_cluster(numvar).ids{sigind(i)}(end) results.neg_cluster(numvar).ids{sigind(i)}(end) results.neg_cluster(numvar).ids{sigind(i)}(1)],[minval minval maxval maxval],'r','FaceAlpha',.3)
                    text(results.neg_cluster(numvar).ids{sigind(i)}(1),maxval,['neg. cluster ' num2str(i) ': p=' num2str(results.neg_cluster(numvar).p(sigind(i)))] )
                end
                
            end
        title(['variable: ' num2str(numvar)])    
        end
    end

end



function out=observations(group,method,var,field)
for i=1:numel(group)
    methods=group{i}.methods;
    records=methods(strcmp({methods.methodnames},method)).results;
    samples=cell(1,numel(records));
    for r=1:numel(records)
        v=records{r}{var}.(field);
        if isvector(v), v=v(:); end
        samples{r}=reshape(v,1,size(v,1),size(v,2));
    end
    values=cat(1,samples{:});
    if numel(group)==1
        out=values;
    else
        out(i,:,:)=mean(values,1);
    end
end
end

function [scores,ids]=clusters(t,threshold,mode)
mask=t>threshold;
if ~any(mask(:))
    scores=[]; ids={}; return
end
if isvector(mask)
    edges=diff([false;mask(:);false]);
    ids=arrayfun(@(a,b) a:b,find(edges==1),find(edges==-1)-1,'UniformOutput',false);
elseif exist('bwconncomp','file')
    cc=bwconncomp(mask,4);
    ids=cc.PixelIdxList;
else
    cc=connsets7(mask);
    ids=cc.PixelIdxList;
end
ids=reshape(ids,1,[]);
if strcmpi(mode,'sizec')
    scores=cellfun(@numel,ids);
else
    scores=cellfun(@(idx) sum(t(idx)),ids);
end
[scores,order]=sort(scores,'descend');
ids=ids(order);
end

function out=evaluate(scores,ids,null,alpha)
out.ids=ids;
out.p=arrayfun(@(s) (1+sum(null>=s))/(numel(null)+1),scores);
out.sig=out.p<alpha;
end
