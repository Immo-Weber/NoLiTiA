function test=nta_upo_peak_test(curves,method,alpha,spectral_errors)
% Rows are probability curves on the histogram diagonal, observation first.
% Leave each row out of its own baseline. The maximum spans bins at one tau.
n=size(curves,1)-1;
assert(n>=2 && size(curves,2)>0 && all(isfinite(curves(:))),...
    'Expected an observation and at least two finite surrogate curves.');
validateattributes(alpha,{'numeric'},{'real','scalar','>',0,'<',1});
centered=bsxfun(@minus,curves,mean(curves,1))*((n+1)/n);
test.method=method;
test.alpha=alpha;
test.excess=centered(1,:);
test.null_maxima=max(centered(2:end,:),[],2);
extreme=bsxfun(@ge,test.null_maxima,test.excess);
test.adjusted_p=(1+sum(extreme,1))/(n+1);
test.global_p=min(test.adjusted_p);
test.min_p=1/(n+1);
test.spectral_errors=spectral_errors;
end
