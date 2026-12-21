function fig=nta_analysis_view(r,field)
% Open a non-modal result inspector for one signal or batch channel.
if nargin<2, field=''; end
joint=isfield(r,'joint_probability');
if joint
    caption='Recurrence distribution P(T,A)';
    views={'Joint probability P(T,A)','Conditional probability P(A|T)','Event counts','Mean amplitude by bin','Period probability P(T)','Individual events'};
    keys={'joint_probability','conditional_probability','joint_counts','bin_mean_amplitude','probability','events'};
    note=sprintf('%d returns   |   %d amplitude bins   |   %.5g Hz   |   %s amplitude',...
        size(r.events,1),numel(r.amplitude_edges)-1,r.cfg.fs,r.cfg.amplitude);
    if isempty(r.events), note='No complete returns in this period range. Try another radius or period range.'; end
else
    caption='Adaptive periodic orbits';
    views={'Density and orbit peaks','Reconstructed cycles'};
    keys={'orbits','states'};
    note=sprintf('Tau %d   |   %d orbits   |   %d unsupported peaks',r.cfg.tau,numel(r.orbits),numel(r.rejected_bins));
    if isfield(r,'significance')
        s=r.significance;
        views=[views,{'Adjusted p-values','Excess over surrogate mean'}];
        keys=[keys,{'significance','excess'}];
        note=sprintf('%s   |   %d %s   |   Global p %.4g   |   Alpha %.4g',note,...
            numel(s.null_maxima),upper(s.method),s.global_p,s.alpha);
    else
        note=[note '   |   Surrogate test off'];
    end
end
index=find(strcmp(keys,field),1);
if isempty(index), index=1; end
ink=[0.10 0.18 0.27]; bg=[0.97 0.98 0.99];
fig=figure('Name',caption,'NumberTitle','off','Color',bg,'MenuBar','none',...
    'ToolBar','figure','Tag','nta_result','Units','pixels','Position',[50 50 980 640]);
movegui(fig,'center');
heading=uicontrol(fig,'Style','text','String',caption,...
    'FontSize',15,'FontWeight','bold','HorizontalAlignment','left','ForegroundColor',ink,'BackgroundColor',bg);
menu=uicontrol(fig,'Style','popupmenu','String',views,'Value',index,...
    'Tag','view','FontSize',10,'BackgroundColor','white','Callback',@render);
summary=uicontrol(fig,'Style','text',...
    'String',note,'HorizontalAlignment','left','FontSize',10,'ForegroundColor',ink,'BackgroundColor',bg);
ax=axes('Parent',fig,'Units','normalized','Position',[.10 .405 .80 .41]);
tab=uitable('Parent',fig,'Units','normalized','Position',[.045 .045 .91 .26],...
    'Tag','details','RowName',[],'FontSize',10);
setappdata(fig,'analysis',r);
setappdata(fig,'axes_handle',ax);
setappdata(fig,'table_handle',tab);
setappdata(fig,'keys',keys);
set(fig,'ResizeFcn',@(src,evt) layout(src,heading,menu,summary));
layout(fig,heading,menu,summary);
render(menu,[]);
end

function layout(fig,heading,menu,summary)
pos=get(fig,'Position');
w=pos(3); h=pos(4);
set(heading,'Position',[.045*w h-43 .53*w 30]);
set(menu,'Position',[.59*w h-44 .365*w 29]);
set(summary,'Position',[.045*w h-81 .91*w 32]);
end

function render(menu,~)
fig=ancestor(menu,'figure');
r=getappdata(fig,'analysis');
ax=getappdata(fig,'axes_handle');
tab=getappdata(fig,'table_handle');
keys=getappdata(fig,'keys');
key=keys{get(menu,'Value')};
joint=isfield(r,'joint_probability');
ink=[0.10 0.18 0.27]; teal=[0.01 0.43 0.46]; orange=[0.83 0.31 0.08];
lastLegend=getappdata(fig,'plot_legend');
lastBar=getappdata(fig,'plot_bar');
if ~isempty(lastBar) && ishandle(lastBar), delete(lastBar); end
if ~isempty(lastLegend) && ishandle(lastLegend), delete(lastLegend); end
cla(ax,'reset');
set(ax,'Units','normalized','Position',[.10 .405 .80 .41],'Color','white',...
    'XColor',ink,'YColor',ink,'FontSize',10,'Box','off');
