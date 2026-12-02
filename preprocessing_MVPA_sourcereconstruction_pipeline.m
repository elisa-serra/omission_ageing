
%% AUDIT MEM DEM 2023 - PREPROCESSING
% Authors: Leonardo Bonetti & Elisa Serra.
% This project copy is edited from the original code:
% https://github.com/leonardob92/SpatiotemporalBrainHierarchiesAuditoryMemoryRecognitionPredictiveCoding_NatureCommunications/blob/main/BrainHierarchiesAuditoryMemoryRecognitionPredictiveCoding_NatureCommunications_FINAL.m

%% Maxfilter
%OBS! To set-up maxfilter the first time, follow these steps (source:  wiki.pet.auh.dk/wiki/Utility_functions_for_CFIN_servers)
% 1. open terminal window and type: 
%       gedit .bashrc
% 2. copy the following line to the beginning of the file, save and close
%    the window: 
%       source /usr/local/common/meeg-cfin/configurations/setup_environment.sh
% 3. in same terminal window, type: 
%       gedit .bash_profile
% 4. copy following 3 lines into the file, save and close window:
%       if [ -f $HOME/.bashrc ]; then
%           source $HOME/.bashrc
%       fi

%OBS! before running maxfilter you need to close matlab, open the terminal and write: 'use anaconda', then open matlab and run maxfilter script

maxfilter_path = '/neuro/bin/util/maxfilter';
project = 'MINDLAB2023_MEG-AuditMemDement';
maxDir = '/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc'; %output path
movement_comp = 0; %1 = yes; 0 = no

path = '/raw/sorted/MINDLAB2023_MEG-AuditMemDement'; %path with all the subjects folders
jj = dir([path '/0*']); %list all the folders starting with '0' in order to avoid hidden files
for ii = 80 %later for ii 90 (but first try with mov comp 1  %10:length(jj) %over subjects
    cart = [jj(ii).folder '/' jj(ii).name]; %create a path that combines the folder name and the file name
    pnana = dir([cart '/2*']); %search for folders starting with '2'
    for pp = 1:length(pnana) %loop to explore ad analyze all the folders inside the path above
        cart2 = [pnana(1).folder '/' pnana(pp).name];
        pr = dir([cart2 '/ME*']); %looks for meg folder
        if ~isempty(pr) %if pr is not empty, proceed with subfolders inside the meg path
            pnunu = dir([pr(1).folder '/' pr(1).name '/0*']);
            for dd = 1:length(pnunu) %over experimental blocks
                fpath = dir([pnunu(1).folder '/' pnunu(dd).name '/files/*.fif']); % looks for .fif file
                rawName = ([fpath.folder '/' fpath.name]); %assigns the final path of the .fif file to the rawName path used in the maxfilter command
                maxfName = ['SUBJ' jj(ii).name '_' fpath.name(1:end-4)]; %define the output name of the maxfilter processing
                if movement_comp == 1
                    %movement compensation
                    cmd = ['submit_to_cluster -q maxfilter.q -n 4 -p ' ,project, ' "',maxfilter_path,' -f ',[rawName],' -o ' [maxDir '/' maxfName '_tsssdsm.fif'] ' -st 4 -corr 0.98 -movecomp -ds 4 ',' -format float -v | tee ' [maxDir '/log_files/' maxfName '_tsssdsm.log"']];
                else %no movement compensation (to be used if HPI coils did not work properly)
                    cmd = ['submit_to_cluster -q maxfilter.q -n 4 -p ' ,project, ' "',maxfilter_path,' -f ',[rawName],' -o ' [maxDir '/' maxfName '_tsssds.fif'] ' -st 4 -corr 0.98 -ds 4 ',' -format float -v | tee ' [maxDir '/log_files/' maxfName '_tsssdsm.log"']];
                end
                system(cmd);
            end
        end
    end
end


%% LBPD_startup_D

pathl = '/projects/MINDLAB2023_MEG-AuditMemDement/scripts/elisa/LBPD_e'; %path to stored functions
addpath(pathl);
LBPD_startup_D(pathl);
addpath('/projects/MINDLAB2023_MEG-AuditMemDement/scripts/elisa/Cluster_ParallelComputing_elisa') %add the path where is the function for submit the jobs to the server


%% Converting the .fif files into SPM objects
% Make sure you are in the right path before running thi ssection 
fif_list = dir('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/*.fif'); %path to SPM objects

for ii = 562 %:length(fif_list) % 87, 90, 95] over the .fif files
    S = []; %structure 'S'                   
    S.dataset = [fif_list(ii).folder '/' fif_list(ii).name];
    D = spm_eeg_convert(S);
%     D = job2cluster(@cluster_spmobject, S); %actual function for conversion
end

%% Removing bad segments using OSLVIEW

%checks data for potential bad segments (periods)
%marking is done by right-clicking in the proximity of the event and click on 'mark event'
%a first click (green dashed label) marks the beginning of a bad period
%a second click indicates the end of a bad period (red)
%this will mean that we are not using about half of the data, but with such bad artefacts this is the best we can do
%we can still obtain good results with what remains
%NB: Push the disk button to save to disk (no prefix will be added, same name is kept)

%OBS! remember to check for bad segments of the signal both at 'megplanar' and 'megmag' channels (you can change the channels in the OSLVIEW interface)

