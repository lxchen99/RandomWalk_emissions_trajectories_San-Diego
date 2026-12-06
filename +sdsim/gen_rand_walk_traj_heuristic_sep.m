function [rw_locs, rw_locs_full, rw_time_full, rw_time_samp] = ...
    gen_rand_walk_traj_heuristic_sep(n_channels, sample_interval, loc_start, ...
    rw_speed_boundaries, rw_deg_init, motionCfg)

dur_tot = n_channels * sample_interval;

pd_step = makedist('Normal', motionCfg.step_mu, motionCfg.step_sigma);
pd_speed = makedist('Uniform', 'Lower', rw_speed_boundaries(1), 'Upper', rw_speed_boundaries(2));
pd_deg = makedist('Normal', 'mu', 0, 'sigma', motionCfg.heading_sigma);

min_step_size = 2;
rw_steps = random(pd_step, ceil(dur_tot*10), 1);
rw_steps = rw_steps(rw_steps >= min_step_size);

tot_steps_dur = 0;
for i = 1:length(rw_steps)
    tot_steps_dur = tot_steps_dur + rw_steps(i);
    if tot_steps_dur > dur_tot*2
        rw_steps = rw_steps(1:i);
        break;
    end
end

rw_degs = random(pd_deg, length(rw_steps), 1);
rw_speeds = random(pd_speed, length(rw_steps), 1);

rw_steps_interp = 0:0.1:sum(rw_steps);
rw_steps_sum = [0; cumsum(rw_steps)];

rw_locs_full = zeros(length(rw_steps)+1, 3);
rw_locs_full(1,:) = loc_start;

deg_current = rw_deg_init;
for idx_step = 1:length(rw_steps)
    deg_current = deg_current + rw_degs(idx_step);
    delta_x = rw_steps(idx_step) * rw_speeds(idx_step) * cos(deg_current);
    delta_y = rw_steps(idx_step) * rw_speeds(idx_step) * sin(deg_current);

    if abs(rw_locs_full(idx_step,3)-0.01) < abs(rw_locs_full(idx_step,3)-0.001)
        depth_direction = -1;
    else
        depth_direction = +1;
    end
    delta_z = motionCfg.depth_scale * rw_steps(idx_step) * rw_speeds(idx_step) * depth_direction;
    rw_locs_full(idx_step+1,:) = rw_locs_full(idx_step,:) + [delta_x delta_y delta_z] ./ 1000;
end

rw_locs_full_interp = zeros(length(rw_steps_interp), 3);
for idx_axis = 1:3
    rw_locs_full_interp(:,idx_axis) = interp1(rw_steps_sum, rw_locs_full(:,idx_axis), rw_steps_interp, 'linear', 'extrap');
end

rw_locs = zeros(n_channels, 3);
rw_time_samp = sample_interval .* (1:n_channels);
for i = 1:n_channels
    [~, idx0] = min(abs(rw_steps_interp-rw_time_samp(i)));
    rw_locs(i,:) = rw_locs_full_interp(idx0,:);
end
rw_time_full = rw_steps_interp(:);

if any(rw_locs(:,3) < 0.001 | rw_locs(:,3) > 0.01)
    rw_locs(:,1:2) = inf;
    rw_locs_full(:,1:2) = inf;
end
end
