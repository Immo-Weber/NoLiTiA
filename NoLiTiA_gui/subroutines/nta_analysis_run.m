function [result,lines]=nta_analysis_run(method,data,cfg)
% Shared execution for the GUIDE workbench and individual batch channels.
channel=1;
if isfield(cfg,'channel')
    channel=cfg.channel;
    cfg=rmfield(cfg,'channel');
end
if isvector(data), data=data(:); end
assert(isnumeric(data) && ismatrix(data) && ~isempty(data),'Load a numeric time series first.');
x=data(:,channel);
assert(all(isfinite(x)) && isreal(x),'Choose a finite, real-valued signal.');
if nargout>1
    lines={'cfg=struct();','if isvector(data), data=data(:); end'};
    names=fieldnames(cfg);
    for j=1:numel(names)
        key=names{j};
        v=cfg.(key);
        if ischar(v)
            literal=['''' strrep(v,'''','''''') ''''];
        else
            literal=mat2str(v,17);
        end
        lines{end+1}=sprintf('cfg.%s=%s;',key,literal);
    end
end
switch method
    case 'nta_upo'
        if nargout>1
            % Replay both stochastic perturbations and surrogate draws.
            seed=randi(2^31-1);
            previous=rng;
            restore=onCleanup(@() rng(previous));
            rng(seed,'twister');
            lines{end+1}='upoPreviousRng=rng;';
            lines{end+1}=sprintf('rng(%d,''twister'');',seed);
        end
        result=nta_upo(x,cfg);
        if nargout>1
            lines{end+1}=sprintf('results=nta_upo(data(:,%d),cfg);',channel);
            lines{end+1}='rng(upoPreviousRng); clear upoPreviousRng;';
        end
    case 'nta_recurrence_distribution'
        result=nta_recurrence_distribution(x,cfg.radius,cfg);
        result.cfg=cfg;
        if nargout>1
            lines{end+1}=sprintf('results=nta_recurrence_distribution(data(:,%d),cfg.radius,cfg);',channel);
            lines{end+1}='results.cfg=cfg;';
        end
    otherwise
        error('Unknown analysis.');
end
result.cfg.channel=channel;
if nargout>1
    lines{end+1}=sprintf('results.cfg.channel=%d;',channel);
    lines{end+1}=sprintf('results_final.%s=results;',method(5:end));
end
end