%OBS! remember to mark the trial within the bad segments as 'badtrials' and use the label for removing them from the Averaging (after Epoching) 
spm_list = dir('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/spmeeg*.mat'); %path to SPM objects


for ii = 547 %597:length(spm_list) %over experimental blocks %OBS!
    D = spm_eeg_load([spm_list(ii).folder '/' spm_list(ii).name]);
    D = oslview(D);
    D.save(); %save the selected bad segments and/or channels in OSLVIEW
    disp(ii)
end

% ALL SUBJECTS ARE OK: refer to spreadsheet on google drive to see details of head movement compensation (some subjects were run without it).

%% AFRICA denoising (part I)
% if first time, type 'select_repository_version' in command window and
% select latest option
%setting up the cluster
clusterconfig('scheduler', 'cluster');
clusterconfig('long_running', 1); %there are different queues for the cluster depending on the number and length of the jobs you want to submit 
clusterconfig('slot', 1); %slot in the queu
addpath('/projects/MINDLAB2023_MEG-AuditMemDement/scripts/elisa/Cluster_ParallelComputing_elisa') %add the path to the function that submits the jobs to the cluster


%%

%% AFRICA denoising (part II)

% v = [11 12 19 32];
%visual inspection and removal of artifacted components
%look for EOG and ECG channels (usually the most correlated ones, but check a few more just in case)
spm_list = dir('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/spmeeg*.mat');


for ii = 1:length(spm_list) 
  % if ~ismember(ii, excluded)
    D = spm_eeg_load([spm_list(ii).folder '/' spm_list(ii).name]);
    D = osl_africa(D,'do_ident','manual','do_remove',false,'artefact_channels',{'EOG','ECG'});
    %hacking the function to manage to get around the OUT OF MEMORY problem..
    S = [];
    S.D = D;
    jobid = job2cluster(@cluster_rembadcomp,S);
%   D.save();
    disp(ii)
%    else 
%        data(ii) = 0;
end
%end

%% Clean SPMs from random triggers (STM)

spm_dirlist = dir('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/spmeeg*stm*.mat');

nFiles = numel(spm_dirlist);
cleaned_spm_list    = cell(nFiles,1);   % expected cleaned filenames (optional)
cleaned_events_list = cell(nFiles,1);   % store cleaned events (in-memory)
reports             = cell(nFiles,1);

for ii = 1:nFiles
    origfile = fullfile(spm_dirlist(ii).folder, spm_dirlist(ii).name);
    cleaned_spm_list{ii} = fullfile(spm_dirlist(ii).folder, ['clean_' spm_dirlist(ii).name]); % expected name

    try
        % NOTE: clean_spmeeg_events must return [report, ev_clean]
        [rpt, ev_clean] = clean_spmeeg_events(origfile, 'ValidValues', [10 30 110 130 150 170]);
    catch ME
        warning('clean_spmeeg_events failed for %s: %s. Falling back to original events.', origfile, ME.message);
        rpt = struct('subject', spm_dirlist(ii).name, 'orig_nEvents', NaN, 'kept_nEvents', NaN, 'removed_nEvents', NaN, 'rescale_factor',1, 'warnings',{{'clean failed'}});
        ev_clean = []; % empty -> fallback to original events later
    end

    reports{ii} = rpt;
    cleaned_events_list{ii} = ev_clean; % may be empty if cleaning not needed/failed
end

%% after cleaning loop finishes
disp(['cleaned files: ' num2str(numel(cleaned_spm_list))])
disp(['cleaned events stored: ' num2str(numel(cleaned_events_list))])
% show a sample report
reports(1:min(6,numel(reports)))
% check the filename mapping for first few
for k=1:min(6,numel(spm_dirlist))
    fprintf('%d: dirname=%s  cleaned_exists=%d\n', k, spm_dirlist(k).name, ~isempty(cleaned_events_list{k}));
end

%% Epoching: one epoch per old/new excerpt (baseline = (-)100ms)

prefix_tobeadded = 'e_alltrials'; %adds this prefix to epoched files
spm_list = dir('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/spmeeg*stm*.mat');%cleaned_spm_list;%dir('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/spmeeg*stm*.mat');
pablo = 1; %random number that must be multiplied to our original triggers code

shift_info = readtable('/projects/MINDLAB2023_MEG-AuditMemDement/scripts/elisa/new_trigs_ltm/timing_corrections_ltm.csv', 'TextType', 'string');
shift_info.Properties.VariableNames{1} = 'x_MelodyName';

