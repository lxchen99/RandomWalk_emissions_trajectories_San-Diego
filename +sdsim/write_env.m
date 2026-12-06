function write_env(root,tx,rx)
lines = splitlines(string(fileread(fullfile(root,'assets','SD_3D_50x40.env'))));
last = find(contains(lines,"'A~'"),1)+1;
fid = fopen('event.env','w');
fprintf(fid,"'SD event'\n");
fprintf(fid,'%s\n',lines(2:last));
fprintf(fid,'1\n%.6f /\n1\n%.6f /\n1\n%.2f /\n',tx(1),tx(2),tx(3)*1000);
fprintf(fid,'1\n%.2f /\n1\n%.6f /\n1\n%.6f /\n',rx(3)*1000,hypot(rx(1)-tx(1),rx(2)-tx(2)),mod(atan2d(rx(2)-tx(2),rx(1)-tx(1)),360));
fprintf(fid,"'AG   3'\n10 1\n-15 15 /\n5 1\n0 360 /\n0.0 40 40 9500.0\n'MS' 0.3 100.0\n1 5 'P'\n");
fclose(fid);
end
