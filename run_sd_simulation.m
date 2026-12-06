function run_sd_simulation(action, shard_id, num_shards)
cfg = sd_sim_config();
addpath(cfg.root);
switch string(action)
    case "prepare"
        prepare(cfg);
    case "run_shard"
        run_shard(cfg.output, shard_id, num_shards);
    case "merge"
        merge(cfg.output);
    case "smoke"
        smoke(cfg);
    otherwise
        error('Use prepare, run_shard, merge, or smoke.');
end
end

function prepare(cfg)
assert(~isfile(fullfile(cfg.output, 'settings.mat')), 'Output already prepared; choose a new SD_SIM_OUT.');
mkdir(cfg.output);
mkdir(fullfile(cfg.output, 'shards'));
mkdir(fullfile(cfg.output, 'logs'));
mkdir(fullfile(cfg.output, '01_part1_trajectories'));
mkdir(fullfile(cfg.output, '04_part3_features'));
case_index = [];
scenario = strings(0,1);
nD = [];
run_id = [];
case_id = strings(0,1);
for s = cfg.scenarios
    for k = cfg.nD
        for r = 1:cfg.runs
            case_index(end+1,1) = numel(case_index) + 1;
            scenario(end+1,1) = s;
            nD(end+1,1) = k;
            run_id(end+1,1) = r;
            case_id(end+1,1) = sprintf('%s_ND%02d_run%04d', s, k, r);
        end
    end
end
manifest = table(case_index, case_id, scenario, nD, run_id);
manifest.trajectory_seed = cfg.seed + 2 * manifest.case_index;
manifest.receiver_seed = cfg.seed + 2 * manifest.case_index + 1;
manifest.bellhop_calls = manifest.nD * cfg.emissions;
save(fullfile(cfg.output, 'settings.mat'), 'cfg', 'manifest');
writetable(manifest, fullfile(cfg.output, 'case_manifest.csv'));
fprintf('%d cases; %d Bellhop calls.\n', height(manifest), sum(manifest.bellhop_calls));
end

function run_shard(output, shard_id, num_shards)
S = load(fullfile(output, 'settings.mat'));
cfg = S.cfg;
cfg.root = fileparts(mfilename('fullpath'));
runtime = sd_sim_config();
cfg.bellhop = runtime.bellhop;
cfg.output = output;
assert(shard_id >= 1 && shard_id <= num_shards && mod(shard_id,1) == 0, 'Invalid shard ID.');
M = S.manifest(mod(S.manifest.case_index-1,num_shards) == shard_id-1,:);
progress_file = fullfile(output, 'shards', sprintf('shard_%03d_progress.csv', shard_id));
fid = fopen(progress_file, 'w');
fprintf(fid, 'case_id,case_index,emissions_done,emissions_total,elapsed_sec,status\n');
fclose(fid);
timer = tic;
for i = 1:height(M)
    row = M(i,:);
    folder = fullfile(output, '04_part3_features', char(row.scenario), sprintf('ND%02d',row.nD));
    target = fullfile(folder, char(row.case_id + "_features.mat"));
    if isfile(target)
        fprintf('Completed: %s\n', row.case_id);
        continue;
    end
    fprintf('[%s] shard %d/%d case %d/%d %s\n', datestr(now,31), shard_id, num_shards, i, height(M), row.case_id);
    simData = sdsim.make_trajectories(cfg, row);
    trajectory_folder = fullfile(output, '01_part1_trajectories', char(row.scenario), sprintf('ND%02d',row.nD));
    if ~isfolder(trajectory_folder), mkdir(trajectory_folder); end
    save(fullfile(trajectory_folder, char(row.case_id + ".mat")), 'simData');
    scratch = tempname;
    mkdir(scratch);
    previous = pwd;
    case_cleanup = onCleanup(@() cleanup_case(previous,scratch));
    copyfile(fullfile(cfg.root,'assets','SD_3D_50x40.bty'), fullfile(scratch,'event.bty'));
    copyfile(fullfile(cfg.root,'assets','SD_3D_50x40.ssp'), fullfile(scratch,'event.ssp'));
    cd(scratch);
    Tall = sdsim.emission_table(cfg, row, simData);
    for e = 1:height(Tall)
        sdsim.write_env(cfg.root, [Tall.tx_x_km(e),Tall.tx_y_km(e),Tall.tx_z_km(e)], simData.receiver_km);
        [code, message] = system(sprintf('"%s" event > bellhop.log 2>&1', cfg.bellhop));
        assert(code == 0, 'Bellhop failed: %s %s', message, fileread('bellhop.log'));
        assert(isfile('event.arr'), 'Bellhop did not produce event.arr: %s', fileread('bellhop.log'));
        Arr = sdsim.read_arrivals('event.arr');
        [delays, ~] = sdsim.flatten_bellhop_arrivals(Arr);
        Tall.n_arrivals(e) = numel(delays);
        drtd = sdsim.ComputeDRTD_Bellhop_EnergyDetector(Arr,cfg.ed);
        Tall.drtd_clean_ms(e) = drtd*1000;
        Tall.drtd_ok(e) = isfinite(drtd);
        delete('event.arr');
        if mod(e,20) == 0 || e == height(Tall)
            fid = fopen(progress_file,'a');
            fprintf(fid,'%s,%d,%d,%d,%.3f,running\n',row.case_id,row.case_index,e,height(Tall),toc(timer));
            fclose(fid);
            fprintf('  emission %d/%d; %.1f s elapsed\n',e,height(Tall),toc(timer));
        end
    end
    cd(previous);
    clear case_cleanup;
    Tall.theta_rad = Tall.theta_clean_rad;
    Tall.drtd_energy_ms = Tall.drtd_clean_ms;
    Tall.isConf = Tall.drtd_ok;
    Tall.noise_added = false(height(Tall),1);
    Tall.bearing_noise_added = false(height(Tall),1);
    Tall.drtd_noise_added = false(height(Tall),1);
    Tall.noise_drop = false(height(Tall),1);
    Tfeat = Tall(Tall.drtd_ok,:);
    if ~isfolder(folder), mkdir(folder); end
    writetable(Tall, fullfile(folder,char(row.case_id + "_emissions.csv")));
    writetable(Tfeat, fullfile(folder,char(row.case_id + "_features.csv")));
    save([target '.partial.mat'],'Tfeat','-v7.3');
    movefile([target '.partial.mat'],target);