if joint
    headers={'T (samples)','Hz','Returns','P(T)','Mean A','SD(A)','Weighted A'};
    rows=[r.periods,r.frequencies,sum(r.joint_counts,2),r.probability,...
        r.raw_amplitude,r.amplitude_std,r.weighted_amplitude];
    if strcmp(key,'events')
        headers={'Start row','Return row','T (samples)','Amplitude'};
        rows=[r.events,diff(r.events,1,2),r.event_amplitudes];
        plot(ax,rows(:,3),rows(:,4),'.','Color',teal);
        xlabel(ax,'Period (samples)'); ylabel(ax,'Amplitude');
    elseif strcmp(key,'probability')
        plot(ax,r.periods,r.probability,'Color',teal,'LineWidth',1.7);
        xlabel(ax,'Period (samples)'); ylabel(ax,'P(T)');
    else
        % Use the actual bin edges, including unequal widths and single bins.
        edges=r.amplitude_edges;
        y=[r.periods-0.5;r.periods(end)+0.5];
        values=r.(key);
        padded=values([1:end end],[1:end end]);
        surface(ax,edges,y,zeros(size(padded)),padded,'FaceColor','flat','EdgeColor','none');
        view(ax,2); axis(ax,'tight');
        colormap(ax,probability_map());
        lastBar=colorbar(ax);
        xlabel(ax,'Amplitude'); ylabel(ax,'Period (samples)');
    end
else
    [rows,headers]=orbit_rows(r,strcmp(key,'states'));
    centers=r.bincenters{1};
    switch key
        case 'states'
            hold(ax,'on');
            for j=1:numel(r.orbits)
                x=r.orbits(j).states(:,1);
                plot(ax,0:numel(x),[x;x(1)],'-o','LineWidth',1.4);
            end
            hold(ax,'off');
            xlabel(ax,'Phase (samples)'); ylabel(ax,'Signal value');
        case 'significance'
            plot(ax,centers,r.significance.adjusted_p,'-o','Color',teal);
            line(ax,centers([1 end]),[1 1]*r.significance.alpha,'Color',orange,'LineStyle','--');
            ylim(ax,[0 1.03]); xlabel(ax,'Diagonal bin center'); ylabel(ax,'Adjusted p');
        case 'excess'
            bar(ax,centers,r.significance.excess,1,'FaceColor',teal,'EdgeColor','none');
            xlabel(ax,'Diagonal bin center'); ylabel(ax,'Excess probability');
        otherwise
            plot(ax,centers,r.histdiag(:,1),'Color',[.50 .57 .64],'LineWidth',1.2);
            hold(ax,'on');
            plot(ax,centers,r.histdiag(:,2),'Color',teal,'LineWidth',1.7);
            labels={'Original','Transformed'};
            if ~isempty(r.orbits)
                ix=[r.orbits.peak_bin];
                plot(ax,centers(ix),r.histdiag(ix,2),'o','Color',ink);
                labels{end+1}='Orbit';
                if isfield(r,'significance') && any([r.orbits.significant])
                    ix=ix([r.orbits.significant]);
                    plot(ax,centers(ix),r.histdiag(ix,2),'o','Color',orange,'MarkerFaceColor',orange);
                    labels{end+1}='Significant';
                end
            end
            hold(ax,'off');
            lastLegend=legend(ax,labels,'Location','northeast');
            xlabel(ax,'Diagonal bin center'); ylabel(ax,'Bin probability (%)');
    end
end
set(tab,'Data',rows,'ColumnName',headers,'ColumnWidth',repmat({112},1,numel(headers)));
setappdata(fig,'plot_legend',lastLegend);
setappdata(fig,'plot_bar',lastBar);
end

function [rows,headers]=orbit_rows(r,phases)
if phases
    headers={'Orbit','Phase','State vector','Neighbors 1','Neighbors 2','Scatter 1','Scatter 2'};
else
    headers={'Orbit','Period','Stability','Radius','Adjusted p','Significant','Residual','Peak bin','Multipliers'};
end
rows=cell(0,numel(headers));
for j=1:numel(r.orbits)
    o=r.orbits(j);
    if phases
        for t=1:o.period
            rows(end+1,:)={j,t-1,mat2str(o.states(t,:),6),o.fit_neighbors(1,t),...
                o.fit_neighbors(2,t),o.fit_scatter(1,t),o.fit_scatter(2,t)};
        end
    else
        p='Off'; decision='Off';
        if isfield(o,'p_value')
            p=o.p_value;
            decision='No';
            if o.significant, decision='Yes'; end
        end
        rows(end+1,:)={j,o.period,o.stability,o.spectral_radius,p,decision,...
            o.residual,o.peak_bin,mat2str(o.multipliers(:).',6)};
    end
end
end

function map=probability_map()
% Sequential palette shared by MATLAB and Octave.
map=interp1([0 .33 .67 1],[.96 .98 .99;.41 .79 .76;.02 .47 .51;.04 .14 .29],linspace(0,1,128));
end
