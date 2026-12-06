function profile = get_motion_profile_maindolphin_style(scenarioName, dolphinIdx)
switch lower(scenarioName)
    case 'slow_straight'
        profile.name = 'slow_straight';
        profile.rw_speed_boundaries = [0.5, 0.8];
        profile.heading_sigma = deg2rad(6);
        profile.depth_scale = 0.20;
        profile.step_mu = 3;
        profile.step_sigma = 2;

    case 'slow_turning'
        profile.name = 'slow_turning';
        profile.rw_speed_boundaries = [0.5, 0.8];
        profile.heading_sigma = deg2rad(22);
        profile.depth_scale = 0.25;
        profile.step_mu = 3;
        profile.step_sigma = 2;

    case 'fast_straight'
        profile.name = 'fast_straight';
        profile.rw_speed_boundaries = [1.3, 1.8];
        profile.heading_sigma = deg2rad(6);
        profile.depth_scale = 0.22;
        profile.step_mu = 3;
        profile.step_sigma = 2;

    case 'fast_turning'
        profile.name = 'fast_turning';
        profile.rw_speed_boundaries = [1.3, 1.8];
        profile.heading_sigma = deg2rad(24);
        profile.depth_scale = 0.28;
        profile.step_mu = 3;
        profile.step_sigma = 2;

    case 'mixed'
        pool = {'slow_straight','slow_turning','fast_straight','fast_turning'};
        pick = pool{1 + mod(dolphinIdx-1, numel(pool))};
        profile = sdsim.get_motion_profile_maindolphin_style(pick, dolphinIdx);
        profile.name = ['mixed_' profile.name];

    otherwise
        error('Unknown scenario: %s', scenarioName);
end
end
