function [delays, amps] = flatten_bellhop_arrivals(Arr)
delays = [];
amps = [];
if isempty(Arr)
    return;
end

Arr_flat = Arr(:);
Narr_all = zeros(numel(Arr_flat),1);
for i = 1:numel(Arr_flat)
    if isfield(Arr_flat(i), 'Narr')
        Narr_all(i) = double(Arr_flat(i).Narr);
    end
end
idx = find(Narr_all > 0, 1, 'first');
if isempty(idx)
    return;
end
Acell = Arr_flat(idx);
Narr = double(Acell.Narr);
if Narr < 1 || ~isfield(Acell, 'delay')
    return;
end

delays = Acell.delay(1:Narr);
if isfield(Acell, 'A')
    amps = Acell.A(1:Narr);
elseif isfield(Acell, 'amp')
    amps = Acell.amp(1:Narr);
elseif isfield(Acell, 'Amp')
    amps = Acell.Amp(1:Narr);
else
    amps = ones(Narr,1);
end
end
