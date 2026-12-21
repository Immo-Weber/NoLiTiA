function [results]=nta_surrogates(data,cfg)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%Generates surrogate data. Numeric modes retain their legacy definitions.
%   data: input data, Nx1, double
%CONFIGURATION STRUCTURE:
%   cfg.mode:
%       'aaft' Gaussian-scaled phase randomization and rank remapping
%       'iaaft' alternating spectrum and rank projections, default 10 iterations
%       'shuffle' or 'phase' aliases for modes 1 and 2
%       mode==1 random shuffling
%       mode==2 phase randomization
%       mode==3 amplitude adjusted phase randomization
%       mode==4 cut time series at random point and flip second half
%       mode==5 cut time series at random point and switch halves, 1x1,
%       int, default: 1
%   cfg.numit: Number of iterations for amplitude adjustement
%   (mode==3),1x1,int, default: 0
%   cfg.verbose: verbose level [1/0], 1x1, int, default: 1
%OUTPUT:
%   results.cfg: configuration structure
%   results.surr: surrogate time series, Nx1, double
%DEPENDENCIES:
%   -
%Author: Immo Weber, 2018
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'verbose')==1
    verbose=cfg.verbose;
else
    verbose=1;
end
%%%read in parameters%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if isfield(cfg,'mode')==1
    mode=cfg.mode;
else
    mode=1;
    if verbose==1
        disp('No surrogate type specified! Assigning default: random shuffling')
    end
end
if isstring(mode), mode=char(mode); end
if ischar(mode)
    switch mode
        case 'shuffle', mode=1;
        case 'phase', mode=2;
        case 'aaft', mode=6;
        case 'iaaft', mode=7;
        otherwise, error('Unknown surrogate method.');
    end
end
if isfield(cfg,'numit')==1
    numit=cfg.numit;
elseif mode==7
    numit=10;
else
    numit=0;
    if verbose==1
        disp('No number of iterations for amplitude adjustment specified! Assigning default: 0')
    end
end
if size(data,2)>1
    data=data';
end
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

%%%random shuffling%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if mode==1
     surr=data(randperm(size(data,1)),:);
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

%%%phase randomization%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
elseif mode==2 || mode==3
    % Preserve DC, the even-length Nyquist bin and conjugate symmetry.
    n=numel(data);
    spectrum=fft(data);
    positive=(2:floor((n+1)/2))';
    F=spectrum;
    F(positive)=abs(spectrum(positive)).*exp(2i*pi*rand(size(positive)));
    F(n+2-positive)=conj(F(positive));
    surr=real(ifft(F));
    if mode==3
        sorted=sort(data);
        for iteration=0:numit
            if iteration>0
                F=abs(spectrum).*exp(1i*angle(fft(surr)));
                surr=real(ifft(F));
            end
            [~,order]=sort(surr);
            surr(order)=sorted;
        end
    end
elseif mode==4
    out = randperm(length(data),1);
    surr=data;
    surr(out:end)=flipud(data(out:end));
%%%switched surrogates%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
elseif mode==5
    out = randperm(length(data),1);
    surr=data;
    surr=vertcat(data(out+1:end),data(1:out));
elseif mode==6
    % Randomize tied ranks before mapping the data to Gaussian quantiles.
    n=numel(data);
    [~,order]=sortrows([data,rand(n,1)],[1 2]);
    gaussian=zeros(n,1);
    gaussian(order)=sort(randn(n,1));
    randomized=nta_surrogates(gaussian,struct('mode',2,'verbose',0));
    [~,order]=sort(randomized.surr);
    surr=zeros(n,1);
    surr(order)=sort(data);
elseif mode==7
    validateattributes(numit,{'numeric'},{'scalar','integer','positive'});
    target=abs(fft(data));
    ordered=sort(data);
    surr=data(randperm(numel(data)),:);
    for iteration=1:numit
        projected=real(ifft(target.*exp(1i*angle(fft(surr)))));
        [~,order]=sort(projected);
        surr(order)=ordered;
    end
else
    error('Unknown surrogate method.');
end
%%%generate output structure%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
results.cfg=cfg;
results.surr=surr;
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
end
