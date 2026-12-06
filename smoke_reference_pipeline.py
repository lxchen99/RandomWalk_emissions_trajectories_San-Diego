import csv
import json
import os
import shutil
import subprocess
import time
from pathlib import Path

import numpy as np
from scipy.interpolate import RegularGridInterpolator
from scipy.io import savemat
from scipy.signal import find_peaks


ROOT = Path(__file__).resolve().parent
OUT = ROOT / 'local_smoke_reference'
BINARY = os.environ['SD_SIM_BELLHOP']
BOX = np.array([[0.5134, 4.6206], [0.4432, 3.9888], [0.001, 0.010]])
BOTTOM = RegularGridInterpolator(
    (np.linspace(0, 4.432, 100), np.linspace(0, 5.134, 100)),
    np.loadtxt(ROOT / 'assets/SD_3D_50x40.bty', skiprows=5),
    bounds_error=False, fill_value=np.nan)
PROFILES = [(0.5, 0.8, 6, 0.20), (0.5, 0.8, 22, 0.25),
            (1.3, 1.8, 6, 0.22), (1.3, 1.8, 24, 0.28)]
NAMES = ['slow_straight', 'slow_turning', 'fast_straight', 'fast_turning']
TEMPLATE = (ROOT / 'assets/SD_3D_50x40.env').read_text().splitlines()
HEADER_END = next(i for i, line in enumerate(TEMPLATE) if "'A~'" in line) + 1


def write_csv(file, rows):
    with file.open('w', newline='') as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def sample_box(rng):
    return BOX[:, 0] + rng.rand(3) * np.diff(BOX, axis=1)[:, 0]


def bottom(points):
    points = np.atleast_2d(points)
    return BOTTOM(points[:, [1, 0]]) / 1000


def generate(n_dolphins, index):
    rx_rng = np.random.RandomState(20260316 + 2 * index + 1)
    receiver = sample_box(rx_rng)
    while receiver[2] >= bottom(receiver)[0]:
        receiver = sample_box(rx_rng)
    rng = np.random.RandomState(20260316 + 2 * index)
    dolphins = []
    for dolphin in range(n_dolphins):
        low, high, heading_std, vertical = PROFILES[dolphin % 4]
        offset = rng.rand() * 0.7
        for attempt in range(10000):
            heading = rng.uniform(-np.pi, np.pi)
            start = sample_box(rng)
            steps = rng.normal(3, 2, 35)
            steps = steps[steps >= 2]
            cutoff = np.searchsorted(np.cumsum(steps), 7, side='right') + 1
            steps = steps[:cutoff]
            turns = rng.normal(0, np.deg2rad(heading_std), len(steps))
            speeds = rng.uniform(low, high, len(steps))
            full = [start.copy()]
            for duration, turn, speed in zip(steps, turns, speeds):
                heading += turn
                zdir = -1 if abs(full[-1][2] - .010) < abs(full[-1][2] - .001) else 1
                full.append(full[-1] + duration * speed * np.array([
                    np.cos(heading), np.sin(heading), vertical * zdir]) / 1000)
            full = np.asarray(full)
            times = np.r_[0, np.cumsum(steps)]
            grid = np.arange(0, times[-1] + 1e-10, .1)
            dense = np.stack([np.interp(grid, times, full[:, a]) for a in range(3)], axis=1)
            query = .7 * np.arange(1, 6)
            points = dense[np.argmin(abs(grid[:, None] - query), axis=0)]
            if (np.all((points[:, 0] > 0) & (points[:, 0] < 5.134))
                    and np.all((points[:, 1] > 0) & (points[:, 1] < 4.432))
                    and np.all((points[:, 2] >= .001) & (points[:, 2] <= .010))
                    and np.all(points[:, 2] < bottom(points))
                    and start[2] < bottom(start)[0]):
                dolphins.append((points, query + offset))
                break
        else:
            raise RuntimeError('Trajectory rejection sampler exhausted')
    return receiver, dolphins


def write_env(work, source, receiver):
    dx, dy = receiver[:2] - source[:2]
    tail = ['1', f'{source[0]:.6f} /', '1', f'{source[1]:.6f} /',
            '1', f'{source[2] * 1000:.2f} /', '1', f'{receiver[2] * 1000:.2f} /',
            '1', f'{np.hypot(dx, dy):.6f} /', '1',
            f'{np.rad2deg(np.arctan2(dy, dx)) % 360:.6f} /',
            "'AG   3'", '10 1', '-15 15 /', '5 1', '0 360 /',
            '0.0 40 40 9500.0', "'MS' 0.3 100.0", "1 5 'P'"]
    (work / 'event.env').write_text('\n'.join(["'SD event'", *TEMPLATE[1:HEADER_END + 1], *tail]) + '\n')


def read_arrivals(file):
    tokens = file.read_text().split()
    assert tokens[0] == "'3D'"
    i = 2
    for _ in range(6):
        count = int(tokens[i])
        assert count == 1
        i += count + 1
    count = int(tokens[i + 1])
    data = np.array(tokens[i + 2:], dtype=float).reshape(count, 10)
    amplitude = (data[:, 0] * np.exp(1j * np.deg2rad(data[:, 1]))).astype(np.complex64)
    delay = (data[:, 2] + 1j * data[:, 3]).astype(np.complex64)
    return delay.real, abs(amplitude)


