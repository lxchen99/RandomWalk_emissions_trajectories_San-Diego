function cfg = sd_sim_config()
cfg.root = fileparts(mfilename('fullpath'));
cfg.output = getenv('SD_SIM_OUT');
if isempty(cfg.output)
    cfg.output = fullfile(cfg.root, 'output');
end
cfg.seed = 20260316;
cfg.scenarios = ["slow_straight","slow_turning","fast_straight","fast_turning","mixed"];
cfg.nD = 2:9;
cfg.runs = 100;
cfg.emissions = 240;
cfg.interval = 0.7;
cfg.start_box_km = [0.5134 4.6206; 0.4432 3.9888; 0.001 0.010];
cfg.map_box_km = [0 5.134; 0 4.432];
cfg.receiver_box_km = cfg.start_box_km;
cfg.receiver_km = [];
cfg.base_utc = datetime(2026,1,1,'TimeZone','UTC');
cfg.bellhop = fullfile(cfg.root, 'bin', 'bellhop3d.exe');
if ~isempty(getenv('SD_SIM_BELLHOP'))
    cfg.bellhop = getenv('SD_SIM_BELLHOP');
end
cfg.ed.fs_ir = 4e5;
cfg.ed.pulse_sigma_s = 8e-5;
cfg.ed.prepad_s = 5e-4;
cfg.ed.tail_margin_s = 2e-2;
cfg.ed.energy_smooth_s = 2e-4;
cfg.ed.min_peak_height = 0.08;
cfg.ed.min_peak_prominence = 0.025;
cfg.ed.min_peak_distance_s = 1.5e-4;
cfg.ed.allow_fallback_first2 = true;
end
