function fig=nta_analysis_dialog(method,handles)
% Construct a modal settings window. UserData is empty until validation passes.
upo=strcmp(method,'nta_upo');
tau=initial(handles,'tau',1);
dim=initial(handles,'dim',2);
if upo
    heading='Adaptive periodic orbits';
    note='Tau is the candidate return period. The orbit fit uses consecutive samples.';
    fields={
        'tau','Return period (samples)',tau
        'orbit_dim','Orbit dimension',dim
        'orbit_neighbors','Minimum neighbors',32
        'orbit_tol','Tolerance (fraction of range)',0.01
        'stability_margin','Stability margin',0.05
        'bins','Bins per axis',48
        'numit','Transform iterations',2
        'perturbation','Perturbation bound',5
        'numsurr','Surrogates (0 skips the test)',19
        'surrmode','Surrogate method',{'aaft','iaaft','phase','shuffle'}
        'alpha','Significance level',0.05
        'surrogate_iterations','IAAFT iterations',10};
else
    heading='Recurrence distribution P(T,A)';
    note='The radius is in signal units. Enter an amplitude bin count or a list of edges.';
    fields={
        'dim','Embedding dimension',dim
        'tau','Embedding delay (samples)',tau
        'radius','Absolute radius',0.2
        'fs','Sampling frequency (Hz)',1
        'metric','Distance metric',{'euclidean','maximum'}
        'min_period','Minimum period (samples)',2
        'max_period','Maximum period (blank = all)',[]
        'amplitude','Amplitude measure',{'diameter','paper','variance'}
        'amplitude_bins','Amplitude bins or edges',32
        'first_only','Returns per column',{'First complete return','All complete returns'}
        'normalize','Correct for available pairs',{'No','Yes'}};
end
if isfield(handles,'data') && size(handles.data,2)>1
    fields=[{'channel','Input channel',1};fields];
end
bg=[0.96 0.97 0.99]; ink=[0.08 0.16 0.25]; accent=[0.02 0.36 0.41];
height=164+32*size(fields,1);
fig=figure('Visible','off','Name',heading,'NumberTitle','off','MenuBar','none',...
    'ToolBar','none','Resize','off','Units','pixels','Position',[80 80 546 height],...
    'Color',bg,'Tag','nta_settings','CloseRequestFcn',@cancel);
movegui(fig,'center');
label(heading,[20 height-40 510 25],14,ink);
label(note,[20 height-66 510 22],9,ink);
controls=struct();
for j=1:size(fields,1)
    y=height-94-32*(j-1);
    key=fields{j,1};
    label(fields{j,2},[20 y-1 256 23],10,ink);
    value=fields{j,3};
    if iscell(value)
        style='popupmenu';
    else
        style='edit';
        value=num2str(value);
    end
    controls.(key)=uicontrol(fig,'Style',style,'Tag',key,'String',value,...
        'Position',[278 y 246 25],'FontSize',10,'BackgroundColor','white',...
        'ForegroundColor',ink,'HorizontalAlignment','left');
end
status=label('',[20 47 506 36],9,accent);
set(status,'Tag','feedback');
uicontrol(fig,'Style','pushbutton','String','Cancel','Position',[301 12 100 31],...
    'Callback',@cancel);
uicontrol(fig,'Style','pushbutton','String','Apply','Tag','apply','Position',[412 12 112 31],...
    'BackgroundColor',accent,'ForegroundColor','white','FontWeight','bold','Callback',@accept);
if upo
    set(controls.numsurr,'Callback',@refresh);
    set(controls.surrmode,'Callback',@refresh);
    set(controls.alpha,'Callback',@refresh);
    refresh();
