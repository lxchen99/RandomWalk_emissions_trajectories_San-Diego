function [DRTD, delays_all] = ComputeDRTD_Bellhop_EnergyDetector(Arr, edCfg)
DRTD = NaN;
delays_all = [];
[delays, amps] = sdsim.flatten_bellhop_arrivals(Arr);
if isempty(delays)
    return;
end

delays = real(delays(:));
amps = abs(amps(:));
valid = isfinite(delays) & isfinite(amps) & amps > 0;
delays = delays(valid);
amps = amps(valid);
if numel(delays) < 2
    return;
end

[delays, ord] = sort(delays, 'ascend');
amps = amps(ord);
delays_all = delays;

tmin = max(0, min(delays) - edCfg.prepad_s);
tmax = max(delays) + edCfg.tail_margin_s;
fs = edCfg.fs_ir;
t = (tmin : 1/fs : tmax).';
N = numel(t);
h = zeros(N,1);
sig = max(edCfg.pulse_sigma_s, 1/fs);
for i = 1:numel(delays)
    h = h + amps(i) * exp(-0.5*((t-delays(i))/sig).^2);
end

E = abs(h).^2;
Lsm = max(1, round(edCfg.energy_smooth_s * fs));
if Lsm > 1
    E = movmean(E, Lsm);
end
mx = max(E);
if mx <= 0
    return;
end
En = E / mx;
minDist = max(1, round(edCfg.min_peak_distance_s * fs));
[~, locs] = findpeaks(En, ...
    'MinPeakHeight', edCfg.min_peak_height, ...
    'MinPeakProminence', edCfg.min_peak_prominence, ...
    'MinPeakDistance', minDist);

if numel(locs) >= 2
    locs = sort(locs, 'ascend');
    DRTD = t(locs(2)) - t(locs(1));
    return;
end

if edCfg.allow_fallback_first2
    DRTD = delays(2) - delays(1);
end
end
