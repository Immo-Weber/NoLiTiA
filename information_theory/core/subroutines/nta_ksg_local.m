function local=nta_ksg_local(x,y,k,metric)
% KSG estimator 1, in nats. The joint norm is the maximum of marginal norms.
n=size(x,1);
assert(k>=1 && k==floor(k) && k<n,'Invalid neighbour count.');
dx=nta_neighsearch(x,(1:n)',metric);
dy=nta_neighsearch(y,(1:n)',metric);
joint=sort(max(dx,dy),1);
radius=joint(k+1,:);
assert(all(radius>0),'Zero KSG radius. Check repeated observations.');
% Strict marginal counts already include the query itself.
nx=sum(bsxfun(@lt,dx,radius),1);
ny=sum(bsxfun(@lt,dy,radius),1);
local=psi(k)+psi(n)-psi(nx)-psi(ny);
end
