function [results]=nta_timerev(data,cfg)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%Test for time reversibility. In conjunction with appropriate surrogates,
%timerev can be used to test for nonlinearity (H0 = linear dynamics, alpha=0.05). 
%Forward increments standardized by the sample standard deviation.
%   data:                           dataset, 1xN, double
%CONFIGURATION STRUCTURE:
%   cfg.lag:                        positive delays, vector, default: 1
%   cfg.numsurr:                    number of surrogates, 1x1, int, default: 100
%   cfg.surrmode:
%       mode==1                         random shuffling
%       mode==2                         phase randomization
%       mode==3                         amplitude adjusted phase randomization
%       mode==4                         cut time series at random point and flip second half
%       mode==5                         cut time series at random point and switch halves, 1x1,  int,
%                                       default: 2
%   cfg.numit:                      Number of iterations for amplitude adjustement
%                                   (mode==3),1x1,int, default: 10
%   cfg.verbose:                    verbose level [1/0], 1x1, int, default: 1
%OUTPUT:
%   results.cfg:                    configuration structure
%   results.Qt:                     time reversibility statistic
%   results.Qtsurr:                 one row per lag, one column per surrogate
%   results.zstat:                  z-score of surrogate test
%   results.sig:                    H0 rejected [1] or not [0] (two-sided)
%   results.p:                      empirical two-sided p-value per lag
%DEPENDENCIES:
%   surrogates
%Author: Immo Weber, 2018
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'verbose')==1
    verbose                         =   cfg.verbose;
else
    verbose                         =   1;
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
if isfield(cfg,'lag')==1
    lag                             =   cfg.lag;
else
    lag                             =   1;
    if verbose==1
        disp('No lag specified. Assigning default: 1')
    end
end
if isfield(cfg,'numsurr')==1
    numsurr                         =   cfg.numsurr;
else
    numsurr                         =   100;
    if verbose==1
        disp('No number of surrogates specified. Assigning default: 100')
    end
end
if isfield(cfg,'surrmode')==1
    mode                            =   cfg.surrmode;
else
    mode                            =   2;
    if verbose==1
        disp('No surrogate mode specified. Assigning default: 2 (phase-randomization)')
    end
end
if isfield(cfg,'numit')==1
    numit                           =   cfg.numit;
else
    numit                           =   10;
end
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
results                             =   [];

[data,nodata]                       =   checkdatainteg(data,cfg,verbose);
if nodata==1
    return
end
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

x=zscore(data(:));
lag=lag(:)';
assert(all(lag>=1 & lag==floor(lag) & lag<numel(x)),'Invalid lag.');
cfgsurr=struct('mode',mode,'numit',numit,'verbose',0);
stat=@(v,h) mean((v(1+h:end)-v(1:end-h)).^3);
Qt=arrayfun(@(h) stat(x,h),lag);
Qtsurr=zeros(numel(lag),numsurr);
for i=1:numsurr
    sample=nta_surrogates(x,cfgsurr);
    temp=zscore(sample.surr);
    Qtsurr(:,i)=arrayfun(@(h) stat(temp,h),lag)';
end
p=ones(size(lag));
zstat=nan(size(lag));
if numsurr>0
    zstat=(Qt-mean(Qtsurr,2)')./std(Qtsurr,0,2)';
    extreme=bsxfun(@ge,abs(Qtsurr),abs(Qt(:)));
    p=(1+sum(extreme,2)')/(numsurr+1);
end
sig=p<0.05;
%%%generate output structure%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
results.cfg                         =   cfg;
results.Qt                          =   Qt;
results.Qtsurr                      =   Qtsurr;
results.zstat                       =   zstat;
results.sig                         =   sig;
results.p                           =   p;
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% 
end
