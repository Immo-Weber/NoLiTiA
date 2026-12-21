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

## Adaptive orbit reconstruction

The existing density calculation in `nta_upo` works without verification by
default. Set `orbit_fit` to `'adaptive'` to verify its diagonal peaks. Setting
`verify=false` explicitly disables verification. For a logistic time series x,
try the following settings.

```matlab
cfg=struct('tau',2,'bins',[48 48],'numit',1,'perturbation',0,...
    'orbit_fit','adaptive','orbit_dim',1,'orbit_neighbors',96,...
    'orbit_tol',0.01,'stability_margin',0.05,'plt',0,'verbose',0);
u=nta_upo(x,cfg);
for j=1:numel(u.orbits)
    o=u.orbits(j);
    disp({o.period,o.stability,o.spectral_radius,o.states})
end
```

Here tau is the candidate return period in samples. The local model uses
consecutive observations, with orbit_dim=2 for the Hénon example. Each half
of the record provides an independent estimate. A held-out temporal block
selects the neighborhood size for each phase. Tricube spatial weights and
two bisquare updates limit the influence of outliers. Newton iteration solves
for cycle closure and the Jacobian product gives the multipliers.

The period can be a divisor of tau. A disagreement in stability or a large
discrepancy in spectral radius between halves yields `inconclusive`.
`fit_neighbors` and `fit_scatter` have one row per half and one column per phase.
The tolerance is a fraction of signal range. States, residuals and scatter
use input units. Peak bins and rejected bins are one-based. Rejection means
insufficient evidence for reconstruction. Stability estimates do not establish
statistical significance. The MATLAB verification path uses the adaptive fit.

## Surrogate significance of reconstructed orbits

Use the preceding configuration with a preselected return period and a
surrogate method appropriate for the null hypothesis. For example, with the
logistic series from above, keep `tau=2` and `orbit_dim=1`.

```matlab
rng(42)
cfg.verify=true;
cfg.numsurr=99;
cfg.surrmode='aaft';
cfg.alpha=0.05;
u=nta_upo(x,cfg);
disp(u.significance.global_p)
for j=1:numel(u.orbits)
    o=u.orbits(j);
    disp({o.period,o.stability,o.p_value,o.significant})
end
```

With verification enabled, `numsurr=0` skips the test. Otherwise choose at
least two surrogates. The smallest possible p-value is 1/(numsurr+1).
For 19 draws it is 0.05 and for 99 draws it is 0.01. The comparison uses
the inclusive threshold p <= alpha. More draws give finer resolution.

| surrmode | Construction |
|---|---|
| aaft (default with verification) | Rank-map to Gaussian values, randomize phases and restore the original sample distribution. |
| iaaft | Start from a permutation and alternate Fourier magnitude and rank projections. Set surrogate_iterations to change the default of 10. |
| phase | Preserve Fourier magnitudes and randomize phases. All series share a grid spanning their combined range. |
| shuffle | Permute samples without preserving serial dependence. |

For each curve on the transformed histogram diagonal, subtract the mean of
all other curves, including the observation when centering a surrogate.
The maximum centered value of each surrogate across all bins forms the null
distribution. Each observed bin receives (1 + number of maxima at least as
large as its excess) / (1 + number of surrogates). The minimum adjusted
p-value is the global test for this **single tau**. This adjustment does
not cover searches across delays, datasets or parameter settings.

An orbit inherits the adjusted p-value of its source bin. The significant
flag additionally requires positive excess and an unstable classification.
The test concerns a density peak under the chosen null model. It does not
establish that the orbit is physically real or that the system is chaotic.

The significance structure includes `excess`, `null_maxima`, `adjusted_p`,
`global_p`, `min_p` and `spectral_errors` (relative Fourier magnitude error
excluding DC). Excess and maxima use probability units. The legacy histogram
fields still use percentages. Supply an optional `cfg.surrogates` matrix with
one column per draw to replay another implementation's exact inputs.

## Joint distribution of recurrence period and amplitude

```matlab
t=(0:599)/400;
x=2*sin(2*pi*20*t);
cfg=struct('dim',2,'tau',5,'fs',400,'min_period',15,'max_period',45,...
    'amplitude_bins',0.25:0.5:3.75);
d=nta_recurrence_distribution(x,0.05,cfg);
imagesc(d.amplitude_edges(1:end-1)+diff(d.amplitude_edges)/2,d.periods,d.joint_probability)
axis xy
xlabel('Amplitude')
ylabel('Return period (samples)')
colorbar
```

The second argument is an absolute radius. The default metric is Euclidean.
Each column contributes its first completed gap unless `first_only=false`.
The period is the difference of the one-based embedding rows in `events`.
Use an aligned logical matrix with true for recurrence in `cfg.matrix` to
override the distance test. Use `cfg.template` for waveform weighting.

