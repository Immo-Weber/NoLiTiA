function cfg=nta_analysis_settings(method,handles)
fig=nta_analysis_dialog(method,handles);
cleanup=onCleanup(@() delete_if_open(fig));
set(fig,'WindowStyle','modal','Visible','on');
uiwait(fig);
cfg=[];
if ishandle(fig), cfg=get(fig,'UserData'); end
end

function delete_if_open(fig)
if ishandle(fig), delete(fig); end
end
