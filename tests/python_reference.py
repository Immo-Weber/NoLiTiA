"""Export deterministic fixtures from an installed NoLiTiA-Python checkout."""
import argparse
from pathlib import Path
from unittest.mock import patch

import numpy as np
from scipy.io import savemat

import nolitia as nt
import nolitia.dynamics as dynamics


def export_significance(folder, name, x, method, count, dim=2, k=96):
    """Record the exact draws used by Python, including phase-grid replay."""
    draws = []
    generate = dynamics.surrogate

    def record(data, mode, **kwargs):
        sample = generate(data, mode, **kwargs)
        if mode == method:  # AAFT also calls phase internally.
            draws.append(sample.copy())
        return sample

    cfg = dict(tau=2, bins=48, perturbation=0.0, verify=True, orbit_dim=dim,
               orbit_neighbors=k, orbit_fit="adaptive", alpha=0.05)
    with patch.object(dynamics, "surrogate", record):
        result = nt.unstable_periodic_orbits(
            x, iterations=1, n_surrogates=count, method=method, seed=1, **cfg)
    assert len(draws) == count * (2 if method == "phase" else 1)
    cfg.update(numit=1, plt=0, verbose=0, numsurr=count, surrmode=method)
    peaks = np.array([[o.peak_bin+1, o.period, o.p_value, o.significant]
                      for o in result.orbits], dtype=float).reshape(-1, 4)
    print(name, "global p", result.significance.global_p, "orbits", peaks.tolist(), flush=True)
    savemat(folder / f"significance_{name}.mat", dict(
        x=x, cfg=cfg, draws=np.column_stack(draws[-count:]), peaks=peaks,
        expected=result.significance._asdict(), centers=result.centers,
        observed=result.transformed, null=np.moveaxis(result.null, 0, -1)))


def export_distribution(folder, name, x, radius, **cfg):
    result = nt.recurrence_distribution(x, radius, **cfg)
    expected = result._asdict()
    expected["events"] = result.events + 1
    savemat(folder / f"joint_{name}.mat", dict(x=x, radius=radius, cfg=cfg, expected=expected))


def export_orbits(folder, name, x, dim, k=96, tau=2):
    cfg = dict(tau=tau, bins=48, perturbation=0.0, verify=True, orbit_dim=dim,
               orbit_neighbors=k, orbit_fit="adaptive", orbit_tol=0.01, stability_margin=0.05)
    result = nt.unstable_periodic_orbits(x, iterations=1, **cfg)
    expected = []
    for orbit in result.orbits:
        fields = {key: value for key, value in orbit._asdict().items() if value is not None}
        fields["peak_bin"] += 1
        expected.append(fields)
    print(name, [(o.period, o.stability, o.spectral_radius) for o in result.orbits], flush=True)
    if name.startswith("noisy"):
        assert any(o.period == 2 and o.stability == "unstable" for o in result.orbits)
    if name == "noise":
        assert not result.orbits
    cfg.update(numit=1, plt=0, verbose=0)
    savemat(folder / f"orbit_{name}.mat", dict(
        x=x, cfg=cfg, expected=np.array(expected, dtype=object),
        rejected=result.rejected_bins + 1, transformed=result.transformed))


def main(folder):
    folder.mkdir(parents=True, exist_ok=True)
    x = np.random.default_rng(42).normal(size=90)
    for mode in ("diameter", "paper", "variance"):
        for norm in (False, True):
            export_distribution(folder, f"{mode}_{int(norm)}", x, 0.6, amplitude=mode,
                                first_only=False, normalize=norm, amplitude_bins=5, fs=200.0)
    export_distribution(folder, "edges", np.array([0., 2., 0., 6., 0.]), 0.,
                        dim=1, amplitude_bins=[0., 1., 2., 3.])
    export_distribution(folder, "constant", np.array([0., 2., 0., 2.+1e-15, 0.]), 0., dim=1)
    export_distribution(folder, "empty", np.arange(8.), 0.)
    export_distribution(folder, "bounded", x, 0.9, metric="maximum", tau=2, dim=3,
                        min_period=4, max_period=22, amplitude="paper", fs=500.)
    export_distribution(folder, "template", x, 0.9, template=np.array([0., 1., 0., -1.]))
    matrix = nt.recurrence_plot(x, 0.8, metric="euclidean")
    export_distribution(folder, "matrix", x, 0., matrix=matrix, normalize=True)
    for dim, name in [(1, "logistic"), (2, "henon")]:
        samples = [0.123, 0.421]
        for _ in range(4500):
            a, b = samples[-2:]
            samples.append(4*b*(1-b) if dim == 1 else 1 - 1.4*b**2 + 0.3*a)
        series = np.array(samples[500:])
        export_orbits(folder, name, series, dim)
        noise = np.random.default_rng([1729, 0]).normal(size=len(series))
        export_orbits(folder, "noisy_" + name, series + 0.01 * series.std() * noise, dim)
        if dim == 2:
            export_significance(folder, "henon", series, "aaft", 19)
            export_significance(folder, "noisy_henon", series + 0.01 * series.std() * noise,
                                "aaft", 19)
        else:
            export_significance(folder, "logistic", series, "iaaft", 19, dim=1)
            export_significance(folder, "limited_resolution", series, "aaft", 3, dim=1)
    for method in ("aaft", "iaaft", "phase", "shuffle"):
        export_significance(folder, "noise_" + method,
                            np.random.default_rng(42).normal(size=401), method, 5, k=32)
    export_orbits(folder, "noise", np.random.default_rng(22).normal(size=400), 2, 32, 1)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    main(parser.parse_args().directory)
