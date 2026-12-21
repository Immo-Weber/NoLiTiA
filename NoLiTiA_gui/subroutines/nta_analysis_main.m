function handles=nta_analysis_main(handles,method,cfg)
% Calculate before replacing the current display so Cancel keeps the old result.
assert(isfield(handles,'data') && ~isempty(handles.data),'Load data before calculating.');
if isvector(handles.data), handles.data=handles.data(:); end
if nargin<3, cfg=nta_analysis_settings(method,handles); end
if isempty(cfg), return; end
fig=ancestor(handles.axes4,'figure');
previous=get(fig,'Pointer');
cleanup=onCleanup(@() set(fig,'Pointer',previous));
set(fig,'Pointer','watch');
drawnow
if handles.recordstate
    [r,lines]=nta_analysis_run(method,handles.data,cfg);
else
    r=nta_analysis_run(method,handles.data,cfg);
end
key=method(5:end);
handles.results.(key)=r;
if handles.recordstate
    handles.record=[handles.record,lines];
end
plot(handles.axes3,handles.data(:,r.cfg.channel));
xlabel(handles.axes3,'Time (samples)');
ax=handles.axes4;
cla(ax,'reset');
if strcmp(method,'nta_upo')
    plot(ax,r.bincenters{1},r.histdiag,'LineWidth',1.5);
    xlabel(ax,'Diagonal bin center'); ylabel(ax,'Bin probability (%)');
    info={'Orbits',numel(r.orbits);'Rejected bins',numel(r.rejected_bins)};
    if isfield(r,'significance')
        count=0;
        if ~isempty(r.orbits), count=sum([r.orbits.significant]); end
        info=[info;{'Global p',r.significance.global_p;'Significant',count}];
    end
else
    plot(ax,r.periods,r.probability,'LineWidth',1.5);
    xlabel(ax,'Period (samples)'); ylabel(ax,'P(T)');
    info={'Returns',size(r.events,1);'Occupied bins',nnz(r.joint_counts)};
    if ~isempty(r.events)
        [~,ix]=max(r.probability);
        info=[info;{'Peak T',r.periods(ix);'Peak Hz',r.frequencies(ix)}];
    end
end
set(handles.results_table,'Data',info,'ColumnName',{'Measure','Value'});
nta_analysis_view(r);
end
