function [results] = nta_upo( data,cfg )
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%Function to detect unstable periodic orbits in 2-dimensional phase-space (experimental).
%See (So et al. 1996) for reference.
%   data:                               input data, 1xN, double
%CONFIGURATION STRUCTURE:
%   cfg.verify: verify cycles by adaptive local regression (default false)
%   cfg.orbit_fit: 'adaptive' enables verification unless verify is false
%   cfg.orbit_dim, orbit_neighbors: consecutive coordinates and minimum k (2, 32)
%   cfg.orbit_tol: tolerance as a fraction of signal range (0.01)
%   cfg.stability_margin: inconclusive band around unit spectral radius (0.05)
%   cfg.tau:                            embedding delay, 1x1, int, default: 0
%   cfg.numit:                          number of iterations for upo transform, 1x1, int, default: 200
%   cfg.perturbation:                   tensor coefficient bound, default 5 (0 disables noise)
%   cfg.bins:                           number of bins per dimension, 1x2, int, default: [20 20]
%   cfg.numsurr:                        number of surrogates for statistics, 1x1, int, default: 0
%   cfg.surrmode:                       type of surrogate:
%       mode==1                             random shuffling
%       mode==2                             phase randomization
%       mode==3                             amplitude adjusted phase randomization
%       mode==4                             cut time series at random point and flip second half
%       mode==5                             cut time series at random point and switch halves, 1x1,  int,
%                                           default: 2
%   cfg.plt:                             plot yes/no  [1/0], 1x1, int, default: 1
%   cfg.verbose:                         verbose level [1/0], 1x1, int, default: 1
%OUTPUT:
%   results.orbits, results.rejected_bins: verified cycles and unsupported
%   peaks when verification is enabled. MATLAB bin indices start at one.
%   results.cfg:                        configuration structure
%   results.bincenters:                 center coordinates of histogram bins
%   results.countorig:                  normalized histogram counts of original phase-space
%   results.counttrans:                 normalized histogram counts of transformed phase-space
%   results.countsurr:                  normalized histogram counts of surrogates
%   results.statcount:                  z-score map of transformed phase space
%   results.histdiag:                   probabilities of center diagonal states of original and transformed phase-spaces
%   results.histdiagzscores:            zscore stats of center diagonal of transformed phase-spaces
%DEPENDENCIES:
%   amutibin, phasespace, surrogates
%Author: Immo Weber, 2018
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'verbose')==1
    verbose                             =   cfg.verbose;
else
    verbose                             =   1;
end
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if verbose==1
disp('                                                 ');
disp('       _  __       __    _  ______ _  ___        ');
disp('      / |/ /___   / /   (_)/_  __/(_)/ _ |       ');
disp('     /    // _ \ / /__ / /  / /  / // __ |       ');
disp('    /_/|_/ \___//____//_/  /_/  /_//_/ |_|       ');
disp('                                                 ');
end
%%%read in parameters%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'tau')==1
    tau                                 =   cfg.tau;
else
    tau                                 =   0;
    if verbose==1
        disp('No tau specified. Assigning default: 0')
    end
end
if isfield(cfg,'numit')==1
    numit                               =   cfg.numit;
else
    numit                               =   200;
    if verbose==1
        disp('No number of iterations specified. Assigning default: 200')
    end
end
if isfield(cfg,'bins')==1
    binx                                =   cfg.bins(1);
    biny                                =   cfg.bins(end);
else
    binx                                =   20;
    biny                                =   20;
    if verbose==1
        disp('No number of bins specified. Assigning default: [20 20]')
    end
end
if isfield(cfg,'numsurr')==1
    numsurr                             =   cfg.numsurr;
else
    numsurr                             =   0;
    if verbose==1
        disp('No number of surrogates specified. Assigning default: 0')
    end
end
if isfield(cfg,'surrmode')==1
    surrmode                            =   cfg.surrmode;
else
    surrmode                            =   2;
    if verbose==1
        disp('No surrogate type specified. Assigning default: 2 (phase shuffling)')
    end
