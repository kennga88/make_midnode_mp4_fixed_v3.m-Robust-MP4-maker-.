% make_midnode_mp4_fixed_v3.m
% Robust MP4 maker with fixed-frame-size enforcement (resizes fallback frames).
clearvars; close all;

% --- read CSVs (must exist in current folder) ---
ramp = readtable('mid_history_ramp.csv');
pulse = readtable('mid_history_pulse.csv');

t1 = ramp.time_s; u1 = ramp.u_mid_m;
t2 = pulse.time_s; u2 = pulse.u_mid_m;

% --- video parameters ---
vfile = 'midnode_responses_fixed_v3.mp4';
fr = 30;                 % fps
nframes = 600;           % total frames in video
tmax = max(t1(end), t2(end));
tframes = linspace(0, tmax, nframes);

% desired fixed figure size (pixels)
vidW = 1200;
vidH = 600;

% create video writer
vw = VideoWriter(vfile,'MPEG-4');
vw.FrameRate = fr;
open(vw);

% create fixed-size figure and axes (make visible)
fig = figure('Units','pixels','Position',[100 100 vidW vidH],'Color','w','Visible','on');
try set(fig,'Renderer','opengl'); catch, end
ax1 = axes('Parent',fig,'Units','normalized','Position',[0.05 0.15 0.38 0.75]);
ax2 = axes('Parent',fig,'Units','normalized','Position',[0.55 0.12 0.4 0.78]);

% initialize left axis
axes(ax1);
plot([0 1],[0 0],'k-','LineWidth',0.8); hold on;
h_ramp_marker = plot(0.35, u1(1), 'bo','MarkerSize',10,'MarkerFaceColor','b');
h_pulse_marker = plot(0.65, u2(1), 'ro','MarkerSize',10,'MarkerFaceColor','r');
xlim([0 1]);
u_min = min([u1; u2]); u_max = max([u1; u2]);
pad = 0.2 * max(abs([u_min u_max]));
ylim([u_min - pad, u_max + pad]);
set(gca,'XTick',[]);
title(ax1, sprintf('Instantaneous mid displacement  t = %.3f s', 0), 'Interpreter','none');

% initialize right axis
axes(ax2);
plot(t1, u1, 'b-','LineWidth',1.4); hold on;
plot(t2, u2, 'r--','LineWidth',1.2);
h_ramp_curr = plot(t1(1), u1(1), 'bo','MarkerFaceColor','b');
h_pulse_curr = plot(t2(1), u2(1), 'ro','MarkerFaceColor','r');
xlim([0 tmax]); ylim([u_min - pad, u_max + pad]);
xlabel('Time (s)'); ylabel('u_{mid} (m)');
legend({'ramp','pulse'}, 'Location','best');
grid on;

drawnow; pause(0.05);

% capture the first frame to define target frame size
gotRefFrame = false;
refFrameSize = [];
refFrameCdata = [];
try
    fr0 = getframe(gcf);                % preferred
    refFrameCdata = fr0.cdata;
    refFrameSize = size(refFrameCdata);
    gotRefFrame = true;
catch
    % fallback to exportgraphics or print
    tmpname = '__tmp_ref_frame.png';
    try
        exportgraphics(gcf, tmpname, 'BackgroundColor','white', 'Resolution',150);
    catch
        try
            print(gcf, tmpname, '-dpng', '-r150');
        catch
            error('Could not capture initial reference frame. Try updating MATLAB or run on a desktop environment.');
        end
    end
    refImg = imread(tmpname);
    delete(tmpname);
    refFrameCdata = refImg;
    refFrameSize = size(refImg);
    gotRefFrame = true;
end

% ensure refFrameSize is [H W 3]
if numel(refFrameSize) == 2
    refFrameSize(3) = 1;
end
refH = refFrameSize(1);
refW = refFrameSize(2);

% write first frame
writeVideo(vw, im2frame(refFrameCdata));

% main loop: capture subsequent frames, resizing if needed
for i = 2:nframes
    tt = tframes(i);
    % nearest sample indices
    [~, idx1] = min(abs(t1 - tt));
    [~, idx2] = min(abs(t2 - tt));
    idx1 = max(1, min(length(t1), idx1));
    idx2 = max(1, min(length(t2), idx2));

    % update markers and title
    set(h_ramp_marker, 'YData', u1(idx1));
    set(h_pulse_marker, 'YData', u2(idx2));
    set(h_ramp_curr, 'XData', t1(idx1), 'YData', u1(idx1));
    set(h_pulse_curr, 'XData', t2(idx2), 'YData', u2(idx2));
    title(ax1, sprintf('Instantaneous mid displacement  t = %.3f s', tt), 'Interpreter','none');

    drawnow; pause(0.001);

    % Try getframe first
    captured = false;
    try
        frcur = getframe(gcf);
        img = frcur.cdata;
        captured = true;
    catch ME1
        % try exportgraphics or print fallback
        tmpname = sprintf('__tmp_frame_%04d.png', i);
        try
            exportgraphics(gcf, tmpname, 'BackgroundColor','white', 'Resolution',150);
            img = imread(tmpname);
            delete(tmpname);
            captured = true;
        catch
            try
                print(gcf, tmpname, '-dpng', '-r150');
                img = imread(tmpname);
                delete(tmpname);
                captured = true;
            catch ME2
                warning('Frame capture failed at frame %d: %s ; fallback also failed: %s', i, ME1.message, ME2.message);
                break;
            end
        end
    end

    if captured
        % If size mismatch, resize to reference size
        [H,W,~] = size(img);
        if H ~= refH || W ~= refW
            img = imresize(img, [refH refW]);
        end
        writeVideo(vw, im2frame(img));
    end
end

try close(vw); catch, end
try close(fig); catch, end
fprintf('Saved animation to %s\n', vfile);
