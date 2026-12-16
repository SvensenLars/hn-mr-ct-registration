function outMhd = map_to_ct(T, inMhd, space, outDir, varargin)
%MAP_TO_CT  Bring an image or mask to the CT with the transforms from register_mr_to_ct.
%
%   outMhd = map_to_ct(T, inMhd, space, outDir)
%   outMhd = map_to_ct(..., 'Mask', true, 'ElastixDir', dir)
%
%   inMhd   image on the DWI, DCE or T2 grid (e.g. ADC, Ktrans, an outline)
%   space   'DWI', 'DCE' or 'T2': the grid inMhd lies on
%   outDir  output folder; the result is outDir/result.mhd on the CT grid
%
%   DWI and DCE data are resampled to the T2 first, then to the CT (two steps, as the
%   registrations were made). Images use the B-spline interpolation of the parameter
%   files; with 'Mask', true, nearest neighbour is used and the result is unsigned char,
%   so 0/1 (or label) masks stay masks.

p = inputParser;
p.addParameter('Mask', false);
p.addParameter('ElastixDir', getenv('ELASTIX_DIR'));
p.parse(varargin{:}); o = p.Results;
transformix = fullfile(o.ElastixDir, 'transformix');
if isempty(o.ElastixDir), transformix = 'transformix'; end

switch upper(space)
    case 'DWI', chain = {T.dwi_to_t2, T.t2_to_ct};
    case 'DCE', chain = {T.dce_to_t2, T.t2_to_ct};
    case 'T2',  chain = {T.t2_to_ct};
    otherwise, error('space must be DWI, DCE or T2');
end
assert(all(~cellfun(@isempty, chain)), 'No transform for %s (was it registered?)', space);

src = inMhd;
for k = 1:numel(chain)
    tp = chain{k};
    if o.Mask, tp = nearest_neighbour_copy(tp); end
    if k == numel(chain), d = outDir; else, d = fullfile(outDir, sprintf('step%d', k)); end
    if ~isfolder(d), mkdir(d); end
    [st, msg] = system(sprintf('"%s" -in "%s" -tp "%s" -out "%s"', transformix, src, tp, d));   % output captured in msg
    if st ~= 0, error('transformix failed (%d) for %s\n%s', st, src, msg); end
    src = fullfile(d, 'result.mhd');
end
outMhd = src;
end


function tpNN = nearest_neighbour_copy(tp)
% Copy of a transform file that resamples with nearest neighbour into unsigned char.
txt = fileread(tp);
txt = regexprep(txt, '\(ResampleInterpolator\s+"[^"]+"\)', '(ResampleInterpolator "FinalNearestNeighborInterpolator")');
txt = regexprep(txt, '\(FinalBSplineInterpolationOrder\s+[-0-9.]+\)', '(FinalBSplineInterpolationOrder 0)');
txt = regexprep(txt, '\(ResultImagePixelType\s+"[^"]+"\)', '(ResultImagePixelType "unsigned char")');
assert(contains(txt, 'FinalNearestNeighborInterpolator') && contains(txt, '"unsigned char"'), ...
    'Could not set nearest neighbour in %s', tp);
tpNN = strrep(tp, '.txt', '_NN.txt');
fid = fopen(tpNN, 'w'); fwrite(fid, txt); fclose(fid);
end