end

if isfield(cfg,'plt')==1
    plt                                 =   cfg.plt;
else
    plt                                 =   1;
end
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
dim=2;
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
results                                 =   [];
verify=isfield(cfg,'orbit_fit');
if isfield(cfg,'verify'), verify=cfg.verify; end
if verify
    validateattributes(data,{'numeric'},{'real','finite','vector','nonempty'});
    assert(~isfield(cfg,'orbit_fit') || strcmp(cfg.orbit_fit,'adaptive'),...
        'MATLAB verification supports orbit_fit=adaptive.');
    cfg.orbit_fit='adaptive';
end

[data,nodata]                           =   checkdatainteg(data,cfg,verbose);
if nodata==1
    return
end
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%if no Tau is provided the first minimum of the auto mutual information%%
%%%is used%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if tau==0
    cfgami.numbin                       =   10;
    cfgami.time                         =   length(data)/2;
    cfgami.plt                          =   0;
    cfgami.verbose                      =   verbose;
    [resultsami ]                       =   nta_amutibin( data,cfgami);
    tau                                 =   resultsami.firstmin;
    if verbose==1
        disp(['The best lag is probably' ' ' num2str(tau)])
    end
end
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

assert(tau>=1 && tau==floor(tau) && length(data)>4*tau,'Invalid delay.');
assert(numit>=1 && numit==floor(numit),'Invalid iteration count.');
assert(binx==biny && binx>=2,'Use equal bin counts for diagonal comparisons.');
strength=5;
if isfield(cfg,'perturbation'), strength=cfg.perturbation; end
validateattributes(strength,{'numeric'},{'scalar','finite','real','nonnegative'});
lo=min(data); hi=max(data);
assert(hi>lo,'Constant signal.');
edges=linspace(lo,hi,binx+1);
centers=(edges(1:end-1)+edges(2:end))/2;
mid={centers,centers};
mid2=mid;
countsurr=[];
cfgs.dim                                =   dim;
cfgs.tau                                =   tau;
cfgs.it                                 =   0;
cfgs.backward                           =   1;
cfgs.verbose                            =   0;
results                                 =   nta_phasespace(data,cfgs);
space                                   =   results.embTS;
%space=fliplr(space);%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
countorig=density(space,edges);
counttrans=transformed(space,tau,numit,strength,edges);
histdiag=[diag(countorig),diag(counttrans)];
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if numsurr==0
       
    if plt==1
        figure
        plot(mid{1,1}(:),histdiag(:,1),'linewidth',2)
        hold on
        plot(mid{1,1}(:),histdiag(:,2),'r','linewidth',2)
        legend('original','transformed')
        xlabel('x','fontsize',12)
        ylabel('p(x)','fontsize',12)
        title('Diagonal of phase-space histogram')
        a                               =   get(gca,'XTickLabel');
        set(gca,'XTickLabel',a,'FontName','Times','fontsize',18)
        b                               =   get(gca,'YTickLabel');
        set(gca,'YTickLabel',b,'FontName','Times','fontsize',18)
        hold off
        figure        
        subplot(1,2,2)        
        surf(mid{1,1}(:),mid{1,2}(:),counttrans','EdgeAlpha',0);
        axis tight
        title('Transformed phase-space histogram')
        view(0,90)
        xlabel('X-Axis','fontsize',12)
        ylabel('Y-Axis','fontsize',12)
        subplot(1,2,1)
        surf(mid2{1,1}(:),mid2{1,2}(:),countorig','EdgeAlpha',0);
        axis tight
        title('Original phase-space histogram')
        view(0,90)
        xlabel('X-Axis','fontsize',12)
        ylabel('Y-Axis','fontsize',12)        
    end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% 
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
elseif numsurr ~=0
    countsurr=zeros(binx,biny,numsurr);
    cfgsurr.mode                        =   surrmode;
    cfgsurr.numit                       =   10;
    reverseStr                          =   '';
    for surrv=1:numsurr
        
        [resultssurr]                   =   nta_surrogates(data',cfgsurr);
        imagev=resultssurr.surr;
        results2                        =   nta_phasespace(imagev,cfgs);
        space2                          =   results2.embTS;
        %space2=fliplr(space2);%%%%%%%%%%%%%%%
        countsurr(:,:,surrv)=transformed(space2,tau,numit,strength,edges);
        if verbose==1 
        percentDone                     =   100 * surrv / numsurr;
        msg                             =   sprintf('Percent done: %3.1f', percentDone);
        fprintf([reverseStr, msg]);
        reverseStr                      =   repmat(sprintf('\b'), 1, length(msg));
        end
%         disp(['Percent done: ' num2str(percentDone) ' %'])
    end
   
    %% 
    countsurr                           =   single(countsurr);
    meancountsurr                       =   mean(countsurr,dim+1);
    stdcountsurr                        =   std(countsurr,0,dim+1);
    statcount                           =   (counttrans-meancountsurr)./stdcountsurr;
    statcount(stdcountsurr==0)=NaN;
    
    histdiagzscores=diag(statcount)';
    results.histdiagzscores             =   histdiagzscores;
    results.statcount                   =   statcount;
    if plt==1
        figure
        plot(mid{1,1}(:),histdiag(:,1),'linewidth',2)
        hold on
        plot(mid{1,1}(:),histdiag(:,2),'r','linewidth',2)
        legend('Original','Transformed')
        xlabel('x [arb.]','fontsize',12)
        ylabel('p(x) [arb.]','fontsize',12)
        title('Diagonal of phase-space histogram')
        a                               =   get(gca,'XTickLabel');
        set(gca,'XTickLabel',a,'FontName','Times','fontsize',18)
        b                               =   get(gca,'YTickLabel');
        set(gca,'YTickLabel',b,'FontName','Times','fontsize',18)
        hold off        
        figure
        surf(mid{1,1}(:),mid{1,2}(:),statcount','EdgeAlpha',0);
        view(0,90)
        axis tight
    end
end
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

%%%generate output structure%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
cfg.tau=tau;
results.cfg=cfg;
results.cfg.mid2                        =   mid2;
results.bincenters                      =   mid;
results.countorig                       =   countorig;
results.counttrans                      =   counttrans;
results.countsurr                       =   countsurr;
results.histdiag                        =   histdiag;
if verify
    [results.orbits,results.rejected_bins]=nta_adaptive_orbits(data,results,cfg);
end
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
end
function avg=transformed(space,h,reps,strength,edges)
% So et al. (1997), equations 1, 3, 4 and 20, applied to the h-step map.
z=space';
idx=1+h:size(z,2)-2*h;
delta=z(:,idx+h)-z(:,idx);
J=nan(2,2,numel(idx));
for k=1:numel(idx)
    i=idx(k);
    X=[z(:,i-h)-z(:,i),delta(:,k)];
    Y=[-delta(1,k),z(1,i+2*h)-z(1,i+h)];
    if rcond(X)>eps
        J(:,:,k)=[Y/X;1 0];
    end
end
avg=zeros(numel(edges)-1);
for rep=1:reps
    points=nan(numel(idx),2);
    for k=1:numel(idx)
        if ~isfinite(J(1,1,k)), continue; end
        d=delta(:,k);
        A=eye(2)-J(:,:,k);
        if strength>0
            R=strength*(2*rand(2,2,2)-1);
            A=A-R(:,:,1)*d(1)-R(:,:,2)*d(2);
        end
        if rcond(A)>eps
            points(k,:)=(z(:,idx(k))+A\d)';
        end
    end
    avg=avg+density(points,edges)/reps;
end
end

function p=density(points,edges)
n=numel(edges)-1;
[~,bins]=histc(points,edges,1);
bins(bins==n+1)=n;
valid=all(bins>0,2);
assert(any(valid),'No valid points in the histogram range.');
p=100*accumarray(bins(valid,:),1,[n n])/sum(valid);
end
