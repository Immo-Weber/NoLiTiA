function [results]=nta_MImatrix(data,cfg)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%Column-wise calculation of mutual information using two estimators. 
%   data:                           input data, NxM, double
%CONFIGURATION STRUCTURE:
%   cfg.mode:                       estimator type: bin ['bin'] or nearest neighbour ['nn'],char, default: 'bin'
%   Parameters for bin estimator:
%       cfg.numbin:                 number of bins,  1x1, int, default: 0
%   Parameters for nearest neighbour estimator:
%       cfg.dims:                   embedding dimensions, 1x2, int, default: [2 2]
%       cfg.taus:                   embedding delays, 1x2, int, default: [1 1]
%       cfg.mass:                   number of nearest neighbours used for PDF estimation, 1x1, int,
%                                   default:  4
%       cfg.plt:                    plot results yes/no [1/0], 1x1, int, default: 1
%       cfg.verbose:                verbose level [1/0], 1x1, int, default: 1
%OUTPUT:
%   results.cfg:                    configuration structure
%   results.MIMaabs:                Mutual information Matrix (absolute values), MxM, double
%   results.MIManorm:               Mutual information Matrix (normalized), MxM, double
%DEPENDENCIES:
%   MIkraskov, MIbin
%Author: Immo Weber, 2018
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'verbose')==1
    verbose                         =   cfg.verbose;
else
    verbose                         =   1;
end
%%%read in parameters%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'mode')==1
    mode                            =   cfg.mode;
else
    mode='bin';
end
numcol=size(data,2);
if strcmp(mode,'nn')
    if ~isfield(cfg,'taus'), cfg.taus=[1 1]; end
    if ~isfield(cfg,'dims'), cfg.dims=[2 2]; end
    if ~isfield(cfg,'mass'), cfg.mass=4; end
end
if isfield(cfg,'plt')==1
plt                                 =   cfg.plt;
else
    plt                             =   1;
end
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
MImaabs=zeros(numcol);
denominator=zeros(numcol);
for i=1:numcol
    for j=1:numcol
        if strcmp(mode,'nn')
            pair=nta_MIkraskov(data(:,i),data(:,j),cfg);
        elseif strcmp(mode,'bin')
            pair=nta_MIbin(data(:,i),data(:,j),cfg);
            denominator(i,j)=pair.Hx+pair.Hy;
        else
            error('Unknown MI mode.');
        end
        MImaabs(i,j)=pair.MI;
    end
end
if strcmp(mode,'nn')
    % Preserve the legacy self-MI scaling for nearest neighbours.
    denominator=bsxfun(@plus,diag(MImaabs),diag(MImaabs)');
end
MIma=2*MImaabs./denominator;
%%%plot results%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if plt==1
    imagesc(1:numcol,1:numcol,MIma)
    axis square
    colorbar
    xlabel('Variable No','fontsize',12);
    ylabel('Variable No','fontsize',12);
    set(gca,'Xtick',1:1:numcol)
    set(gca,'Ytick',1:1:numcol)
    a                               =   get(gca,'XTickLabel');
    set(gca,'XTickLabel',a,'FontName','Times','fontsize',18)
    b                               =   get(gca,'YTickLabel');
    set(gca,'YTickLabel',b,'FontName','Times','fontsize',18)
end
%%%generate output structure%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
results.cfg                         =   cfg;
results.MImanorm                    =   MIma;
results.MImaabs                     =   MImaabs;
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
end