Amplitude defaults to `diameter` (half the largest coordinate range).
`paper` uses the full diameter in the selected metric and `variance` the
largest sample covariance eigenvalue. Supply a bin count or explicit edges
covering every amplitude. Bins include their left edge and the final right edge.
Rows of `joint_probability` sum to P(T) even for unequal amplitude bins.
`normalize=true` applies the 1/(N-T) correction to the period marginal only.
Empty conditional rows and standard deviations are NaN. If no event occurs,
joint counts are zero and the distribution is undefined.

## Reproduce the Python comparison

The reference was [NoLiTiA-Python 04235f6](https://github.com/Immo-Weber/NoLiTiA-Python/tree/04235f686df2686d439eafa8245732d69993f85e).
With that package installed, run the following from the MATLAB checkout.

```sh
python tests/python_reference.py ../py-parity
```

Then in MATLAB with the toolbox on the path, run

```matlab
addpath('tests')
test_adaptive_and_joint
test_upo_significance
test_python_parity('../py-parity')
```

Only test_python_parity needs the exported fixtures. Each fixture includes the
input, parameters and expected outputs. The generator converts Python indices
to one-based indices. Both implementations use identical input noise and zero
random perturbation for the direct orbit comparison. The standalone test also
checks the analytically known logistic two-cycle with random perturbations.
The significance fixtures capture the actual surrogate draws used by Python.
MATLAB replays those draws, so random number generators need not match.
The standalone tests generate new draws in MATLAB and check rank ties,
permutation symmetry, amplitude and spectral properties, reproducibility,
and decisions at two different Monte Carlo resolutions.

| GNU Octave 11.3.0 comparison | Cases | Maximum absolute difference |
|---|---:|---:|
| Joint distributions including event lists, bin masses and moments | 12 | 2.55e-15 |
| Logistic and Hénon maps, clean and noisy, plus a noise control | 5 | 1.01e-13 |
| Surrogate significance including densities, excess, maxima and spectral errors | 8 | 1.33e-15 |

All adjusted p-values, global p-values and orbit decisions matched exactly.
With 19 AAFT draws the Hénon two-cycle reached p=0.05 on both the clean
and noisy record. With 19 IAAFT draws the logistic two-cycle reached p=0.05.
With only three AAFT draws its p-value was 0.25. For the Gaussian control
the four methods yielded global p-values of 0.5 or 1. These small ensembles
test implementation behavior and provide limited statistical resolution.

Both implementations recovered unstable period-two orbits for both maps
at 1% additive noise relative to the signal standard deviation. Neither
accepted an orbit on the Gaussian noise control. The tests compare the
transformed density, rejected peaks, periods, states, multipliers, stability,
residuals, neighborhood sizes and scatter. Absolute tolerance is 1e-9 and
relative tolerance is 1e-8. These are fixture-specific results.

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

## MATLAB GUI integration

Load a numeric signal in the main window (samples in rows, channels in
columns). Select a method, click **Calculate**, review the settings and
choose **Apply**. The original density-only UPO method remains available.

- **Nonlinear dynamics > Adaptive UPO + significance** uses tau as the
  candidate return period in samples. Choose orbit dimension 1 for a
  logistic map or 2 for a Henon map. The viewer shows the diagonal density,
  reconstructed cycles, adjusted p-values and excess over the surrogate
  background. Inspect stability, multipliers and significance in the table.
  The test accounts for the peak search at one tau. It does not adjust for
  searching multiple periods. The default 19 surrogates allow a minimum
  p-value of 0.05. Use 99 for 0.01 or zero to disable testing.
- **Recurrence > Recurrence distribution P(T,A)** uses tau as the embedding
  delay. Set the absolute radius and sampling rate (default 1). Enter an
  amplitude bin count or increasing edges such as [0 1 2 4] covering all
  amplitudes. Switch between joint and conditional probabilities, counts,
  mean amplitude, the period marginal and individual events.

Save results to retain results.upo and results.recurrence_distribution.
Script recording includes the selected channel, settings and a random seed
for replaying UPO calculations in the same environment.

In the batch GUI, select nta_upo and choose **Adaptive + significance**
under **Parameters**, or select nta_recurrence_distribution. Each trial
uses channels in rows and one set of parameters for all channels. Open
orbits, significance or joint_probability in the batch plot tree to
inspect a trial and channel.

Run test_gui_analyses with the toolbox and tests on the path. It exercises
hidden figures, validation, cancellation, plots, recording, MAT-file round
trips and batch processing. For a native MATLAB smoke test, launch
nolitia_gui, run both menu entries, save and reopen the results, then
check trial and channel selection in the GUIDE batch plot tree.
