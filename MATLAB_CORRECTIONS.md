# MATLAB numerical corrections

These changes affect numerical results relative to [e60d261](https://github.com/Immo-Weber/NoLiTiA/tree/e60d261).
Record the toolbox revision alongside the configuration. Recompute both groups of a
comparison with the same revision. The [Python implementation](https://github.com/Immo-Weber/NoLiTiA-Python)
uses different units and defaults in some routines.

## What changes

| Area | Interpretation |
|---|---|
| Histogram MI | Missing observations are removed in pairs. Local values average to global MI in bits. The normalized matrix uses twice the pairwise MI divided by the sum of the two marginal entropies. A zero denominator yields NaN. |
| Nearest-neighbour estimates | KSG uses the maximum of the two marginal distances and counts the query once. Unequal embedding windows align at common timestamps. KSG, embedded AMI, AIS and differential entropy retain units of nats. Zero KSG radii raise an error. The entropy estimator uses the unit ball volume of the chosen norm. |
| Lag selection | Histogram AMI spans zero through maxlag inclusive, with fixed bin edges and sample count. Use results.lags. Embedded AMI retains maxlag entries starting at zero. Delays refer to samples. Deterministic embedding selects the AMI delay before FNN. |
| Embedding | FNN reports a percentage per dimension and uses the next delayed coordinate. If the threshold is missed, the smallest fraction determines the fallback. Ragwitz compares normalized root mean square errors over common times, excludes the Theiler window and defaults to the prediction horizon for that window. |
| Filtering and correlation | Local mean and PCA filters reconstruct the original time axis by averaging overlapping coordinates. Q counts retained PCA components. Correlations use global centering and energy normalization. The optional third input to nta_crosscorr is the second signal. |
| Waveforms and recurrence | Sharpness uses rounded sample offsets. GACO covers lags zero through N minus one. The default recurrence amplitude remains half the maximum coordinate range. |
| Orbit candidates | The transformation uses the tau-step map, separate perturbation coefficients for each displacement component and common histogram edges. Set cfg.perturbation to zero for a deterministic transformation. Use equal bin counts. A density peak alone does not establish instability or primitive period. |
| Surrogates | Phase randomization preserves the Fourier magnitudes, DC and Nyquist components. Amplitude adjustment returns the input sample distribution. |
| Time reversal | Forward increments span the requested delay. Qtsurr has one row per lag and one column per surrogate. The two-sided empirical p-values are per lag. |
| Paired inference | Randomization swaps labels within pairs. Cluster tests share a swap across features and use the maximum over both signs. The default statistic is absolute cluster mass. Select sizec for extent. Ties count toward the tail and random draws use the plus-one correction. |

## Run the regression checks

From the toolbox root after installation, run the following in MATLAB. The
cluster test requires tinv from Statistics and Machine Learning Toolbox.

```matlab
addpath('tests')
which nta_neighsearch -all
test_matlab_corrections
```

The portable MATLAB implementation is the default. A pre-existing Windows
binary takes precedence over it. For an in-place upgrade, remove the old
nta_neighsearch.mexw64 from related/core or use a clean checkout. To test
the optional native implementation, configure a MATLAB C compiler and run

```matlab
mex -outdir related/core related/core/nta_neighsearch.c
clear nta_neighsearch
rehash
which nta_neighsearch
test_matlab_corrections
```

The checks cover asymmetric marginals, unequal embedding delays, even and odd
FFT lengths, a known affine fixed point, paired ties and both cluster signs.
The development run used GNU Octave with compatibility functions for missing
MATLAB routines. Native MATLAB and its GUI still need separate verification.
