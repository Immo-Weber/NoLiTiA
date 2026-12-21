function [ results ] = nta_MIkraskov( data1,data2,cfg )
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%Calculation of mutual information between two signals using a nearest neighbour estimator
%(Kraskov, 2004).
%   data1:                          input data, 1xN, double
%   data2:                          input data, 1xN, double
%CONFIGURATION STRUCTURE:
%   cfg.dims:                       embedding dimensions, 1x2, int, default: [2 2]
%   cfg.taus:                       embedding delays, 1x2, int, default: [0 0]
%   cfg.mass:                       number of nearest neighbours used for PDF estimation, 1x1, int,
%                                   default: 4
%   cfg.metric:                     distance norm 'euclidean' or 'maximum', char, default: 'maximum'
%   cfg.verbose:                    verbose level [1/0], 1x1, int, default: 1
%OUTPUT:
%   results.cfg:                    configuration structure
%   results.MI:                     Mutual information in nats, 1x1, double
%   results.lMI:                    Local mutual information , 1xN, double
%DEPENDENCIES:
%   amutibin, phasespace, neighsearch
%Author: Immo Weber, 2018
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'verbose')==1
    verbose                         =   cfg.verbose;
else
    verbose                         =   1;
end
%%%read in parameters%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'mass')==1
    mass                            =   cfg.mass;
else
    mass                            =   4;
end

if isfield(cfg,'dims')==1
    dims                            =   cfg.dims;
else
    dims                            =   [2 2];
end

if isfield(cfg,'taus')==1
    taus                            =   cfg.taus;
else
    taus                            =   [0 0];
end
if isfield(cfg,'metric')==1
    if strcmp(cfg.metric,'euclidean')==1
        metric                      =   1;
    elseif strcmp(cfg.metric,'maximum')==1
        metric                      =   2;
    end
else
    metric                          =   2;
    if verbose==1
        disp('No distance norm specified! Assigning default: maximum')
    end
end
%%%embedding of time series%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
assert(numel(data1)==numel(data2),'Inputs must share a time axis.');
cfgami.plt=0;
cfgami.verbose=verbose;
if taus(1)==0
    [resultsami1]                   =   nta_amutibin( data1,cfgami);
    taus(1)                         =   resultsami1.firstmin;
end
if taus(2)==0
    [resultsami2]                   =   nta_amutibin( data2,cfgami);
    taus(2)                         =   resultsami2.firstmin;
end

cfgs1.dim                           =   dims(1);
cfgs1.tau                           =   taus(1);
cfgs1.verbose                       =   verbose;

cfgs2.dim                           =   dims(2);
cfgs2.tau                           =   taus(2);
cfgs2.verbose                       =   verbose;

results1=nta_phasespace(data1,cfgs1);
results2=nta_phasespace(data2,cfgs2);
% Backward embeddings share their last timestamp.
N=min(size(results1.embTS,1),size(results2.embTS,1));
space1=results1.embTS(end-N+1:end,:);
space2=results2.embTS(end-N+1:end,:);
lMI=nta_ksg_local(space1,space2,mass,metric);
MI=mean(lMI);
cfg.taus=taus;
%%%generate output structure%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
results.cfg                         =   cfg;
results.MI                          =   MI;
results.lMI                         =   lMI;
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
end





