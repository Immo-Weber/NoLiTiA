function D=nta_neighsearch(X,indices,metric)
% Portable fallback. Compiling nta_neighsearch.c here enables the MEX path.
validateattributes(X,{'double'},{'real','2d','nonsparse'});
validateattributes(indices,{'double'},{'real','vector','integer','>=',1,'<=',size(X,1)});
assert(isscalar(metric) && any(metric==[1 2]),'Unknown metric.');
D=zeros(size(X,1),numel(indices));
for q=1:size(X,2)
    d=abs(bsxfun(@minus,X(:,q),X(indices(:),q)'));
    if metric==1
        D=D+d.^2;
    else
        D=max(D,d);
    end
end
if metric==1, D=sqrt(D); end
end