def drtd_energy(delay, amplitude):
    valid = np.isfinite(delay) & np.isfinite(amplitude) & (amplitude > 0)
    delay, amplitude = delay[valid], amplitude[valid]
    if len(delay) < 2:
        return np.nan, 'insufficient_arrivals'
    order = np.argsort(delay)
    delay, amplitude = delay[order].astype(float), amplitude[order].astype(float)
    tmin, tmax, fs = max(0, delay[0] - .0005), delay[-1] + .02, 400000
    time_grid = tmin + np.arange(int(np.floor((tmax - tmin) * fs)) + 1) / fs
    response = sum(a * np.exp(-.5 * ((time_grid - t) / .00008) ** 2)
                   for t, a in zip(delay, amplitude))
    energy = response ** 2
    kernel = np.ones(80)
    smoothed = np.convolve(energy, kernel, mode='full')[39:39 + len(energy)]
    smoothed /= np.convolve(np.ones(len(energy)), kernel, mode='full')[39:39 + len(energy)]
    if smoothed.max() <= 0:
        return np.nan, 'zero_energy'
    peaks, _ = find_peaks(smoothed / smoothed.max(), height=.08, prominence=.025, distance=60)
    if len(peaks) >= 2:
        return (time_grid[peaks[1]] - time_grid[peaks[0]]) * 1000, 'energy_peaks'
    return (delay[1] - delay[0]) * 1000, 'arrival_fallback'


def main():
    OUT.mkdir(exist_ok=True)
    summary, combined = [], []
    start = time.monotonic()
    for index, n in enumerate(range(2, 10), 1):
        receiver, dolphins = generate(n, index)
        rx2, repeated = generate(n, index)
        assert np.array_equal(receiver, rx2)
        assert all(np.array_equal(a[0], b[0]) for a, b in zip(dolphins, repeated))
        work = OUT / f'ND{n:02d}'
        work.mkdir(exist_ok=True)
        for ext in ['bty', 'ssp']:
            shutil.copyfile(ROOT / f'assets/SD_3D_50x40.{ext}', work / f'event.{ext}')
        rows = []
        for d, (points, times) in enumerate(dolphins, 1):
            angles = np.unwrap(np.arctan2(receiver[1] - points[:, 1], receiver[0] - points[:, 0]))
            for e, (point, emission_time, angle) in enumerate(zip(points, times, angles), 1):
                write_env(work, point, receiver)
                run = subprocess.run([BINARY, 'event'], cwd=work, capture_output=True, timeout=60)
                (work / 'bellhop.log').write_bytes(run.stdout + run.stderr)
                assert run.returncode == 0, f'Bellhop failed at ND{n} dolphin{d} emission{e}'
                delay, amplitude = read_arrivals(work / 'event.arr')
                drtd, source = drtd_energy(delay, amplitude)
                rows.append(dict(case_id=f'reference_mixed_ND{n:02d}', scenario='mixed', nD=n, run_id=1,
                                 true_id=d, emit_idx=e, t_sec=float(emission_time),
                                 motion_profile=NAMES[(d - 1) % 4], tx_x_km=float(point[0]),
                                 tx_y_km=float(point[1]), tx_z_km=float(point[2]),
                                 rx_x_km=float(receiver[0]), rx_y_km=float(receiver[1]), rx_z_km=float(receiver[2]),
                                 theta_clean_rad=float(angle), theta_rad=float(angle),
                                 drtd_clean_ms=float(drtd), drtd_energy_ms=float(drtd),
                                 drtd_ok=bool(np.isfinite(drtd)), n_arrivals=len(delay), detector_path=source))
        rows.sort(key=lambda row: row['t_sec'])
        features = [row for row in rows if row['drtd_ok']]
        assert len(rows) == n * 5
        assert len({(r['rx_x_km'], r['rx_y_km'], r['rx_z_km']) for r in rows}) == 1
        assert len(features) > 0, f'No usable DRTD at ND{n}'
        assert all(np.isfinite(r['theta_rad']) and r['drtd_energy_ms'] >= 0 for r in features)
        write_csv(work / 'emissions.csv', rows)
        write_csv(work / 'reference_features.csv', features)
        columns = {name: np.array([r[name] for r in features]) for name in features[0]}
        savemat(work / 'reference_columns.mat', {'reference_features': columns})
        entry = dict(nD=n, bellhop_calls=len(rows), valid_features=len(features),
                     energy_peaks=sum(r['detector_path'] == 'energy_peaks' for r in features),
                     arrival_fallback=sum(r['detector_path'] == 'arrival_fallback' for r in features),
                     receiver_km=receiver.tolist())
        summary.append(entry)
        combined.extend(features)
        print(json.dumps(entry), flush=True)
    write_csv(OUT / 'reference_features_all.csv', combined)
    result = dict(test='Python reference pipeline + native Bellhop, not MATLAB execution',
                  matlab_table_verified=False, cases=8, bellhop_calls=sum(r['bellhop_calls'] for r in summary),
                  valid_features=len(combined), elapsed_sec=time.monotonic() - start, summary=summary)
    (OUT / 'summary.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({k: v for k, v in result.items() if k != 'summary'}), flush=True)


if __name__ == '__main__':
    main()