end
completed = true;
elapsed_sec = toc(timer);
save(fullfile(output,'shards',sprintf('shard_%03d_status.mat',shard_id)), 'completed','elapsed_sec','shard_id','num_shards');
fprintf('Shard %d finished in %.1f seconds.\n',shard_id,elapsed_sec);
end

function smoke(cfg)
cfg.output = fullfile(cfg.root,'local_smoke_matlab',datestr(now,'yyyymmdd_HHMMSS'));
cfg.nD = 2:9;
cfg.scenarios = "mixed";
cfg.runs = 1;
cfg.emissions = 5;
prepare(cfg);
run_shard(cfg.output,1,2);
run_shard(cfg.output,2,2);
merge(cfg.output);
S = load(fullfile(cfg.output,'settings.mat'));
summary = S.manifest;
summary.valid_emissions = zeros(height(summary),1);
for i = 1:height(summary)
    row = summary(i,:);
    folder = fullfile(cfg.output,'04_part3_features',char(row.scenario),sprintf('ND%02d',row.nD));
    A = load(fullfile(cfg.output,'01_part1_trajectories',char(row.scenario),sprintf('ND%02d',row.nD),char(row.case_id + ".mat")));
    B = sdsim.make_trajectories(cfg,row);
    assert(isequal(A.simData,B),'Trajectory/receiver seed reproducibility failed.');
    D = load(fullfile(folder,char(row.case_id + "_features.mat")));
    T = D.Tfeat;
    E = readtable(fullfile(folder,char(row.case_id + "_emissions.csv")));
    assert(height(E) == row.nD*cfg.emissions);
    assert(height(unique(E(:,{'rx_x_km','rx_y_km','rx_z_km'}))) == 1);
    assert(height(T) == sum(E.drtd_ok));
    assert(istable(T) && ~isempty(T));
    assert(all(isfinite(T.theta_rad) & isfinite(T.drtd_energy_ms)));
    assert(all(T.drtd_energy_ms>=0) && issorted(T.t_utc));
    assert(isequal(T.theta_rad,T.theta_clean_rad));
    assert(isequal(T.drtd_energy_ms,T.drtd_clean_ms));
    for d = 1:row.nD
        p = B.rw_locs_per_dolphin{d};
        expected = unwrap(atan2(B.receiver_km(2)-p(:,2),B.receiver_km(1)-p(:,1)));
        td = T(T.true_id == d,:);
        assert(all(abs(td.theta_rad-expected(td.emit_idx))<1e-12));
    end
    summary.valid_emissions(i) = height(T);
end
writetable(summary,fullfile(cfg.output,'smoke_summary.csv'));
fprintf('MATLAB end-to-end smoke passed: nD=2:9, 8 cases, 220 Bellhop calls.\n%s\n',cfg.output);
end

function cleanup_case(previous,scratch)
cd(previous);
rmdir(scratch,'s');
end

function merge(output)
S = load(fullfile(output,'settings.mat'));
inventory = S.manifest;
inventory.completed = false(height(inventory),1);
inventory.valid_emissions = zeros(height(inventory),1);
for i = 1:height(inventory)
    row = inventory(i,:);
    file = fullfile(output,'04_part3_features',char(row.scenario),sprintf('ND%02d',row.nD),char(row.case_id + "_features.mat"));
    inventory.completed(i) = isfile(file);
    if inventory.completed(i)
        data = load(file,'Tfeat');
        inventory.valid_emissions(i) = height(data.Tfeat);
    end
end
writetable(inventory,fullfile(output,'feature_inventory.csv'));
assert(all(inventory.completed),'Incomplete cases; see feature_inventory.csv.');
fprintf('All %d cases completed; %d valid emission features.\n',height(inventory),sum(inventory.valid_emissions));
end
