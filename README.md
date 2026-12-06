# RandomWalk_emissions_trajectories_San-Diego

# San Diego Dolphin Simulation

A multi-dolphin acoustic simulation using San Diego bathymetry. The program generates dolphin trajectories and emission locations, runs Bellhop3D propagation calculations, and exports bearing and DRTD features for subsequent source separation and evaluation.

## How It Works

```text
Set parameters and random seeds
              |
Generate multiple random-walk trajectories
              |
Sample emission locations along each trajectory
              |
Sample one shared, stationary hydrophone
              |
Run Bellhop3D separately for every emission
              |
Calculate bearing and DRTD
              |
Save trajectories, emission records, and Tfeat
```

A **case** is one simulation realization: a motion scenario, a specified number of dolphins and their trajectories, and one hydrophone. Each case has its own trajectory and receiver seeds.

1. **Random walks.** Each dolphin starts at a sampled position and heading. Segment speeds, durations, and heading increments produce a three-dimensional trajectory. Emission locations must satisfy the horizontal boundaries, depth limits, and local seabed constraint.
2. **Emissions.** Each dolphin emits at regular intervals with an independently sampled initial time offset. Each emission has a dolphin ID, emission index, timestamp, and position.
3. **Shared hydrophone.** One underwater receiver position is sampled per case. It remains stationary throughout that case and is shared by all dolphins. A fixed receiver position can also be specified in the configuration.
4. **Propagation.** Each emission and the shared hydrophone form a source-receiver pair. A separate Bellhop3D calculation returns path arrival times and amplitudes for that pair.
5. **Features.** Bearing is calculated from the horizontal source and receiver coordinates and unwrapped along each dolphin's time sequence. DRTD is extracted as the time difference between the earliest two detected energy peaks in the arrival-derived response. If fewer than two peaks are detected, the existing algorithm falls back to the earliest two arrivals, when available.
6. **Export.** All emissions are retained in an emissions CSV. Observations with valid DRTD enter the MATLAB feature table `Tfeat`. Emissions with insufficient arrivals retain their invalid-status flag in the complete emission record.

## Default Parameters

| Parameter | Setting |
|---|---|
| Bathymetry | San Diego, `assets/SD_3D_50x40.bty` |
| Horizontal domain | x: 0-5.134 km; y: 0-4.432 km |
| Number of dolphins | 2-9 |
| Motion scenarios | Slow straight, slow turning, fast straight, fast turning, mixed |
| Slow / fast horizontal speed | 0.5-0.8 / 1.3-1.8 m/s |
| Dolphin depth | 1-10 m, subject to local water depth |
| Emissions per dolphin | 240 |
| Emission interval | 0.7 s |
| Realizations per scenario and dolphin-count combination | 100 |
| Total cases | 5 x 8 x 100 = 4,000 |
| Total Bellhop calls | 5,280,000 |
| Default parallel execution | 100 shards, 40 cases per shard |

Parameters are defined in `sd_sim_config.m`. Coordinates are stored in km, DRTD in ms, and bearing in radians. The simulation exports clean features: `theta_rad` and `drtd_energy_ms` equal their corresponding clean values.

## Running the Simulation

Requirements: MATLAB R2020b or later, Statistics and Machine Learning Toolbox, Signal Processing Toolbox, and a platform-compatible Bellhop3D executable. The bundled executable targets Linux x86-64.

From the project directory:

```bash
export SD_SIM_OUT=/absolute/path/to/simulation_output
chmod +x bin/bellhop3d.exe
matlab -batch "run_sd_simulation('smoke')"
matlab -batch "run_sd_simulation('prepare')"
export NUM_SHARDS=100
bash launch_shards.sh
```

After all shards finish:

```bash
matlab -batch "run_sd_simulation('merge')"
```

`prepare` saves the configuration, case manifest, and seeds. `run_shard` processes its assigned cases. `merge` summarizes completion and valid feature counts. Detailed launch, monitoring, and restart instructions are available in [SERVER_RUNBOOK_CN.md](SERVER_RUNBOOK_CN.md) (Chinese).

## Main Outputs

- `01_part1_trajectories/`: trajectories, emission times, initial conditions, receiver coordinates, and seeds.
- `04_part3_features/`: complete emission records and valid features in CSV and MAT formats. The production MATLAB MAT files contain the table `Tfeat`.
- `case_manifest.csv` and `settings.mat`: the case list and configuration.
- `feature_inventory.csv`: completion status and valid feature count for each case.
- `logs/` and `shards/`: execution logs, emission progress, and shard completion status.

An independent local reference program tested 2-9 dolphins with 220 real Bellhop calls and produced 205 valid reference observations. The production MATLAB end-to-end smoke test remains unverified because local MATLAB startup failed. The reference exports are not MATLAB tables. See [LOCAL_SMOKE_REPORT_CN.md](LOCAL_SMOKE_REPORT_CN.md) (Chinese) for the test scope and results.

## Reference

Chen, L., & Diamant, R. (2026). Unsupervised Spatiotemporal Source Separation of Dolphin Whistles in Passive Acoustic Monitoring. *arXiv preprint arXiv:2611.38815*.

## Copyright

Copyright (c) 2026 L. Chen and R. Diamant. All rights reserved.

Please cite the reference above when referring to the associated methods or research. Citation does not grant permission to redistribute or otherwise use the code.

Third-party software, including Bellhop3D, and the original environmental data remain subject to their respective ownership, licenses, and terms of use.
