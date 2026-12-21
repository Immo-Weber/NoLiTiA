#include "mex.h"
#include <math.h>

/* One column per one-based query index. Rows are observations. */
void mexFunction(int nlhs, mxArray *plhs[], int nrhs, const mxArray *prhs[])
{
    mwSize i, j, q, n, dim, count;
    const double *x, *indices;
    double *out, metric;
    if (nrhs != 3 || nlhs > 1)
        mexErrMsgIdAndTxt("NoLiTiA:arity", "Expected data, indices and metric.");
    for (i = 0; i < 3; ++i)
        if (!mxIsDouble(prhs[i]) || mxIsComplex(prhs[i]) || mxIsSparse(prhs[i]) ||
            mxGetNumberOfDimensions(prhs[i]) != 2)
            mexErrMsgIdAndTxt("NoLiTiA:type", "Use full real double matrices.");
    n = mxGetM(prhs[0]);
    dim = mxGetN(prhs[0]);
    count = mxGetNumberOfElements(prhs[1]);
    if (mxGetNumberOfElements(prhs[2]) != 1 ||
        (mxGetM(prhs[1]) > 1 && mxGetN(prhs[1]) > 1))
        mexErrMsgIdAndTxt("NoLiTiA:shape", "Expected an index vector and scalar metric.");
    metric = mxGetScalar(prhs[2]);
    if (metric != 1 && metric != 2)
        mexErrMsgIdAndTxt("NoLiTiA:metric", "Expected 1 or 2.");
    x = mxGetPr(prhs[0]);
    indices = mxGetPr(prhs[1]);
    for (i = 0; i < count; ++i)
        if (!(indices[i] >= 1 && indices[i] <= n && indices[i] == floor(indices[i])))
            mexErrMsgIdAndTxt("NoLiTiA:index", "Invalid query index.");
    plhs[0] = mxCreateDoubleMatrix(n, count, mxREAL);
    out = mxGetPr(plhs[0]);
    for (i = 0; i < count; ++i) {
        mwSize row = (mwSize)indices[i] - 1;
        for (j = 0; j < n; ++j) {
            double value = 0;
            for (q = 0; q < dim; ++q) {
                double d = fabs(x[q*n + row] - x[q*n + j]);
                if (metric == 1) value += d*d;
                else if (d > value) value = d;
            }
            out[j + i*n] = metric == 1 ? sqrt(value) : value;
        }
    }
}
