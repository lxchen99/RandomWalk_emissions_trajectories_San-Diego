function Arr = read_arrivals(file)
fid = fopen(file,'r');
cleanup = onCleanup(@() fclose(fid));
flag = fscanf(fid,'%s',1);
assert(strcmp(flag,'''3D'''), 'Expected ASCII Bellhop3D arrivals.');
fscanf(fid,'%f',1);
for i = 1:6
    count = fscanf(fid,'%d',1);
    assert(count == 1,'Expected one source/receiver coordinate per Bellhop call.');
    fscanf(fid,'%f',count);
end
fscanf(fid,'%d',1);
Arr.Narr = fscanf(fid,'%d',1);
if Arr.Narr == 0
    Arr.A = single([]);
    Arr.delay = single([]);
    return;
end
data = fscanf(fid,'%f',[10 Arr.Narr]);
assert(numel(data) == 10*Arr.Narr,'Incomplete arrivals file.');
Arr.A = single(data(1,:).*exp(1i*data(2,:)*pi/180));
Arr.delay = single(data(3,:)+1i*data(4,:));
end
