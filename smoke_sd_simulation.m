function smoke_sd_simulation(with_bellhop)
if nargin == 0, with_bellhop = false; end
cfg = sd_sim_config();
addpath(cfg.root);
old = pwd;
work = tempname;
mkdir(work);
restore = onCleanup(@() cd(old));
cd(work);
for scenario = cfg.scenarios
    row = table(1,"smoke",scenario,3,1,cfg.seed+2,cfg.seed+3, ...
        'VariableNames',{'case_index','case_id','scenario','nD','run_id','trajectory_seed','receiver_seed'});
    A = sdsim.make_trajectories(cfg,row);
    B = sdsim.make_trajectories(cfg,row);
    assert(isequal(A,B),'Seeds must reproduce trajectories and receiver.');
    T = sdsim.emission_table(cfg,row,A);
    assert(height(T) == 3*cfg.emissions);
    assert(height(unique(T(:,{'rx_x_km','rx_y_km','rx_z_km'}))) == 1);
    assert(all(T.tx_z_km>=0.001 & T.tx_z_km<=0.010));
    assert(isequal(unique(T.true_id)',1:3));
end
sdsim.write_env(cfg.root,A.rw_locs_per_dolphin{1}(1,:),A.receiver_km);
assert(contains(fileread('event.env'),"'AG   3'"));
fid = fopen('fixture.arr','w');
fprintf(fid,"'3D'\n69000\n1\n1\n1\n1\n1\n5\n1\n5\n1\n1\n1\n0\n2\n2\n");
fprintf(fid,'1 0 1 0 0 0 0 0 0 0\n0.8 0 1.002 0 0 0 0 0 1 0\n');
fclose(fid);
Arr = sdsim.read_arrivals('fixture.arr');
drtd = sdsim.ComputeDRTD_Bellhop_EnergyDetector(Arr,cfg.ed);
assert(abs(drtd-0.002)<1e-5,'Detector/arrivals reader mismatch.');
fid = fopen('empty.arr','w');
fprintf(fid,"'3D'\n69000\n1\n1\n1\n1\n1\n5\n1\n5\n1\n1\n1\n0\n0\n0\n");
fclose(fid);
empty_arrivals = sdsim.read_arrivals('empty.arr');
assert(empty_arrivals.Narr == 0 && isempty(empty_arrivals.delay));
assert(isnan(sdsim.ComputeDRTD_Bellhop_EnergyDetector(empty_arrivals,cfg.ed)));
if with_bellhop
    copyfile(fullfile(cfg.root,'assets','SD_3D_50x40.bty'),'event.bty');
    copyfile(fullfile(cfg.root,'assets','SD_3D_50x40.ssp'),'event.ssp');
    for d = 1:2
        for e = 1:3
            sdsim.write_env(cfg.root,A.rw_locs_per_dolphin{d}(e,:),A.receiver_km);
            code = system(sprintf('"%s" event > bellhop.log 2>&1',cfg.bellhop));
            assert(code==0 && isfile('event.arr'), 'Bellhop smoke failed: %s',fileread('bellhop.log'));
            sdsim.read_arrivals('event.arr');
            delete('event.arr');
        end
    end
end
cd(old);
clear restore;
rmdir(work,'s');
fprintf('Smoke passed; actual Bellhop enabled: %d.\n',with_bellhop);
end
