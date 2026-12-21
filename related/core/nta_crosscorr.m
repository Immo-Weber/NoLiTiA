function R=nta_crosscorr(data,lag,other)
% Lags 0 to lag-1. Positive lag means the optional second signal follows.
if nargin<3, other=data; end
n=numel(data);
assert(isvector(data) && isvector(other) && numel(other)==n,'Expected equal-length vectors.');
assert(isscalar(lag) && lag==floor(lag) && lag>=1 && lag<=n,'Invalid lag count.');
x=data(:)-mean(data(:));
y=other(:)-mean(other(:));
scale=norm(x)*norm(y);
R=zeros(1,lag);
for h=0:lag-1
    R(h+1)=x(1:end-h)'*y(1+h:end)/scale;
end
end
