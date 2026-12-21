function test_gui_analyses()
% Exercise actual controls and plots without launching the GUIDE .fig shell.
original=rng;
rng(42);
restore=onCleanup(@() rng(original));
visibility=get(0,'DefaultFigureVisible');
reset=onCleanup(@() set(0,'DefaultFigureVisible',visibility));
set(0,'DefaultFigureVisible','off');
host=figure('Visible','off');
closeHost=onCleanup(@() delete(host));
h.axes3=axes('Parent',host);
h.axes4=axes('Parent',host);
h.results_table=uitable('Parent',host);
h.recordstate=true;
h.record={};
h.tau=2;
h.dim=1;
x=zeros(1600,1);
x(1)=0.421;
for i=2:numel(x), x(i)=4*x(i-1)*(1-x(i-1)); end
h.data=[randn(size(x)),x];
f=nta_analysis_dialog('nta_upo',h);
assert(strcmp(get(control(f,'tau'),'String'),'2'));
edit_value(f,'channel','2');
edit_value(f,'orbit_neighbors','1');
invoke(control(f,'apply'));
assert(isempty(get(f,'UserData')));
edit_value(f,'orbit_neighbors','64');
edit_value(f,'perturbation','0');
edit_value(f,'numit','1');
edit_value(f,'numsurr','3');
invoke(control(f,'numsurr'));
set(control(f,'surrmode'),'Value',2);
invoke(control(f,'surrmode'));
assert(strcmp(get(control(f,'surrogate_iterations'),'Enable'),'on'));
set(control(f,'surrmode'),'Value',1);
invoke(control(f,'surrmode'));
invoke(control(f,'apply'));
cfg=get(f,'UserData');
delete(f);
assert(cfg.verify && cfg.channel==2 && strcmp(cfg.surrmode,'aaft'));
h=nta_analysis_main(h,'nta_upo',cfg);
u=h.results.upo;
assert(u.significance.min_p==0.25 && any([u.orbits.period]==2));
assert(~any([u.orbits.significant]));
viewer=findobj(0,'Type','figure','Tag','nta_result');
check_views(viewer(1),4);
assert(size(get(control(viewer(1),'details'),'Data'),1)==numel(u.orbits));
delete(viewer(1));
data=h.data;
for j=1:numel(h.record), eval(h.record{j}); end
assert(isequal(results_final.upo.counttrans,u.counttrans));
assert(results_final.upo.cfg.channel==2);
assert(isequaln(results_final.upo.significance,u.significance));
cfg.channel=2; % Recorded cfg passes the channel via data indexing.
cfg.numsurr=0;
v=nta_analysis_run('nta_upo',h.data,cfg);
assert(~isfield(v,'significance'));
batch=nta_analysis_batch('nta_upo',cfg,{x'});
assert(isequaln(batch{1}{1}.orbits,v.orbits));
viewer=nta_analysis_view(v);
check_views(viewer,2);
delete(viewer);
cfg.channel=1;
cfg.tau=1;
noise=nta_analysis_run('nta_upo',randn(400,1),cfg);
assert(isempty(noise.orbits));
viewer=nta_analysis_view(noise);
check_views(viewer,2);
delete(viewer);
disp('Orbit controls, views and recording passed.');

h.data=[1:5;0 2 0 6 0]';
h.tau=1;
h.record={};
f=nta_analysis_dialog('nta_recurrence_distribution',h);
edit_value(f,'radius','0');
edit_value(f,'channel','2');
edit_value(f,'amplitude_bins','[0 1 1]');
invoke(control(f,'apply'));
assert(isempty(get(f,'UserData')));
edit_value(f,'amplitude_bins','[0, 1, 2, 4]');
invoke(control(f,'apply'));
cfg=get(f,'UserData');
delete(f);
assert(isequal(cfg.amplitude_bins,[0 1 2 4]));
h=nta_analysis_main(h,'nta_recurrence_distribution',cfg);
d=h.results.recurrence_distribution;
assert(isequal(d.joint_counts(1,:),[0 1 1]));
viewer=findobj(0,'Type','figure','Tag','nta_result');
check_views(viewer(1),6);
assert(size(get(control(viewer(1),'details'),'Data'),1)==2);
delete(viewer(1));
data=h.data;
for j=1:numel(h.record), eval(h.record{j}); end
assert(isequaln(results_final.recurrence_distribution,d));
assert(isfield(h.results,'upo'));
results=h.results;
path=[tempname '.mat'];
save(path,'results','-mat');
removeFile=onCleanup(@() delete(path));
saved=load(path);
assert(isequaln(saved.results,results));
trials={data',fliplr(data')};
batch=nta_analysis_batch('nta_recurrence_distribution',cfg,trials);
assert(isequaln(batch{1}{2},d));
assert(all(isnan(batch{1}{1}.probability)));
assert(batch{2}{2}.cfg.channel==2);
viewer=nta_analysis_view(batch{1}{1});
check_views(viewer,6);
delete(viewer);
f=nta_analysis_dialog('nta_upo',struct());
edit_value(f,'numsurr','0');
invoke(control(f,'numsurr'));
assert(strcmp(get(control(f,'alpha'),'Enable'),'off'));
invoke_close=get(f,'CloseRequestFcn');
invoke_close(f,[]);
assert(isempty(get(f,'UserData')));
delete(f);
disp('Joint distribution controls, views, recording, batch and cancellation passed.');
end

function h=control(fig,name)
h=findobj(fig,'Tag',name);
assert(isscalar(h),['Missing control ' name]);
end

function edit_value(fig,name,value)
set(control(fig,name),'String',value);
end

function invoke(h)
callback=get(h,'Callback');
callback(h,[]);
end

function check_views(fig,count)
menu=control(fig,'view');
assert(numel(get(menu,'String'))==count);
for i=1:count
    set(menu,'Value',i);
    invoke(menu);
end
end
