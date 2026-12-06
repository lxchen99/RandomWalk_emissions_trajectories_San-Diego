function simData = make_trajectories(cfg,row)
fid = fopen(fullfile(cfg.root,'assets','SD_3D_50x40.bty'),'r');
for i = 1:5, fgetl(fid); end
depth = fscanf(fid,'%f',[100 100]).';
fclose(fid);
bottom = griddedInterpolant({linspace(0,4.432,100),linspace(0,5.134,100)},depth,'linear','none');
rng(row.receiver_seed,'twister');
receiver = cfg.receiver_km;
if isempty(receiver)
    receiver = [NaN NaN Inf];
    while ~isfinite(receiver(1)) || receiver(3)*1000 >= bottom(receiver(2),receiver(1))
        receiver = cfg.receiver_box_km(:,1).' + rand(1,3).*diff(cfg.receiver_box_km,1,2).';
    end
end
assert(receiver(3)>0 && receiver(3)*1000<bottom(receiver(2),receiver(1)), 'Receiver must be inside the water column.');
rng(row.trajectory_seed,'twister');
simData.caseUTC = cfg.base_utc;
simData.nD = row.nD;
simData.nC = cfg.emissions;
simData.receiver_km = receiver;
simData.sample_interval = cfg.interval;
simData.trajectory_seed = row.trajectory_seed;
simData.receiver_seed = row.receiver_seed;
for d = 1:row.nD
    profile = sdsim.get_motion_profile_maindolphin_style(char(row.scenario),d);
    profile.obs_time_offset = rand*cfg.interval;
    valid = false;
    while ~valid
        heading = (rand-0.5)*2*pi;
        start = cfg.start_box_km(:,1).' + rand(1,3).*diff(cfg.start_box_km,1,2).';
        [positions,full_positions,full_time,sample_time] = sdsim.gen_rand_walk_traj_heuristic_sep( ...
            cfg.emissions,cfg.interval,start,profile.rw_speed_boundaries,heading,profile);
        valid = all(isfinite(positions(:))) && ...
            all(positions(:,1)>cfg.map_box_km(1,1) & positions(:,1)<cfg.map_box_km(1,2)) && ...
            all(positions(:,2)>cfg.map_box_km(2,1) & positions(:,2)<cfg.map_box_km(2,2)) && ...
            all(positions(:,3)*1000<bottom(positions(:,2),positions(:,1))) && ...
            start(3)*1000<bottom(start(2),start(1));
    end
    simData.initial_position_km(d,:) = start;
    simData.initial_heading_rad(d,1) = heading;
    simData.rw_locs_per_dolphin{d,1} = positions;
    simData.rw_locs_full_per_dolphin{d,1} = full_positions;
    simData.rw_time_full_per_dolphin{d,1} = full_time;
    simData.rw_time_samp_per_dolphin{d,1} = sample_time + profile.obs_time_offset;
    simData.profile_cell{d,1} = profile;
end
end
