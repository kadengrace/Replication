%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% PRIZE-LINKED SAVINGS OPTIMAL BEHAVIOR CALCULATION
%
% Purpose:
%   Solves a finite-horizon dynamic programming problem to calculate
%   optimal consumption and savings behavior under uncertainty. Uses
%   experimental data to compare actual participant behavior against
%   theoretical optimal benchmarks.
%
% Author: Kaden Grace, University of Tennessee
% Email: grace@utk.edu
%
% Dependencies:
%   - CompEcon Toolbox by Paul L. Fackler and Mario J. Miranda
%     (included in ./compecon/ directory)
%   - Subject data files from experimental sessions (Excel format)
%
% Inputs:
%   - 11 Excel files containing subject-level experimental data
%     Location: ../../../ztree/subjects files/*_subjects.xlsx
%
% Outputs:
%   - cleanData.csv: Merged dataset with optimal benchmarks and deviations
%     Location: ./output/cleanData.csv
%
% Runtime: Approximately 2-5 minutes depending on system specifications
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

clear all
close all
clc

% Start timer to track execution time
tic;

%--------------------------------------------------------------------------
% SECTION 1: ENVIRONMENT SETUP
%--------------------------------------------------------------------------

% Add CompEcon toolbox to MATLAB path
% This toolbox provides dynamic programming solvers
currentPath = fileparts(mfilename('fullpath'));
compeconPath = fullfile(currentPath, 'compecon');
addpath(genpath(compeconPath));

fprintf('Starting optimal behavior calculation...\n');
fprintf('CompEcon toolbox loaded from: %s\n\n', compeconPath);

%--------------------------------------------------------------------------
% SECTION 2: DATA IMPORT AND CONSOLIDATION
%--------------------------------------------------------------------------

% Define file paths for all experimental sessions
% Each file represents one experimental session with subject-level data
% File naming convention: YYMMDD_HHMM_1_subjects.xlsx
fprintf('Importing experimental data from 11 sessions...\n');

dataPath = fullfile(currentPath, '..', '..', '..', 'ztree', 'subjects files');

filePaths = {...
    fullfile(dataPath, '240424_1220_1_subjects.xlsx'), ...
    fullfile(dataPath, '240503_0958_1_subjects.xlsx'), ...
    fullfile(dataPath, '240503_1240_1_subjects.xlsx'), ...
    fullfile(dataPath, '240503_1441_1_subjects.xlsx'), ...
    fullfile(dataPath, '240508_1011_1_subjects.xlsx'), ...
    fullfile(dataPath, '240918_1345_1_subjects.xlsx'), ...
    fullfile(dataPath, '240920_0936_1_subjects.xlsx'), ...
    fullfile(dataPath, '240920_1047_1_subjects.xlsx'), ...
    fullfile(dataPath, '241002_1409_1_subjects.xlsx'), ...
    fullfile(dataPath, '241002_1555_1_subjects.xlsx'), ...
    fullfile(dataPath, '241004_1013_1_subjects.xlsx')};

% Initialize empty table to store combined data
rawData = table;

% Loop through each file and append to master dataset
for i = 1:length(filePaths)
    % Configure import options to preserve original variable names
    opts = detectImportOptions(filePaths{i}, 'VariableNamingRule', 'preserve');

    % Read current file
    tempTable = readtable(filePaths{i}, opts);

    if i == 1
        % First file initializes the master dataset
        rawData = tempTable;
    else
        % Subsequent files must match common variables due to minor schema differences
        commonVars = intersect(rawData.Properties.VariableNames, tempTable.Properties.VariableNames);

        % Keep only common variables in both tables before appending
        rawData = rawData(:, commonVars);
        tempTable = tempTable(:, commonVars);

        % Append to master dataset
        rawData = [rawData; tempTable];
    end
end

fprintf('Successfully imported %d observations from %d sessions.\n\n', height(rawData), length(filePaths));

%--------------------------------------------------------------------------
% SECTION 3: DATA CLEANING AND PREPARATION
%--------------------------------------------------------------------------

fprintf('Cleaning and organizing data...\n');

% Sort data by session, subject, and period to establish panel structure
rawData = sortrows(rawData, {'SessionID', 'Subject', 'Period'});

% Preserve original period numbers for reference
rawData.original_Period = rawData.Period;

% Standardize period numbering to 1-10 within each game
% Participants played two 10-period games, so periods 11-20 need adjustment
for i = 1:height(rawData)
    if rawData.Period(i) > 10
        rawData.Period(i) = rawData.Period(i) - 10;
    end

    % Fix data corruption issue in April 24, 2024 session
    % In this session, period 10 assets were incorrectly overwritten
    % Reconstruct assets using savings, interest, income, and prize information
    if strcmp(rawData.SessionID{i}, '240424_1220') && rawData.Period(i) == 10
        % Base assets: previous savings with interest plus income
        rawData.assets(i) = round(rawData.save(i-1) * (1 + rawData.rate(i)), 0) + ...
                            rawData.income(i) + rawData.invest(i-1);

        % Subtract expense if shock occurred
        if rawData.incurexpense(i-1) == 1
            rawData.assets(i) = rawData.assets(i) - rawData.expense(i);
        end

        % Add prize if won lottery
        if rawData.win(i) == 1
            rawData.assets(i) = rawData.assets(i) + rawData.prize(i);
        end
    end
end

fprintf('Data cleaning complete.\n\n');

%--------------------------------------------------------------------------
% SECTION 4: TREATMENT-SPECIFIC OPTIMIZATION
%--------------------------------------------------------------------------

% Split data by experimental treatment for parallel processing
% Treatment 4: Control (no PLSA)
% Treatment 5: High Prize PLSA (120 tokens = 6× income)
% Treatment 6: Low Prize PLSA (60 tokens = 3× income)
fprintf('Splitting data by treatment...\n');

rawDataTreatment4 = rawData(rawData.Treatment == 4, :);  % Control
rawDataTreatment5 = rawData(rawData.Treatment == 5, :);  % High Prize
rawDataTreatment6 = rawData(rawData.Treatment == 6, :);  % Low Prize

fprintf('  Treatment 4 (Control): %d observations\n', height(rawDataTreatment4));
fprintf('  Treatment 5 (High Prize PLSA): %d observations\n', height(rawDataTreatment5));
fprintf('  Treatment 6 (Low Prize PLSA): %d observations\n\n', height(rawDataTreatment6));

% Initialize empty table to store results
cleanData = table();

% Define treatment groups for parallel processing
treatmentGroups = {rawDataTreatment4, rawDataTreatment5, rawDataTreatment6};

fprintf('Solving dynamic programming problems in parallel...\n');
fprintf('This may take several minutes...\n\n');

% Solve optimization problem for each treatment group in parallel
% Using parfor loop to leverage multiple CPU cores for faster execution
parfor idx = 1:numel(treatmentGroups)
    % Get current treatment data
    currentTreatment = treatmentGroups{idx};

    % Pack treatment parameters into structure
    treatment = packTreatment(currentTreatment);

    % Solve dynamic programming problem and calculate optimal behavior
    cleanDataLoop = optimize(treatment);

    % Append results to master dataset
    cleanData = [cleanData; cleanDataLoop];
end

fprintf('Optimization complete for all treatments.\n\n');

%--------------------------------------------------------------------------
% SECTION 5: EXPORT RESULTS
%--------------------------------------------------------------------------

% Create output directory if it doesn't exist
outputDir = fullfile(currentPath, 'output');
if ~exist(outputDir, 'dir')
    mkdir(outputDir);
end

% Write results to CSV file
outputFile = fullfile(outputDir, 'cleanData.csv');
writetable(cleanData, outputFile);

fprintf('Results exported to: %s\n', outputFile);
fprintf('Total observations: %d\n', height(cleanData));

% Display total execution time
elapsedTime = toc;
fprintf('\nTotal execution time: %.2f seconds (%.2f minutes)\n', elapsedTime, elapsedTime/60);
fprintf('Optimization complete!\n');


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% HELPER FUNCTION: packTreatment
%
% Purpose:
%   Extracts experimental parameters from raw data and organizes them
%   into a structured format for the optimization algorithm.
%
% Input:
%   rawData - Table containing subject-level experimental data
%
% Output:
%   treatment - Structure containing:
%     * maxAsset: Maximum asset holdings allowed (state space bound)
%     * periods: Number of periods in each game
%     * income: Fixed income per period
%     * interest: Gross interest rate (1 + rate)
%     * R: CARA risk aversion parameter
%     * pShock: Probability of financial shock per period
%     * shock: Magnitude of financial shock
%     * prize: PLSA prize amount (0 if no PLSA)
%     * boost: Utility scaling parameter
%     * rawData: Original data for reference
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function [treatment] = packTreatment(rawData)
    % Extract parameters from experimental data
    % Using max() ensures we get the treatment-level parameter value
    treatment.maxAsset = max(rawData.assets);
    treatment.periods = max(rawData.Period);
    treatment.income = max(rawData.income);
    treatment.interest = (1 + max(rawData.rate));
    treatment.R = max(rawData.R);
    treatment.pShock = max(rawData.probexp);
    treatment.shock = max(rawData.expense);
    treatment.boost = max(rawData.maxconvert);

    % Handle prize variable encoding
    % In the data, prize=1 indicates no PLSA treatment
    if max(rawData.prize) == 1
        treatment.prize = 0;
    else
        treatment.prize = max(rawData.prize);
    end

    % Store raw data for later merging
    treatment.rawData = rawData;
end


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% MAIN OPTIMIZATION FUNCTION: optimize
%
% Purpose:
%   Solves a finite-horizon dynamic programming problem to determine
%   optimal consumption and investment decisions under uncertainty.
%   Compares actual behavior to optimal benchmarks and calculates welfare.
%
% Model Structure:
%   - Finite horizon: T periods
%   - State variable: Assets (A)
%   - Action variables: Consumption (X), PLSA investment (I)
%   - Uncertainty: Financial shocks occur with probability p
%   - PLSA: Lottery-based savings with endogenous win probability
%   - Utility: CARA (Constant Absolute Risk Aversion)
%
% Solution Method:
%   Backward induction using CompEcon's ddpsolve function
%
% Input:
%   treatment - Structure containing model parameters
%
% Output:
%   data - Enhanced dataset with optimal benchmarks and welfare measures
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function [data] = optimize(treatment)

%--------------------------------------------------------------------------
% STEP 1: Initialize Model Parameters
%--------------------------------------------------------------------------

% Unpack treatment structure
maxAsset   = treatment.maxAsset;      % Maximum asset holdings (state space bound)
prize      = treatment.prize;         % PLSA prize amount
income     = treatment.income;        % Fixed income per period
discount   = 1;                       % Discount factor (no discounting)
interest   = treatment.interest;      % Gross interest rate
R          = treatment.R;             % CARA risk aversion parameter
periods    = treatment.periods;       % Number of periods
pShock     = treatment.pShock;        % Probability of financial shock
shock      = treatment.shock;         % Magnitude of shock
boost      = treatment.boost;         % Utility scaling parameter
rawData    = treatment.rawData;

%--------------------------------------------------------------------------
% STEP 2: Define State and Action Spaces
%--------------------------------------------------------------------------

% State space: Asset levels from -maxAsset to +maxAsset
A = (-maxAsset:maxAsset)';
n = length(A);

% Action space: Consumption levels from 0 to maxAsset
X = (0:maxAsset)';
m = length(X);

% Action space: PLSA investment levels from 0 to maxAsset
I = (0:maxAsset)';

% Terminal value function
% Represents utility at end of experiment when assets convert to cash
finalValue = zeros(n, 1);

% Negative terminal value for debt (borrowing penalty)
for i = 1:maxAsset
    finalValue(i) = round(-boost * (1 - exp(-R * -A(i))), 2);
end

% Positive terminal value for positive assets
for i = maxAsset:n
    finalValue(i) = round(boost * (1 - exp(-R * A(i))), 2);
end

%--------------------------------------------------------------------------
% STEP 3: Construct Reward Matrix
%--------------------------------------------------------------------------

% Dimensions: [state, consumption, PLSA investment]
% Elements: Instantaneous utility from consumption
f = zeros(n, m, m);

for i = 1:n          % Current asset state
    for k = 1:m      % Consumption choice
        for j = 1:m  % PLSA investment choice

            % Constraint: Cannot consume + invest more than assets
            if (X(k) + I(j)) > A(i) && X(k) > 0
                f(i,k,j) = -inf;

            % Constraint: Cannot consume while in debt
            elseif i <= maxAsset && X(k) > 0
                f(i,k,j) = -inf;

            % Constraint: Cannot invest in PLSA when prize = 0
            elseif prize == 0 && I(j) > 0
                f(i,k,j) = -inf;

            % Feasible action: Calculate CARA utility
            else
                f(i,k,j) = round(boost * (1 - exp(-R * X(k))), 2);
            end
        end
    end
end

%--------------------------------------------------------------------------
% STEP 4: Construct State Transition Matrices (Periods 1-9)
%--------------------------------------------------------------------------

% Transition matrix maps: [current state, consumption, investment] -> [next state]
% Four possible transitions per action:
%   1. No shock, no PLSA win
%   2. No shock, PLSA win
%   3. Shock, no PLSA win
%   4. Shock, PLSA win

% Preallocate sparse matrix components
rowIndices = zeros(m*m*n*4, 1);  % Current state-action combinations
colIndices = zeros(m*m*n*4, 1);  % Next state
values = zeros(m*m*n*4, 1);      % Transition probabilities

idx = 1;  % Index counter

for i = 1:n          % Current asset state
    for j = 1:m      % PLSA investment choice
        for k = 1:m  % Consumption choice

            % Calculate PLSA win probability (endogenous)
            % Higher investment -> higher win probability
            if prize > 0
                pWin = (interest - 1) * (1 / prize) * I(j);
            else
                pWin = 0;
            end

            %--------------------------------------------------------------
            % Transition 1: No Shock, No PLSA Win
            %--------------------------------------------------------------
            assetNext = max(min(round((A(i) - X(k)) * interest) + income, maxAsset), -maxAsset);
            indexAssetNext = getindex(assetNext, A);

            rowIndices(idx) = (i-1)*m*m + (j-1)*m + k;
            colIndices(idx) = indexAssetNext;

            % Boundary case handling
            if indexAssetNext == maxAsset || indexAssetNext == 0
                values(idx) = 1;
            else
                values(idx) = (1 - pShock) * (1 - pWin);
            end
            idx = idx + 1;

            %--------------------------------------------------------------
            % Transition 2: No Shock, PLSA Win
            %--------------------------------------------------------------
            assetNext = max(min(round((A(i) - X(k)) * interest) + income + prize, maxAsset), -maxAsset);
            indexAssetNext = getindex(assetNext, A);

            rowIndices(idx) = (i-1)*m*m + (j-1)*m + k;
            colIndices(idx) = indexAssetNext;

            if indexAssetNext == maxAsset || indexAssetNext == 0
                values(idx) = 1;
            else
                values(idx) = (1 - pShock) * pWin;
            end
            idx = idx + 1;

            %--------------------------------------------------------------
            % Transition 3: Shock, No PLSA Win
            %--------------------------------------------------------------
            assetNext = max(min(round((A(i) - X(k)) * interest) + income - shock, maxAsset), -maxAsset);
            indexAssetNext = getindex(assetNext, A);

            rowIndices(idx) = (i-1)*m*m + (j-1)*m + k;
            colIndices(idx) = indexAssetNext;

            if indexAssetNext == maxAsset || indexAssetNext == 0
                values(idx) = 1;
            else
                values(idx) = pShock * (1 - pWin);
            end
            idx = idx + 1;

            %--------------------------------------------------------------
            % Transition 4: Shock, PLSA Win
            %--------------------------------------------------------------
            assetNext = max(min(round((A(i) - X(k)) * interest) + income - shock + prize, maxAsset), -maxAsset);
            indexAssetNext = getindex(assetNext, A);

            rowIndices(idx) = (i-1)*m*m + (j-1)*m + k;
            colIndices(idx) = indexAssetNext;

            if indexAssetNext == maxAsset || indexAssetNext == 0
                values(idx) = 1;
            else
                values(idx) = pShock * pWin;
            end
            idx = idx + 1;
        end
    end
end

% Create sparse transition matrix
pSparse = sparse(rowIndices, colIndices, values, m*m*n, n);

%--------------------------------------------------------------------------
% STEP 5: Construct Final Period Transition Matrix (Period 10)
%--------------------------------------------------------------------------

% In final period, agent does not receive additional income
% This creates different transition dynamics

% Preallocate sparse matrix components
rowIndices = zeros(m*m*n*4, 1);
colIndices = zeros(m*m*n*4, 1);
values = zeros(m*m*n*4, 1);

idx = 1;

for i = 1:n
    for j = 1:m
        for k = 1:m

            % Calculate PLSA win probability
            if prize > 0
                pWin = (interest - 1) * (1 / prize) * I(j);
            else
                pWin = 0;
            end

            % Transition 1: No Shock, No PLSA Win (no income)
            assetNext = max(min(round((A(i) - X(k)) * interest), maxAsset), -maxAsset);
            indexAssetNext = getindex(assetNext, A);

            rowIndices(idx) = (i-1)*m*m + (j-1)*m + k;
            colIndices(idx) = indexAssetNext;

            if indexAssetNext == maxAsset || indexAssetNext == 0
                values(idx) = 1;
            else
                values(idx) = (1 - pShock) * (1 - pWin);
            end
            idx = idx + 1;

            % Transition 2: No Shock, PLSA Win
            assetNext = max(min(round((A(i) - X(k)) * interest) + prize, maxAsset), -maxAsset);
            indexAssetNext = getindex(assetNext, A);

            rowIndices(idx) = (i-1)*m*m + (j-1)*m + k;
            colIndices(idx) = indexAssetNext;

            if indexAssetNext == maxAsset || indexAssetNext == 0
                values(idx) = 1;
            else
                values(idx) = (1 - pShock) * pWin;
            end
            idx = idx + 1;

            % Transition 3: Shock, No PLSA Win
            assetNext = max(min(round((A(i) - X(k)) * interest) - shock, maxAsset), -maxAsset);
            indexAssetNext = getindex(assetNext, A);

            rowIndices(idx) = (i-1)*m*m + (j-1)*m + k;
            colIndices(idx) = indexAssetNext;

            if indexAssetNext == maxAsset || indexAssetNext == 0
                values(idx) = 1;
            else
                values(idx) = pShock * (1 - pWin);
            end
            idx = idx + 1;

            % Transition 4: Shock, PLSA Win
            assetNext = max(min(round((A(i) - X(k)) * interest) - shock + prize, maxAsset), -maxAsset);
            indexAssetNext = getindex(assetNext, A);

            rowIndices(idx) = (i-1)*m*m + (j-1)*m + k;
            colIndices(idx) = indexAssetNext;

            if indexAssetNext == maxAsset || indexAssetNext == 0
                values(idx) = 1;
            else
                values(idx) = pShock * pWin;
            end
            idx = idx + 1;
        end
    end
end

% Create sparse final period transition matrix
pFinalSparse = sparse(rowIndices, colIndices, values, m*m*n, n);

%--------------------------------------------------------------------------
% STEP 6: Pack Model and Solve via Backward Induction
%--------------------------------------------------------------------------

model.reward = f;
model.transprob = pSparse;
model.transprobFinal = pFinalSparse;
model.discount = discount;
model.horizon = periods;
model.vterm = finalValue;

% Solve dynamic programming problem using CompEcon's ddpsolve
% Returns: value function, optimal consumption policy, and optimal investment policy
[~, consume, ~, invest] = ddpsolve(model);

%--------------------------------------------------------------------------
% STEP 7: Calculate Optimal Consumption and MPC for Each Observation
%--------------------------------------------------------------------------

% Convert policy matrices from indices to levels
consumeLevels = X(consume);

% Map each observation's asset level to state space index
rawData.assetIndex = zeros(height(rawData), 1);
for i = 1:height(rawData)
    if rawData.assets(i) >= maxAsset
        rawData.assetIndex(i) = getindex(maxAsset, A);
    else
        rawData.assetIndex(i) = getindex(rawData.assets(i), A);
    end
end

% Extract optimal consumption and MPC for each observation
optimalConsume = zeros(height(rawData), 1);
optimalMpc = zeros(height(rawData), 1);

for i = 1:height(rawData)
    % Optimal consumption given current assets and period
    optimalConsume(i) = consumeLevels(rawData.assetIndex(i), rawData.Period(i));

    % Optimal marginal propensity to consume (MPC)
    % MPC = consumption as fraction of current assets
    optimalMpc(i) = optimalConsume(i) / max(rawData.assets(i), eps);
end

% Calculate observed MPC from experimental data
observedMpc = rawData.consume ./ max(rawData.assets, eps);

%--------------------------------------------------------------------------
% STEP 8: Calculate Welfare Across All Possible Shock Scenarios
%--------------------------------------------------------------------------

% Generate all possible shock sequences (2^T combinations)
% Each row represents one possible sequence of shocks across T periods
% 1 = shock occurred, 0 = no shock
shockSituations = dec2bin(0:2^periods-1) - '0';
lotteryWinSituations = dec2bin(0:2^periods-1) - '0';

% Initialize earnings matrix: [shock scenario, lottery scenario]
situationEarnings = zeros(2^periods, 2^periods);
earnings = zeros(1, periods+1);

% Loop over all possible shock and lottery win scenarios
for shockSituation = 1:2^periods
    shockSequence = shockSituations(shockSituation, :);

    for lotteryWinSituation = 1:2^periods
        lotteryWinSequence = lotteryWinSituations(lotteryWinSituation, :);

        % Simulate optimal behavior for this scenario
        asset = 0;  % Start with zero assets
        assetIndex = 1;

        for j = 1:periods
            % Apply shock if it occurs this period
            if shockSequence(1,j) == 1
                asset = min(max(asset - shock, -maxAsset), maxAsset);
                assetIndex = getindex(asset, A);
            end

            % Determine optimal consumption choice
            consumptionChoiceIndex = consume(assetIndex, j);
            consumptionChoice = X(consumptionChoiceIndex);

            % Record utility from consumption
            earnings(1,j) = f(assetIndex, consumptionChoiceIndex);

            % Update assets after consumption and interest
            asset = max(min(round((asset - consumptionChoice) * interest) + income, maxAsset), -maxAsset);

            % Add prize if lottery won this period
            if lotteryWinSequence(1,j) == 1
                asset = min(max(asset + prize, -maxAsset), maxAsset);
            end

            % Record final period terminal value
            if j == periods
                assetIndex = getindex(asset, A);
                earnings(1,periods+1) = finalValue(assetIndex);
            end
        end

        % Store total earnings for this scenario
        situationEarnings(shockSituation, lotteryWinSituation) = sum(earnings);
    end
end

%--------------------------------------------------------------------------
% STEP 9: Match Each Participant's Shock/Win Sequence to Optimal Earnings
%--------------------------------------------------------------------------

% Calculate number of unique participants
numObservations = height(rawData) / periods;

% Initialize optimal earnings vector
optimalEarnings = zeros(height(rawData), 1);

for obs = 1:numObservations
    % Identify rows corresponding to this participant's 10 periods
    startIdx = (obs - 1) * periods + 1;
    endIdx = obs * periods;

    % Extract this participant's shock and lottery win sequences
    incurExpenseVector = rawData.incurexpense(startIdx:endIdx);
    winLotteryVector = rawData.win(startIdx:endIdx);

    % Find matching scenario in the pre-computed matrix
    [~, expenseMatchIdx] = ismember(incurExpenseVector', shockSituations, 'rows');
    [~, winMatchIdx] = ismember(winLotteryVector', lotteryWinSituations, 'rows');

    % Retrieve optimal earnings for this scenario
    earningsValue = situationEarnings(expenseMatchIdx, winMatchIdx);

    % Assign to all periods for this participant
    optimalEarnings(startIdx:endIdx) = earningsValue;
end

%--------------------------------------------------------------------------
% STEP 10: Append Results to Dataset
%--------------------------------------------------------------------------

rawData.optimal_consume = optimalConsume;
rawData.optimal_mpc = optimalMpc;
rawData.observed_mpc = observedMpc;
rawData.optimal_earnings = optimalEarnings;

% Remove temporary index variable
rawData.assetIndex = [];

% Return enhanced dataset
data = rawData;

end
