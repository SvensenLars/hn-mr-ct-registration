function T = register_mr_to_ct(ct, t2, dwi, dce, outDir, varargin)
%REGISTER_MR_TO_CT  Register DWI and DCE to T2, and T2 to CT (rigid, then B-spline).
%
%   T = register_mr_to_ct(ct, t2, dwi, dce, outDir)
%   T = register_mr_to_ct(..., 'T2toCTInit', initFile, 'ParamDir', dir, 'ElastixDir', dir)
%
%   ct, t2, dwi, dce  MetaImage (.mhd) files, already prepared: cropped to the region of
%                     interest, CT in HU + 1024, one 3D volume each (for DCE, one frame
%                     or a mean of frames). Pass dce = '' if there is no DCE.
%   outDir            folder for the elastix output (created).
%
%   Three registrations, each rigid followed by B-spline, with the T2 as the MR anchor:
%       DWI -> T2   parameters/rigid.txt + parameters/bspline_dwi.txt
%       DCE -> T2   parameters/rigid.txt + parameters/bspline.txt
%       T2  -> CT   parameters/rigid.txt + parameters/bspline.txt
%
%   T is a struct with the final transform file of each registration (dwi_to_t2,
%   dce_to_t2, t2_to_ct). Use map_to_ct(T, ...) to bring images and masks to the CT.
%
%   Options
%     'T2toCTInit'  elastix transform file to start T2 -> CT from (default: none; the
%                   rigid step then starts from the image centres)
%     'ParamDir'    folder with rigid.txt, bspline.txt, bspline_dwi.txt (default: ../parameters)
%     'ElastixDir'  folder with the elastix binary (default: env ELASTIX_DIR, else PATH)

p = inputParser;
p.addParameter('T2toCTInit', '');
p.addParameter('ParamDir', fullfile(fileparts(fileparts(mfilename('fullpath'))), 'parameters'));
p.addParameter('ElastixDir', getenv('ELASTIX_DIR'));
p.parse(varargin{:}); o = p.Results;

elastix = fullfile(o.ElastixDir, 'elastix');
if isempty(o.ElastixDir), elastix = 'elastix'; end
rigid   = fullfile(o.ParamDir, 'rigid.txt');
bspline = fullfile(o.ParamDir, 'bspline.txt');
bsplineDWI = fullfile(o.ParamDir, 'bspline_dwi.txt');

T = struct('dwi_to_t2', '', 'dce_to_t2', '', 't2_to_ct', '');
T.dwi_to_t2 = rigid_then_bspline(elastix, t2, dwi, fullfile(outDir, 'dwi_to_t2'), rigid, bsplineDWI, '');
if ~isempty(dce)
    T.dce_to_t2 = rigid_then_bspline(elastix, t2, dce, fullfile(outDir, 'dce_to_t2'), rigid, bspline, '');
end
T.t2_to_ct = rigid_then_bspline(elastix, ct, t2, fullfile(outDir, 't2_to_ct'), rigid, bspline, o.T2toCTInit);
end


function tp = rigid_then_bspline(elastix, fixed, moving, out, rigid, bspline, init)
% Rigid registration, then B-spline registration started from the rigid result.
dR = fullfile(out, 'rigid'); dB = fullfile(out, 'bspline');
mkdir_if(dR); mkdir_if(dB);
t0 = '';
if ~isempty(init)
    % with a starting transform, switch off the rigid file's centre-of-image initialisation
    txt = regexprep(fileread(rigid), '\(AutomaticTransformInitialization\s+"true"\)', ...
        '(AutomaticTransformInitialization "false")');
    rigid = fullfile(dR, 'rigid_from_init.txt'); write_text(rigid, txt);
    t0 = sprintf(' -t0 "%s"', init);
end
run(sprintf('"%s" -f "%s" -m "%s" -p "%s"%s -out "%s"', elastix, fixed, moving, rigid, t0, dR));
run(sprintf('"%s" -f "%s" -m "%s" -p "%s" -t0 "%s" -out "%s"', elastix, fixed, moving, bspline, ...
    fullfile(dR, 'TransformParameters.0.txt'), dB));
tp = fullfile(dB, 'TransformParameters.0.txt');
end

function run(cmd)
[st, msg] = system(cmd);              % output is captured in msg, not printed
if st ~= 0, error('elastix failed (%d): %s\n%s', st, cmd, msg); end
end

function mkdir_if(d)
if ~isfolder(d), mkdir(d); end
end

function write_text(f, txt)
fid = fopen(f, 'w'); fwrite(fid, txt); fclose(fid);
end
