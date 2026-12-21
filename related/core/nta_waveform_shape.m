function [results]=nta_waveform_shape(data,cfg)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%This function calculates sharpness and steepness measures to characterize
%waveform shapes (Cole et al., 2017).
%The Signal processing toolbox (SPT) needs to be installed for filtering operations.

%   data: input data, Nx1 double
%CONFIGURATION STRUCTURE:
%   cfg.freq: frequency of interest [Hz]. 1x2 vector, double, default: [13 30]
%   cfg.fs: sampling rate [Hz]. 1x1 vector, double, default: 1000
%   cfg.width: time interval left and right from peak/through used for
%   estimation of sharpness [ms]. 1x1 vector, double, default: 5
%OUTPUT:
%   results.sharp_peak: average peak sharpness, 1x1, double
%   results.sharp_throughs: average through sharpness, 1x1, double
%   results.sharp_ratio: sharpness ratio, 1x1, double
%   results.steep_rise: average rise steepness, 1x1, double
%   results.steep_fall: average fall steepness, 1x1, double
%   results.steep_ratio: steepness ration, 1x1, double
%DEPENDENCIES:
%   butter (SPT!), filtfilt (SPT!)
%Author: Immo Weber, 2022

%Measures published in
%Cole, Scott R., et al. "Nonsinusoidal beta oscillations reflect cortical
%pathophysiology in Parkinson's disease."
%Journal of Neuroscience 37.18 (2017): 4830-4840.
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'freq')==1
    freq=cfg.freq;
else
    freq=[13 30];
end

if isfield(cfg,'fs')==1
    fs=cfg.fs;
else
    fs=1000;
end

if isfield(cfg,'width')==1
    width=cfg.width/1000;
else
    width=0.005;
end

offset=max(1,round(fs*width));
data=zscore(data(:));
filtered=data;
if any(freq~=0)
    [b,a]=butter(4,2*freq/fs,'bandpass');
    filtered=filtfilt(b,a,data);
end
% Adjacent crossings bound a complete positive or negative half-cycle.
crossings=find(diff(filtered>=0)~=0);
peaks=[];
troughs=[];
for k=1:numel(crossings)-1
    segment=crossings(k)+1:crossings(k+1);
    positive=filtered(segment(1))>=0;
    if positive
        [~,j]=max(data(segment));
    else
        [~,j]=min(data(segment));
    end
    i=segment(j);
    if i<=offset || i+offset>numel(data), continue; end
    if positive
        peaks(end+1)=i;
    else
        troughs(end+1)=i;
    end
end
assert(~isempty(peaks) && ~isempty(troughs),'No complete waveform.');
sharp=@(ix) mean(data(ix)-(data(ix-offset)+data(ix+offset))/2);
peak_sharpness=sharp(peaks);
through_sharpness=-sharp(troughs);
sharp_ratio=max(peak_sharpness/through_sharpness,through_sharpness/peak_sharpness);
extrema=sort([peaks troughs]);
rises=[]; falls=[];
for k=1:numel(extrema)-1
    slopes=diff(data(extrema(k):extrema(k+1)));
    if ismember(extrema(k),troughs)
        rises(end+1)=max(slopes);
    else
        falls(end+1)=-min(slopes);
    end
end
assert(~isempty(rises) && ~isempty(falls),'Need a full rise and fall.');
rise_steepness=mean(rises);
decay_steepness=mean(falls);
steep_ratio=max(decay_steepness/rise_steepness,rise_steepness/decay_steepness);
results.sharp_peak=peak_sharpness;
results.sharp_through=through_sharpness;
results.sharp_ratio=sharp_ratio;
results.steep_rise=rise_steepness;
results.steep_fall=decay_steepness;
results.steep_ratio=steep_ratio;
end