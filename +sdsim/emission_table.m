function T = emission_table(cfg,row,simData)
N = row.nD*cfg.emissions;
T = table();
T.case_id = repmat(row.case_id,N,1);
T.scenario = repmat(row.scenario,N,1);
T.nD = repmat(row.nD,N,1);
T.run_id = repmat(row.run_id,N,1);
T.true_id = repelem((1:row.nD)',cfg.emissions);
T.emit_idx = repmat((1:cfg.emissions)',row.nD,1);
T.is630 = T.true_id == 1;
times = zeros(N,1);
positions = zeros(N,3);
theta = zeros(N,1);
profiles = strings(N,1);
for d = 1:row.nD
    idx = (d-1)*cfg.emissions+(1:cfg.emissions);
    p = simData.rw_locs_per_dolphin{d};
    positions(idx,:) = p;
    times(idx) = simData.rw_time_samp_per_dolphin{d}(:);
    theta(idx) = unwrap(atan2(simData.receiver_km(2)-p(:,2),simData.receiver_km(1)-p(:,1)));
    profiles(idx) = string(simData.profile_cell{d}.name);
end
T.t_utc = cfg.base_utc + seconds(times);
T.motion_profile = profiles;
T.tx_x_km = positions(:,1);
T.tx_y_km = positions(:,2);
T.tx_z_km = positions(:,3);
T.rx_x_km = repmat(simData.receiver_km(1),N,1);
T.rx_y_km = repmat(simData.receiver_km(2),N,1);
T.rx_z_km = repmat(simData.receiver_km(3),N,1);
T.theta_clean_rad = theta;
T.drtd_clean_ms = nan(N,1);
T.drtd_ok = false(N,1);
T.n_arrivals = zeros(N,1);
T = sortrows(T,'t_utc');
end