end

    function h=label(value,pos,sz,color)
        h=uicontrol(fig,'Style','text','String',value,'Position',pos,'BackgroundColor',bg,...
            'ForegroundColor',color,'FontSize',sz,'HorizontalAlignment','left');
    end

    function refresh(varargin)
        n=str2double(get(controls.numsurr,'String'));
        alpha=str2double(get(controls.alpha,'String'));
        active='off'; iterative='off';
        message='Reconstruction only. No surrogate p-values will be reported.';
        if n>0
            active='on';
            if get(controls.surrmode,'Value')==2, iterative='on'; end
            message=sprintf('Smallest possible p = %.4g. Adjustment covers all bins at this tau.',1/(n+1));
            if 1/(n+1)>alpha
                message=sprintf('At this level at least %d surrogates are needed to reach significance.',ceil(1/alpha)-1);
            end
        end
        set(controls.alpha,'Enable',active);
        set(controls.surrmode,'Enable',active);
        set(controls.surrogate_iterations,'Enable',iterative);
        set(status,'String',message,'ForegroundColor',accent);
    end

    function accept(varargin)
        try
            cfg=struct('verbose',0,'plt',0);
            for k=1:size(fields,1)
                name=fields{k,1};
                control=controls.(name);
                raw=get(control,'String');
                if iscell(fields{k,3})
                    idx=get(control,'Value');
                    value=fields{k,3}{idx};
                    if strcmp(name,'normalize'), value=idx==2; end
                    if strcmp(name,'first_only'), value=idx==1; end
                elseif strcmp(get(control,'Enable'),'off')
                    value=fields{k,3};
                elseif strcmp(name,'max_period') && isempty(strtrim(raw))
                    value=[];
                elseif strcmp(name,'amplitude_bins')
                    parts=regexp(strtrim(regexprep(raw,'[\[\],]',' ')),'\s+','split');
                    value=str2double(parts);
                    assert(all(isfinite(value)) && isreal(value) && all(diff(value)>0),...
                        'Use a bin count or increasing edges separated by spaces.');
                    if isscalar(value), positive_integer(value,'Amplitude bins'); end
                else
                    value=str2double(raw);
                    assert(isreal(value) && isfinite(value),[fields{k,2} ' must be a finite number.']);
                    if ismember(name,{'tau','dim','channel','orbit_dim','orbit_neighbors','bins',...
                            'numit','surrogate_iterations','min_period','max_period'})
                        positive_integer(value,fields{k,2});
                    end
                end
                cfg.(name)=value;
            end
            if isfield(cfg,'channel')
                assert(cfg.channel<=size(handles.data,2),'Input channel exceeds the number of columns.');
            end
            if upo
                cfg.verify=true;
                cfg.orbit_fit='adaptive';
                assert(cfg.bins>=2 && cfg.perturbation>=0,'Use at least two bins and a nonnegative perturbation.');
                assert(cfg.orbit_tol>0 && cfg.orbit_tol<1 && cfg.stability_margin>=0 && cfg.stability_margin<1,...
                    'Tolerance must lie in (0,1) and margin in [0,1).');
                assert(cfg.numsurr==0 || (cfg.numsurr>=2 && fix(cfg.numsurr)==cfg.numsurr),...
                    'Use zero or at least two whole surrogates.');
                assert(cfg.alpha>0 && cfg.alpha<1,'Significance level must lie between 0 and 1.');
                minimum=(cfg.orbit_dim+1)*(cfg.orbit_dim+2)/2+1;
                assert(cfg.orbit_neighbors>=minimum,sprintf('Use at least %d neighbors for this dimension.',minimum));
            else
                assert(cfg.radius>=0 && cfg.fs>0,'Use a nonnegative radius and positive sampling frequency.');
                assert(cfg.min_period>=2 && (isempty(cfg.max_period) || cfg.max_period>=cfg.min_period),...
                    'Period bounds must start at 2 or above and be in increasing order.');
            end
            set(fig,'UserData',cfg);
            uiresume(fig);
        catch err
            set(status,'String',err.message,'ForegroundColor',[0.75 0.15 0.08]);
        end
    end

    function cancel(varargin)
        set(fig,'UserData',[]);
        uiresume(fig);
    end
end

function v=initial(handles,key,fallback)
v=fallback;
if isfield(handles,key)
    x=handles.(key);
    if isnumeric(x) && ~isempty(x) && x(1)>0, v=x(1); end
end
end

function positive_integer(value,label)
assert(value>=1 && value==fix(value),[label ' must be a positive integer.']);
end
