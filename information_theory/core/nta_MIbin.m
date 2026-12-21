function [ results ] = nta_MIbin(data1,data2,cfg)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%Calculation of mutual information between two signal using a binning
%estimator.
%   data1:                      input data, 1xN, double
%   data1:                      input data, 1xM, double
%%CONFIGURATION STRUCTURE:
%   cfg.numbin:                 number of bins,  1x1, int, default: 0 (optimization using Freedman-Diaconis rule)
%   cfg.verbose:                verbose level [1/0], 1x1, int, default: 1
%OUTPUT:
%   results.cfg:                configuration structure
%   results.MI:                 Mutual information [bit], 1x1, double
%   results.lMI:                Local mutual information [bit], 1xN, double
%   results.jp:                 Joint probabilities, numbin x numbin
%   results.m1:                 marginal probability 1, 1xnumbin
%   results.m2:                 marginal probability 2,1xnumbin
%DEPENDENCIES:
%   freeddiac
%Author: Immo Weber, 2018
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'verbose')==1
    verbose                     =   cfg.verbose;
else
    verbose                     =   1;
end
%%%read in parameters%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'numbin')==1
    numbin                      =   cfg.numbin;
else
    numbin                      =   0;
    if verbose==1
        disp('No number of bins specified! Assigning default: 0 (optimization)')
    end
end
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% data1=(data1-mean(data1))./std(data1);
% data2=(data2-mean(data2))./std(data2);


assert(isvector(data1) && isvector(data2) && numel(data1)==numel(data2), ...
    'Inputs must be vectors of equal length.');
data1=data1(:);
data2=data2(:);
valid=~isnan(data1) & ~isnan(data2);
data1=data1(valid);
data2=data2(valid);
assert(~isempty(data1),'No paired observations.');


    


if numbin==0
    numbin1                     =   nta_freeddiac(data1);
    numbin2                     =   nta_freeddiac(data2);
    numbin                      =   min([numbin1 numbin2]);
end

if ~isfinite(numbin) || numbin<1
    numbin                      =   2;
end


[N,Xedges,Yedges,binX,binY]     =   histcounts2(data1,data2,[numbin numbin]);

bindata1                        =   Xedges(2)-Xedges(1);
bindata2                        =   Yedges(2)-Yedges(1);

%%%estimation of p(x,y)%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Keep density outputs for callers. MI depends only on probability masses.
n=sum(N(:));
nx=sum(N,2);
ny=sum(N,1);
results.jp=N/(n*bindata1*bindata2);
results.m1=nx'/(n*bindata1);
results.m2=ny/(n*bindata2);
idx=sub2ind(size(N),binX(:),binY(:));
local=log2(n*N(idx)./(nx(binX(:)).*reshape(ny(binY),[],1)));
lMI=local(:)';
results.MI=mean(lMI);
% Use the same paired observations and binning for normalized MI.
px=nx(nx>0)/n;
py=ny(ny>0)/n;
results.Hx=-sum(px.*log2(px));
results.Hy=-sum(py.*log2(py));
%%%generate output structure%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
results.cfg                     =   cfg;
results.lMI                     =   lMI;
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
end