% add an if, creating e and e2 prefix. e with all together, 2 to run per
% different trial type 
for ii = 1:length(spm_list) %over .mat files 
    % Load the SPM object for this subject (spm_list entries are paths/cellstr)
    D = spm_eeg_load(spm_list{ii});
    D = D.montage('switch',0);
    dummy = D.fname;

    % --- find original filename and match into spm_dirlist ---
    [~, fname, fext] = fileparts(spm_list{ii});
    fname_with_ext = [fname fext];

    % handle 'clean_' prefix if present in spm_list entry
    prefix = 'clean_';
    if strncmp(fname, prefix, numel(prefix))
        orig_fname_with_ext = [fname(numel(prefix)+1:end) fext];
    else
        orig_fname_with_ext = fname_with_ext;
    end

    % locate index in spm_dirlist (the dir listing we used when cleaning)
    match_idx = find(strcmp(orig_fname_with_ext, {spm_dirlist.name}), 1);

    % use cleaned events if available, otherwise original
    if ~isempty(match_idx) && ~isempty(cleaned_events_list{match_idx})
        events = cleaned_events_list{match_idx};   % cleaned, in-memory events
    else
        events = D.events;                          % fallback
    end


    subj_id = regexp(dummy, 'SUBJ(\d+)', 'tokens', 'once');
    subj_str = subj_id{1};

    behav_csv_path = ['/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/MEG_BehaviouralResults/ltm_csvs/k1/Subj_' subj_str '_Block_4_Extra_LTM2k1.csv'];
    behav_data = readtable(behav_csv_path, 'TextType', 'string');
    %takes the correct triggers sent during the recording
    % --- Build trigcor using only STI101_up and never trigger code 10 ---
    valid_vals = [30, 110, 130, 150, 170];  % allowed trigger codes (explicitly exclude 10)
    trigcor = zeros(0,1);                   % final vector of onset times
    used_behav = [];                        % logical mask for used behavioural rows

    % find behavioural trigger column robustly
    behav_vars = behav_data.Properties.VariableNames;
    if any(strcmpi(behav_vars,'Trig'))
        behav_trigs_col = behav_data.('Trig');
    elseif any(strcmpi(behav_vars,'trig'))
        behav_trigs_col = behav_data.('trig');
    elseif width(behav_data) >= 6
        % fallback: use column 6 if unnamed (adjust if your table differs)
        behav_trigs_col = behav_data{:,6};
    else
        error('Cannot find trigger column in behav_data. Inspect behav_data.Properties.VariableNames');
    end
    behav_trigs = double(behav_trigs_col(:));
    nBehav = numel(behav_trigs);
    used_behav = false(nBehav,1);

    % find behavioural trial names (for shift matching)
    if any(strcmpi(behav_vars,'trial'))
        behav_trials = behav_data{:, strcmpi(behav_vars,'trial')};
    else
        % fallback to 3rd column (your behav csv screenshot earlier)
        behav_trials = behav_data{:,3};
    end

    % compute expected = number of behavioural rows with valid triggers (exclude 10)
    expected = sum(ismember(behav_trigs, valid_vals));

    % safety: nothing to do if no events
    if isempty(events) || ~isstruct(events)
        warning('Subject %s: no events available — skipping trig build', subj_str);
    else
        nEvents = numel(events);
        for ieve = 1:nEvents
            % get event type safely
            evtype = events(ieve).type;
            if isempty(evtype), continue; end
            try evtype_str = char(evtype); catch, evtype_str = ''; end

            % only take exact 'STI101_up'
            if ~strcmp(evtype_str, 'STI101_up'), continue; end

            % value robustly
            v = events(ieve).value;
            if isnumeric(v)
                vnum = double(v);
            else
                vnum = str2double(char(v));
            end
            if isnan(vnum)
                fprintf('Skipping event %d: non-numeric value\n', ieve);
                continue;
            end

            % skip code 10 explicitly
            if round(vnum) == 10
                % skip these as requested
                continue;
            end

            % skip values not in valid_vals
            if ~ismember(round(vnum), valid_vals)
                fprintf('Skipping unknown/unwanted trigger value %g at event %d\n', vnum, ieve);
                continue;
            end

            % find next unused behavioural row with same trigger value
            idx = find(~used_behav & (behav_trigs == round(vnum)), 1, 'first');
            if isempty(idx)
                fprintf('No behavioural row left for trigger %g (event %d) — skipping\n', vnum, ieve);
                continue;
            end

            % mark used
            used_behav(idx) = true;

            % trial name for shift matching
            try
                trial_name = behav_trials(idx);
            catch
                trial_name = '';
            end

            % find shift index in shift_info
            try
                melodies = string(shift_info.x_MelodyName);
                tname = string(trial_name);
                idx_shift = find(melodies == tname, 1);
            catch
                idx_shift = [];
            end

            if isempty(idx_shift)
                shift_delay_ms = 0;
                fprintf('No shift_info match for behav row %d (%s) — using 0ms\n', idx, char(trial_name));
            else
                shift_delay_ms = shift_info.ShiftMS(idx_shift);
            end

            % compute trig time with shift and append
            trig_time = events(ieve).time + double(shift_delay_ms)/1000;
            trigcor(end+1,1) = trig_time;
        end
    end

    % final reporting and gate
    nTrig = numel(trigcor);
    fprintf('Subject %s: matched %d behavioural trials via triggers (found events:%d, behav rows:%d, expected %d)\n', ...
        subj_str, nTrig, numel(events), nBehav, expected);

    % decide acceptance threshold (tolerant: 80% of expected)
    min_ok = max(1, round(expected * 0.80)); % at least 1
    if nTrig < min_ok
        warning('Subject %s: low matched-trigger count (%d / %d) - keep with caution', subj_str, nTrig, expected);
        % you can choose to continue (keep subject) or skip:
        % continue;   % <-- uncomment this to skip epoching for low-match subjects
    end

    trl_sam = zeros(length(trigcor),3); %prepare the samples matrix with 0's in all its cells
    trl_sec = zeros(length(trigcor),3); %prepare the seconds matrix with 0's in all its cells
    %deftrig = zeros(length(trigcor),1); %this is not useful
    for k = 1:length(trigcor) %over selected triggers
        %deftrig(k,1) = 0.012 + trigcor(k,1); %adding a 0.012 seconds delay to the triggers sent during the experiment (this delay was due to technical reasons related to the stimuli)
        pretrig = -100;
        posttrig = 3400;
        
        trl_sec(k,1) = trigcor(k,1) + pretrig/1000; %beginning time-window epoch in s (please note that we computed this operation two times, obtaining two slightly different pre-stimulus times.
        trl_sec(k,2) = trigcor(k,1) + posttrig/1000; %end time-window epoch in seconds
        trl_sec(k,3) = trl_sec(k,2) - trl_sec(k,1); %range time-windows in seconds
        trl_sam(k,1) = round(trl_sec(k,1) * 250) + 1; %beginning time-window epoch in samples %250Hz per second
        trl_sam(k,2) = round(trl_sec(k,2) * 250) + 1; %end time-window epoch in samples
        trl_sam(k,3) = -25; %sample before the onset of the stimulus (corresponds to 0.100ms)
    end
    dif = trl_sam(:,2) - trl_sam(:, 1); %difference between the end and the beginning of each sample (just to make sure that everything is fine)
    if ~all(dif == dif(1)) %checking if every element of the vector are the same (i.e. the length of the trials is the same; we may have 1 sample of difference sometimes because of different rounding operations..)
        trl_sam(:,2) = trl_sam(:,1) + dif(1);
    end
    %creates the epochinfo structure that is required for the source reconstruction later
    epochinfo.trl = trl_sam;
    epochinfo.time_continuous = D.time;
    %switch the montage to 0 because for some reason OSL people prefer to do the epoching with the not denoised data
    D = D.montage('switch',0);
    %build structure for spm_eeg_epochs
    S = [];
    S.D = D;
    S.trl = trl_sam;
    S.prefix = prefix_tobeadded;
    D = spm_eeg_epochs(S);

    % ---- SAFETY CHECK AFTER EPOCHING ----
    epochinfo = D.epochinfo;

    if ~isstruct(epochinfo)
        error('epochinfo is not a struct (class = %s). Cannot access epochinfo fields.', class(epochinfo));
    end

    if ~isfield(epochinfo,'trl')
        error('epochinfo.trl missing after epoching.');
    end

    if ~isnumeric(epochinfo.trl)
        error('epochinfo.trl must be numeric, got %s', class(epochinfo.trl));
    end
    % ------------------------------------
    %store the epochinfo structure inside the D object
    D.epochinfo = epochinfo;
    D.save();
    %take bad segments registered in OSLVIEW and check if they overlap with the trials. if so, it gives the number of overlapped trials that will be removed later

    count = 0;
    Bad_trials = zeros(length(trl_sec),1);
    for kkk = 1:length(events) %over events
        if strcmp(events(kkk).type,'artefact_OSL')
            for k = 1:length(trl_sec) %over trials
                if events(kkk).time - trl_sec(k,2) < 0 %if end of trial is > than beginning of artifact
                    if trl_sec(k,1) < (events(kkk).time + posttrig/1000) %if beginning of trial is < than end of artifact
                        Bad_trials(k,1) = 1; %it is a bad trial (stored here)
                        count = count + 1;
                    end
                end
            end
        end
    end
    %if bad trials were detected, their indices are stored within D.badtrials field
    disp(spm_list(ii).name);
    if count == 0
        disp('there are no bad trials marked in oslview');
    else
        
        %             D = badtrials(D,find(Bad_trials),1); %get the indices of the badtrials marked as '1' (that means bad)
        %D = conditions(D,find(Bad_trials),1); %get the indices of the badtrials marked as '1' (that means bad)
        epochinfo = D.epochinfo;
        xcv = find(Bad_trials == 1);
        %this should be done only later.. in any case.. not a problem..
        for jhk = 1:length(xcv)
            D = D.conditions(xcv(jhk),'Bad');
            epochinfo.conditionlabels(xcv(jhk)) = {'Bad'};
            disp([num2str(ii) ' - ' num2str(jhk) ' / ' num2str(length(xcv))])
        end
        D.epochinfo = epochinfo;
        D.save(); %saving on disk
        disp('bad trials are ')
        length(D.badtrials)
    end
    D.save();
    disp([num2str(ii)])
end

%% Label the trial conditions after shift
epoch_list = dir('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/e_alltrials*_stm*.mat');
csv_basepath = '/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/MEG_BehaviouralResults/stm_csvs';
pref = 'labeled_';

% make sure outfolder exists BEFORE we try to save backups
outfolder = '/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/MEG_BehaviouralResults/labels';
if ~exist(outfolder,'dir'), mkdir(outfolder); end

for ii = 1:length(epoch_list)   
    D = spm_eeg_load(fullfile(epoch_list(ii).folder, epoch_list(ii).name));
    dummy = D.fname;

    subj_id = regexp(dummy, 'SUBJ(\d+)', 'tokens', 'once');
    if isempty(subj_id)
        warning('Could not parse subject id from %s — skipping.', dummy);
        continue;
    end
    subj_str = char(subj_id{1});         % make a plain char for filenames

    % === Load behavioral .csv ===
    behav_csv_path = fullfile(csv_basepath, ['Subj_' subj_str '_Block_2_STM.csv']);
    if exist(behav_csv_path, 'file') ~= 2
        warning('CSV not found for %s — skipping.', dummy);
        continue;
    end
    behav_data = readtable(behav_csv_path, 'TextType', 'string');

    % === Trial count sanity check & robust mapping to SPM trial indices ===
    n_beh = height(behav_data);
    n_spm = D.ntrials;

    if n_spm ~= n_beh
        warning('Subject %s: SPM trials=%d, beh rows=%d -> aligning to min(%d).', ...
                subj_str, n_spm, n_beh, min(n_spm,n_beh));
    end
    nmin = min(n_spm, n_beh);
    behav_data = behav_data(1:nmin,:);      % truncate behaviour if needed
    nTrialsToProcess = nmin;

    % optional: save original events for debugging
    ev_backup = D.trials.events;
    save(fullfile(outfolder, ['events_backup_' subj_str '.mat']), 'ev_backup', '-v7.3');

    % --- main labeling loop (use nTrialsToProcess) ---
    labels = strings(nTrialsToProcess,1);
    for k = 1:nTrialsToProcess
        % ensure trial string and response are robust types
        trial_str = lower(strtrim(char(behav_data.trial{k}))); % char() for older MATLAB/SPM compatibility
        resp_raw = behav_data.response(k);
        resp = double(resp_raw);    % numeric compare (safe if already numeric)

        % define base_label and correct_resp (kept your long checks)
        if contains(trial_str, 'orig')
            base_label = 'Old'; correct_resp = 1;
        elseif contains(trial_str, 'm01t3') || contains(trial_str, 'm02t3') || contains(trial_str, 'm03t3') || ...
               contains(trial_str, 'm04t3') || contains(trial_str, 'm05t3') || contains(trial_str, 'm06t3') || ...
               contains(trial_str, 'm07t3') || contains(trial_str, 'm08t3') || contains(trial_str, 'm09t3') || ...
               contains(trial_str, 'm10t3') || contains(trial_str, 'm11t3') || contains(trial_str, 'm12t3') || ...
               contains(trial_str, 'm13t3') || contains(trial_str, 'm15t3') || contains(trial_str, 'm16t3') || ...
               contains(trial_str, 'm17t3') || contains(trial_str, 'm18t3') || contains(trial_str, 'm19t3') || ...
               contains(trial_str, 'm20t3') || contains(trial_str, 'm21t3')
            base_label = 'New_t3'; correct_resp = 4;
        elseif contains(trial_str, 'm01t4') || contains(trial_str, 'm02t4') || contains(trial_str, 'm03t4') || ...
               contains(trial_str, 'm04t4') || contains(trial_str, 'm05t4') || contains(trial_str, 'm06t4') || ...
               contains(trial_str, 'm07t4') || contains(trial_str, 'm08t4') || contains(trial_str, 'm09t4') || ...
               contains(trial_str, 'm10t4') || contains(trial_str, 'm11t4') || contains(trial_str, 'm12t4') || ...
               contains(trial_str, 'm13t4') || contains(trial_str, 'm15t4') || contains(trial_str, 'm16t4') || ...
               contains(trial_str, 'm17t4') || contains(trial_str, 'm18t4') || contains(trial_str, 'm19t4') || ...
               contains(trial_str, 'm20t4') || contains(trial_str, 'm21t4')
            base_label = 'New_t4'; correct_resp = 4;
        else
            base_label = 'Unlabeled'; correct_resp = NaN;
        end

        % accuracy assignment
        if isnan(correct_resp) || resp == 0
            acc = 'NoResponse';
        elseif resp == correct_resp
            acc = 'Correct';
        else
            acc = 'Incorrect';
        end

        % make final label as char for the meeg call (avoid string type)
        lab = char([base_label '_' acc]);
        labels(k) = string(lab);   % always store labels externally (string)

        % Try to set the condition on the SPM object only if method exists
        if ismethod(D,'conditions')
            try
                % call the function-style API (less ambiguous than dot-syntax)
                D = conditions(D, k, lab);
            catch ME
                warning('Subject %s trial %d: conditions() failed — %s. Labels saved externally.', ...
                        subj_str, k, ME.message);
            end
        else
            % conditions method not available: skip and continue (labels kept externally)
            if k == 1
                % only warn once per subject to keep command-window clean
                warning('Subject %s: no conditions(D,...) method available — saving labels externally only.', subj_str);
            end
        end
    end

    % mark bad trials in the object only if method exists (safe)
    if ~isempty(D.badtrials) && ismethod(D,'conditions')
        for b = D.badtrials(:).'
            try
                D = conditions(D, b, 'Bad_trial');
            catch ME
                warning('Subject %s: failed to mark Bad_trial for trial %d — %s', subj_str, b, ME.message);
            end
        end
    end

    % ALWAYS persist the labels externally (canonical source)
    save(fullfile(outfolder, ['conditionlabels_' subj_str '.mat']), 'labels', '-v7.3');

    % Attempt to write into D.epochinfo only if object supports set/get fields safely
    if ismethod(D,'isfield') && D.isfield('epochinfo')
        try
            ei = getfield(D,'epochinfo');   % read
            ei.conditionlabels = labels;    % attach
            % Some SPM versions support setfield(this,'epochinfo',ei) while others do not.
            % Try to write, but DO NOT error if it fails
            try
                D = setfield(D,'epochinfo',ei); %#ok<SFSET>
                % only save D if epochinfo write succeeded
                try
                    D.save();
                catch ME2
                    warning('Subject %s: D.save() failed after writing epochinfo: %s', subj_str, ME2.message);
                end
            catch MEset
                warning('Subject %s: could not write epochinfo into D (labels still saved externally).', subj_str);
            end
        catch MEei
            warning('Subject %s: epochinfo read/write failed: %s (labels saved externally).', subj_str, MEei.message);
        end
    else
        % Do not attempt to change the SPM object if it doesn't expose epochinfo
        % you've already saved labels externally above
    end
end 

%% Defining the conditions - All blocks

%% ONLY FOR MEG SENSOR SPACE

%% Averaging and Combining planar gradiometers

%settings for cluster (parallel computing)
addpath('/projects/MINDLAB2017_MEG-LearningBach/scripts/Cluster_ParallelComputing') %add the path to the function that submits the jobs to the cluster
clusterconfig('scheduler', 'cluster'); %set automatically the long run queue
clusterconfig('long_running', 1); %set automatically the long run queue
clusterconfig('slot', 1); %set manually the job cluster slots
% between 1 and 12 (n x 8gb of ram)

%% averaging

epoch_list = dir('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/e_alltrials*ltm*.mat');
output_prefix_to_be_set = 'acc_m';
v = 1:length(epoch_list);

for ii = 1:length(v)
    input = [];
    input.D = [epoch_list(v(ii)).folder '/' epoch_list(v(ii)).name];
    input.prefix = output_prefix_to_be_set;
    jobid = job2cluster(@sensor_average, input); % this is the command for send the job to the cluster, in the brackets you can find the name on the function to run (afeter the @) and the variable for the input (in this case input)
    % look the script for more details about the function work
end
    

%% combining planar gradiometers

%left off here
average_list = dir ('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/acc_me_all*ltm*.mat'); %dir to epoched files (encoding)
v = 1:length(average_list);

for ii = 1:length(v) %over files
    input = [];
    input.D = [average_list(v(ii)).folder '/' average_list(v(ii)).name];
    D = spm_eeg_load(input.D);
    D = D.montage('switch',1);
    D.save();
    jobid = job2cluster(@combining_planar_cluster, input); % this is the command for send the job to the cluster, in the brackets you can find the name on the function to run (afeter the @) and the variable for the input (in this case input)
end


%% LBPD_startup_D

pathl = '/projects/MINDLAB2023_MEG-AuditMemDement/scripts/elisa/LBPD_e'; %path to stored functions
addpath(pathl);
LBPD_startup_D(pathl);
addpath('/projects/MINDLAB2023_MEG-AuditMemDement/scripts/elisa/Cluster_ParallelComputing_elisa') %add the path where is the function for submit the jobs to the server


%% Plotting and extracting MEG sensor data

block = 2; 
channels_plot = []; % empty for plotting single channels; otherwise number(s) of channels to be averaged and plotted (e.g. [13] or [13 18])
subj = []; %[gsubj{2}(34)]; %empty for all subjects; numbers of subjects with regards to the list indexed here if you want specific subjects%

waveform_singlechannels_label = 1; %1 to plot individual channels
save_data = 0; %1 to save the data on disk
load_data = 0; %set 1 if you want to load the data instead of extracting it from SPM objects
% v = [1]; %subjects
%bad 8,9 and a bit 6 (recogminor)

S = [];
%computing data
if block == 1
    S.conditions = {'Glob_Stand','Glob_Dev','Loc_Stand','Loc_Dev'};
    %     S.conditions = {'Glob_Stand','Glob_Dev','Loc_Stand','Loc_Dev','100'};
elseif block == 2
    S.conditions = {'Old_Correct', 'New_t3_Correct', 'New_t4_Correct'};%{'Original_STM','New_t3k2_STM','New_t4k2_STM'};
%     S.conditions =
%     {'Original_STM','New_t3k1_STM','New_t4k1_STM','New_t3k2_STM','New_t4k2_STM','Melody1_STM'}; 'Old_Correct', 'Old_Incorrect', 'New_t3_Correct', 'New_t3_Incorrect', 'New_t4_Correct', 'New_t4_Incorrect'
elseif block == 3
    S.conditions = {'Inverted_WM','New_k1_WM','New_k2_WM','Melody1_WM'};
    %     S.conditions = {'Old_Correct','New_T1_Correct'};
    %     S.conditions = {'Old_Incorrect','New_T1_Incorrect','New_T3_Incorrect'};
elseif block == 4
%     S.conditions = {'Enc_m1','Enc_m2','Enc_m3','Old_Correct','New_t3k2','New_t4k2'};
%     S.conditions = {'Enc_m1','Enc_m2','Enc_m3','Old_Correct'};
    S.conditions = {'Old_Correct','New_t3k2','New_t4k2'};
elseif block == 5
    S.conditions = {'Old_Correct', 'Old_Incorrect', 'New_t3k1_Correct', 'New_t3k1_Incorrect', 'New_t4k1_Correct', 'New_t4k1_Incorrect'}; %{'Old','New_t3k1','New_t4k1'}
elseif block == 6
    S.conditions = {'Old','O_t1','O_t2','O_t3','O_t4'};
end
if block == 1
    list = dir ('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/P*mmn*_tsss*.mat'); %dir to epoched files (encoding)
    S.y_lim_ampl_wave = []; %limit for amplitude (E.g. [0 120] magnetometes, [0 6] gradiometers)
    S.x_lim_temp_wave = [-0.1 1.0]; %limits for time (in secs) (E.g. [-0.1 3.4])
elseif block == 2
    list = dir ('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/Pacc_me_all*stm*_tsss*.mat'); %dir to epoched files (encoding)
    S.y_lim_ampl_wave = []; %limit for amplitude (E.g. [0 120] magnetometes, [0 6] gradiometers)
    S.x_lim_temp_wave = [-0.1 3.4]; %limits for time (in secs) (E.g. [-0.1 3.4])
elseif block == 3    
    list = dir ('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/P*wm_*tsss*.mat'); %dir to epoched files (encoding)
    S.y_lim_ampl_wave = []; %limit for amplitude (E.g. [0 120] magnetometes, [0 6] gradiometers)
    S.x_lim_temp_wave = [-0.1 3.4]; %limits for time (in secs) (E.g. [-0.1 3.4])
elseif block == 4
    list = dir ('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/P*ltm_1*_tsss*.mat'); %dir to epoched files (encoding)
    S.y_lim_ampl_wave = []; %limit for amplitude (E.g. [0 120] magnetometes, [0 6] gradiometers)
    S.x_lim_temp_wave = [-0.1 3.4]; %limits for time (in secs) (E.g. [-0.1 3.4])
elseif block == 5
    list = dir ('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/Pacc_me_all*ltm_2*_tsss*.mat'); %Pmespmeeg_*ltm_2*_tsss*; Pacc_me_all*ltm_2*_tsss* dir to epoched files (encoding)
    S.y_lim_ampl_wave = []; %limit for amplitude (E.g. [0 120] magnetometes, [0 6] gradiometers)
    S.x_lim_temp_wave = [-0.1 3.4]; %limits for time (in secs) (E.g. [-0.1 3.4])
elseif block == 6
    list = dir ('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/P*ltm_3*_tsss*.mat'); %dir to epoched files (encoding)
    S.y_lim_ampl_wave = []; %limit for amplitude (E.g. [0 120] magnetometes, [0 6] gradiometers)
    S.x_lim_temp_wave = []; %limits for time (in secs) (E.g. [-0.1 3.4])
end
if isempty(subj)
    v = 1:length(list); %subjects
else
    v = subj;
%     S.y_lim_ampl_wave = []; %limit for amplitude (E.g. [0 120] magnetometes, [0 6] gradiometers)
end
if ~exist('chanlabels','var')
%     load('/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/MEG_sensors/recogminor_all_conditions.mat', 'chanlabels')
end
outdir = '/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/MEG_sensors'; %path to write output in
S.outdir = outdir;
S.data = [];
if load_data == 1 %if you already computed and saved on disk the t-tests you can load them here
    load([outdir '/Block_' num2str(block) '.mat'],'time_sel','data_mat','chanlabels');
    S.data = data_mat(:,:,v,:);
    S.chanlabels = chanlabels;
    S.time_real = time_sel;
else %otherwise you can extract the data from SPM MEEG objects (one for each subject)
%     S.spm_list = cell(1,length(list));
% v = 7;
    S.spm_list = cell(1,length(v));
    for ii = 1:length(v)
        S.spm_list(ii) = {[list(v(ii)).folder '/' list(v(ii)).name]};
    end
end

S.timeextract = []; %time-points to be extracted
S.centerdata0 = 0; %1 to make data starting at 0
S.save_data = 0; %only meaningfull if you read data from SPM objects saved on disk
S.save_name_data = ['Block_' num2str(block)];

%individual waveform plotting
if isempty(channels_plot)
    S.waveform_singlechannels_label = waveform_singlechannels_label; %1 to plot single channel waveforms
else
    S.waveform_singlechannels_label = 0; %1 to plot single channel waveforms
end
S.wave_plot_conditions_together = 0; %1 for plotting the average of all
S.mag_lab = 1; %1 for magnetometers; 2 for gradiometers

%averaged waveform plotting
if isempty(channels_plot)
    S.waveform_average_label = 0; %average of some channels
    S.left_mag = 95; %13 %37 (visual) %43 (visual) %199 (visual) %203 (visual) %channels for averaging
else
    S.waveform_average_label = 1; %average of some channels
    S.left_mag = channels_plot; %13 %37 (visual) %43 (visual) %199 (visual) %203 (visual) %channels for averaging
end
% S.left_mag = [2:2:204];
S.legc = 1; %set 1 for legend
% S.left_mag = 99;
S.signtp = {[]};
% S.sr = 150; %sampling rate (Hz)
S.avewave_contrast = 0; %1 to plot the contrast between conditions (averaged waveform)
S.save_label_waveaverage = 0;
S.label_plot = 'c';
%t-tests
S.t_test_for_permutations = 0;
S.cond_ttests_tobeplotted_topoplot = [1 2]; %this is for both topoplot and t-tests!! (here [1 2] means cond1 vs cond2!!!!!!!)

%topoplotting
S.topoplot_label = 0;
S.fieldtrip_mask = '/projects/MINDLAB2023_MEG-AuditMemDement/scripts/elisa/LBPD_e/External';
S.topocontr = 0;
S.topocondsing = [2]; %condition for topoplot
% S.xlim = [0.75 0.85]; %time topolot
% S.xlim = [1.1 1.2]; %time topolot
S.xlim = [3.5 4.3]; 
S.zlimmag = []; %magnetometers amplitude topoplot limits
S.zlimgrad = []; %gradiometers amplitude topoplot limits
S.colormap_spec = 0;
% x = []; x.bottom = [0 0 1]; x.botmiddle = [0 0.5 1]; x.middle = [1 1 1]; x.topmiddle = [1 1 0.5]; x.top = [1 0.95 0]; %yellow - blue
x = []; x.bottom = [0 0 0.5]; x.botmiddle = [0 0.5 1]; x.middle = [1 1 1]; x.topmiddle = [1 0 0]; x.top = [0.6 0 0]; %red - blue
S.colormap_spec_x = x;
S.topoplot_save_label = 0;

[out] = MEG_sensors_plotting_ttest_LBPD_D2(S);


% HERE YOU NEED TO EXTRACT THE DATA FROM THE SPM OBJECTS AND PUT THEM IN A NEW STRUCTURE KEEPING THE ORIGINAL SUBJECTS ID
cnt = 1;
if save_data == 1 %making sure to keep the same ID of the original subjects (not all subjects have all blocks)
    D = spm_eeg_load([S.spm_list{1}]);
    time_sel = D.time; %assuming SPM objects have the same time extent..
    data_mat = zeros(204,length(time_sel),104,length(S.conditions)); %preallocation of space
    for jj = 1:length(S.spm_list) %over subjects
        if cnt <= length(S.spm_list)
            if str2double(S.spm_list{cnt}(81:84)) ~= jj
                disp('PD')
                %             cnt = cnt + 1;
            else
                D = spm_eeg_load(S.spm_list{cnt}); %loading data for each subject
                conds = zeros(1,length(S.conditions));
                for ii = 1:length(S.conditions)
                    conds(ii) = sum(find(strcmp((D.conditions),S.conditions{ii}))); %getting the condition numbers ordered according to the specification of the user in S.conditions (sum to avoid the problem of zero-vector occurring if it does not find the match between the specified label and the data label.. of course if you specify two times the same label in the structure S it crashes as well.. but you would need to be quite peculiar to do that so I assume you will not do that..)
                end
                if sum(double(conds == 0)) > 0 %this used to be an error; now it is converted in warning since user may be interested in plotting (mainly for exploratory reasons) a condition that occurs very seldomly and not for all participants (for instance ERF associated to wrong answers in a simple behavioral task)
                    warning(['for subject ' num2str(jj) ' you have specified a condition name that does not match the condition labels in the data..'])
                end
                chans = D.chanlabels;
                idxMEGc1 = find(strcmp(chans,'MEG0111')); %getting extreme channels indexes (mag)
                %leonardo 16/05/2020
                idxfk = find(strcmp(chans,'MEG0112+0113')); %same for grad
                magI = idxMEGc1:2:idxMEGc1+202; %mag indices (OBS!!! assuming that the order is always: mag - grad - mag - grad.. or the other way around (grad - mag - grad..) but not mag - mag - mag or grad - grad - grad..
                gradI = idxfk:2:idxfk+202; %same concept for grad..
                %             idxMEGc2 = find(strcmp(chans,'MEG2642+2643')); %original
                if isempty(idxMEGc1) || isempty(idxfk)
                    error('the label of the MEG channels do not correspond to the standard ones used in this function.. you need to change either the labels of the function or the ones of your data.. check for spaces between MEG and 0111.. sometimes that is the problem..')
                end
                %leonardo 16/05/2020
                %to avoid confusion reshaping the order of chanlabels according to the order of storage of the MEG channles (mag - grad - mag - grad - mag - grad.. (OBS!! ALWAYS MAG FIRST!)
                chanlabels = cell(1,204);
                chanlabels(1:2:203) = D.chanlabels(magI);
                chanlabels(2:2:204) = D.chanlabels(gradI);
                for hh = 1:length(conds)
                    if conds(hh) ~= 0
                        %leonardo 16/05/2020
                        data_mat(1:2:203,:,jj,hh) = D(magI,:,conds(hh)); %always "mag - grad - mag - grad - mag - grad.." (mag first)
                        data_mat(2:2:204,:,jj,hh) = D(gradI,:,conds(hh)); %then grad
                        %                     data_mat(:,:,jj,hh) = D(idxMEGc1:idxMEGc2,tex,conds(hh)); %original
                    end
                end
                disp(['subject ' num2str(jj) ' computed 2'])
                cnt = cnt + 1;
            end
        end
    end
    data_mat(data_mat==0) = NaN;
    disp(['the total computed subjects are ' num2str(cnt-1)])
    save(['/scratch7/MINDLAB2023_MEG-AuditMemDement/elisa/after_maxfilter_mc/MEG_sensors/Block_' num2str(block)'],'S','time_sel','data_mat','chanlabels')
end
