function results=nta_analysis_batch(method,cfg,trials)
% Batch GUI trials store channels in rows. A single vector is one channel.
if ~iscell(trials), trials={trials}; end
results=cell(1,numel(trials));
for trial=1:numel(trials)
    data=trials{trial};
    if isvector(data), data=data(:); else, data=data.'; end
    for channel=1:size(data,2)
        cfg.channel=channel;
        results{trial}{channel}=nta_analysis_run(method,data,cfg);
    end
end
end
