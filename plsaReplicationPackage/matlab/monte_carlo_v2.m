%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% MONTE CARLO SIMULATION FOR BASELINE (NO PLSA) SCENARIO
%
% Purpose:
%   Generates Monte Carlo simulations of optimal behavior in a baseline
%   scenario where agents have NO access to prize-linked savings accounts.
%   Creates predicted distributions and figures for comparison with
%   experimental treatments that include PLSA access.
%
% Author: Kaden Grace, University of Tennessee
% Email: grace@utk.edu
%
% Dependencies:
%   - CompEcon Toolbox by Paul L. Fackler and Mario J. Miranda
%     (included in ./compecon/ directory)
%
% Outputs:
%   - earningsDistribution.pdf: Distribution of optimal earnings
%   - predictedConsumptionAndAssets.pdf: Time path of consumption and assets
%   - predictedMpc.pdf: Time path of marginal propensity to consume
%
%   All outputs saved to: ../../figures/
%
% Runtime: Approximately 1-2 minutes for 10,000 simulations
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

clear all
close all
clc

% Start timer
tic;

fprintf('Starting Monte Carlo simulation (No PLSA baseline)...\n');

%--------------------------------------------------------------------------
% SECTION 1: ENVIRONMENT SETUP
%--------------------------------------------------------------------------

% Add CompEcon toolbox to MATLAB path
currentPath = fileparts(mfilename('fullpath'));
compeconPath = fullfile(currentPath, 'compecon');
addpath(genpath(compeconPath));

fprintf('CompEcon toolbox loaded from: %s\n\n', compeconPath);

%--------------------------------------------------------------------------
% SECTION 2: MODEL PARAMETERS
%--------------------------------------------------------------------------

% Economic environment parameters (matching experimental design)
max_asset   = 300;      % Maximum asset holdings (state space bound)
income      = 20;       % Fixed income per period
delta       = 1;        % Discount factor (no discounting)
interest    = 1.16;     % Gross interest rate (16% return)
R           = 0.01;     % CARA risk aversion parameter
periods     = 10;       % Number of periods in each game
pshock      = 0.1;      % Probability of financial shock (10%)
shock       = 60;       % Magnitude of financial shock
boost       = 3;        % Utility scaling parameter

% Simulation parameters
num_simulations = 10000;  % Number of Monte Carlo simulations

fprintf('Model Parameters:\n');
fprintf('  Periods: %d\n', periods);
fprintf('  Income per period: %d tokens\n', income);
fprintf('  Interest rate: %.1f%%\n', (interest-1)*100);
fprintf('  Shock probability: %.1f%%\n', pshock*100);
fprintf('  Shock magnitude: %d tokens\n', shock);
fprintf('  Number of simulations: %d\n\n', num_simulations);

%--------------------------------------------------------------------------
% SECTION 3: STATE AND ACTION SPACES
%--------------------------------------------------------------------------

% State space: Asset levels from -max_asset to +max_asset
A = (-max_asset:max_asset)';
n = length(A);

% Action space: Consumption levels from 0 to max_asset
X = (0:max_asset)';
m = length(X);

%--------------------------------------------------------------------------
% SECTION 4: TERMINAL VALUE FUNCTION
%--------------------------------------------------------------------------

% Terminal value represents utility at end of game when assets convert to cash
final_value = zeros(n, 1);

% Negative terminal value for debt (borrowing penalty)
for i = 1:max_asset
    final_value(i) = round(-boost * (1 - exp(-R * -A(i))), 2);
end

% Positive terminal value for positive assets
for i = max_asset:n
    final_value(i) = round(boost * (1 - exp(-R * A(i))), 2);
end

%--------------------------------------------------------------------------
% SECTION 5: CONSTRUCT REWARD MATRIX
%--------------------------------------------------------------------------

% Dimensions: [state, consumption]
% Elements: Instantaneous utility from consumption (CARA utility function)
f = zeros(n, m);

for i = 1:n      % Current asset state
    for k = 1:m  % Consumption choice
        % Constraint: Cannot consume more than current assets
        if X(k) > A(i) && X(k) > 0
            f(i,k) = -inf;

        % Constraint: Cannot consume while in debt
        elseif i <= max_asset && X(k) > 0
            f(i,k) = -inf;

        % Feasible action: Calculate CARA utility
        else
            f(i,k) = round(boost * (1 - exp(-R * X(k))), 2);
        end
    end
end

%--------------------------------------------------------------------------
% SECTION 6: CONSTRUCT STATE TRANSITION MATRICES (Periods 1-9)
%--------------------------------------------------------------------------

fprintf('Constructing state transition matrices...\n');

% Transition matrix maps: [consumption, current state] -> [next state]
% Two possible transitions: shock or no shock

% Preallocate sparse matrix components
row_indices = zeros(m*n*2, 1);  % Current state-action combinations
col_indices = zeros(m*n*2, 1);  % Next state
values = zeros(m*n*2, 1);       % Transition probabilities

idx = 1;

for k = 1:m      % Consumption choice
    for i = 1:n  % Current asset state

        %------------------------------------------------------------------
        % Transition 1: No Shock
        %------------------------------------------------------------------
        % Next period assets = (current assets - consumption) * interest + income
        asset_next = max(min(round((A(i) - X(k)) * interest) + income, max_asset), -max_asset);
        index_asset_next = getindex(asset_next, A);

        row_indices(idx) = (k-1)*n + i;
        col_indices(idx) = index_asset_next;
        values(idx) = 1 - pshock;

        idx = idx + 1;

        %------------------------------------------------------------------
        % Transition 2: Shock Occurs
        %------------------------------------------------------------------
        % Assets reduced by shock amount
        asset_next_shocked = min(max(asset_next - shock, -max_asset), max_asset);
        index_asset_next_shocked = getindex(asset_next_shocked, A);

        % Handle boundary case where shock doesn't change state
        if index_asset_next_shocked == index_asset_next
            row_indices(idx) = (k-1)*n + i;
            col_indices(idx) = index_asset_next_shocked;
            values(idx) = 1;
        else
            row_indices(idx) = (k-1)*n + i;
            col_indices(idx) = index_asset_next_shocked;
            values(idx) = pshock;
        end

        idx = idx + 1;
    end
end

% Create sparse transition matrix
P_sparse = sparse(row_indices, col_indices, values, m*n, n);

%--------------------------------------------------------------------------
% SECTION 7: CONSTRUCT FINAL PERIOD TRANSITION MATRIX (Period 10)
%--------------------------------------------------------------------------

% In final period, agent does not receive additional income
% Preallocate sparse matrix components
row_indices = zeros(m*n*2, 1);
col_indices = zeros(m*n*2, 1);
values = zeros(m*n*2, 1);

idx = 1;

for k = 1:m
    for i = 1:n
        % No income in final period
        asset_next = max(min((A(i) - X(k)), max_asset), -max_asset);
        index_asset_next = getindex(asset_next, A);

        row_indices(idx) = (k-1)*n + i;
        col_indices(idx) = index_asset_next;
        values(idx) = 1 - pshock;

        idx = idx + 1;

        % Shock in final period
        asset_next_shocked = min(max(asset_next - shock, -max_asset), max_asset);
        index_asset_next_shocked = getindex(asset_next_shocked, A);

        if index_asset_next_shocked == index_asset_next
            row_indices(idx) = (k-1)*n + i;
            col_indices(idx) = index_asset_next_shocked;
            values(idx) = 1;
        else
            row_indices(idx) = (k-1)*n + i;
            col_indices(idx) = index_asset_next_shocked;
            values(idx) = pshock;
        end

        idx = idx + 1;
    end
end

% Create sparse final period transition matrix
P_final_sparse = sparse(row_indices, col_indices, values, m*n, n);

%--------------------------------------------------------------------------
% SECTION 8: SOLVE DYNAMIC PROGRAMMING PROBLEM
%--------------------------------------------------------------------------

fprintf('Solving dynamic programming problem...\n');

% Pack model structure
model.reward = f;
model.transprob = P_sparse;
model.transprob_final = P_final_sparse;
model.discount = delta;
model.horizon = periods;
model.vterm = final_value;

% Solve using CompEcon's ddpsolve (backward induction)
[v, x, pstar] = ddpsolve(model);

fprintf('Optimization complete.\n\n');

%--------------------------------------------------------------------------
% SECTION 9: MONTE CARLO SIMULATIONS
%--------------------------------------------------------------------------

fprintf('Running %d Monte Carlo simulations...\n', num_simulations);

% Preallocate storage for simulation results
simulation_assets = zeros(num_simulations, periods+1);
simulation_consumption = zeros(num_simulations, periods+1);
simulation_earnings = zeros(num_simulations, 1);
simulation_mpc = zeros(num_simulations, periods+1);

% Run simulations in parallel for speed
parfor sim = 1:num_simulations
    % Simulate optimal path starting with one period's income
    asset_path_index = ddpsimul(pstar, getindex(income, A), periods);

    % Translate indices to levels
    asset_path_levels = A(asset_path_index);
    consumption_index = zeros(periods+1, 1);
    consumption_index(periods+1, 1) = getindex(asset_path_levels(periods+1), X);
    earnings = zeros(periods+1, 1);
    earnings(periods+1, 1) = final_value(asset_path_index(periods+1));

    % Extract optimal consumption choices for each period
    for p = 1:periods
        consumption_index(p) = x(asset_path_index(1,p), p);
        earnings(p) = f(asset_path_index(p), consumption_index(p));
    end

    consumption_levels = X(consumption_index);

    % Store simulation results
    simulation_assets(sim, :) = asset_path_levels';
    simulation_consumption(sim, :) = consumption_levels';
    simulation_earnings(sim, 1) = sum(earnings);
    simulation_mpc(sim, :) = (consumption_levels ./ max(asset_path_levels, eps))';
end

fprintf('Simulations complete.\n\n');

%--------------------------------------------------------------------------
% SECTION 10: CALCULATE SUMMARY STATISTICS
%--------------------------------------------------------------------------

% Calculate means across all simulations
mean_simulation_assets = mean(simulation_assets, 1);
mean_simulation_consumption = mean(simulation_consumption, 1);
mean_simulation_mpc = mean(simulation_mpc, 1);

fprintf('Summary Statistics:\n');
fprintf('  Mean final assets: %.2f tokens\n', mean_simulation_assets(end));
fprintf('  Mean total earnings: $%.2f\n', mean(simulation_earnings));
fprintf('  Std. dev. earnings: $%.2f\n\n', std(simulation_earnings));

%--------------------------------------------------------------------------
% SECTION 11: GENERATE FIGURES
%--------------------------------------------------------------------------

fprintf('Generating figures...\n');

% Create figures directory if it doesn't exist
figuresDir = fullfile(currentPath, '..', '..', 'figures');
if ~exist(figuresDir, 'dir')
    mkdir(figuresDir);
end

%--------------------------------------------------------------------------
% FIGURE 1: Earnings Distribution
%--------------------------------------------------------------------------

figure('Units', 'inches', 'Position', [0, 0, 5, 3.5], ...
       'PaperPositionMode', 'auto', 'Visible', 'off');

histogram(simulation_earnings, 30, 'Normalization', 'probability', ...
          'FaceColor', [0.2, 0.6, 0.4], 'EdgeColor', 'k');

% Set publication-quality font
set(gca, 'FontName', 'Times New Roman');
set(findall(gcf, '-property', 'FontName'), 'FontName', 'Times New Roman');

xlabel('Earnings ($)', 'FontSize', 10);
ylabel('Probability', 'FontSize', 10);
grid on;
box on;
set(gca, 'FontSize', 9);
set(gcf, 'Color', 'white');

% Tighten margins
ax = gca;
outerpos = ax.OuterPosition;
ti = ax.TightInset;
left = outerpos(1) + ti(1);
bottom = outerpos(2) + ti(2);
ax_width = outerpos(3) - ti(1) - ti(3);
ax_height = outerpos(4) - ti(2) - ti(4);
ax.Position = [left bottom ax_width ax_height];

% Save as PDF
set(gcf, 'PaperUnits', 'inches');
set(gcf, 'PaperSize', [5 3.5]);
print('-dpdf', fullfile(figuresDir, 'earningsDistribution.pdf'), '-bestfit');

fprintf('  Saved: earningsDistribution.pdf\n');

%--------------------------------------------------------------------------
% FIGURE 2: Predicted Consumption and Assets Over Time
%--------------------------------------------------------------------------

max_y_value = 1.2 * max(mean_simulation_assets);

figure('Units', 'inches', 'Position', [0, 0, 5, 3.5], ...
       'PaperPositionMode', 'auto', 'Visible', 'off');

plot(1:numel(mean_simulation_consumption), mean_simulation_consumption, ...
     '-o', 'Color', 'blue', 'DisplayName', 'Consumption', ...
     'LineWidth', 1.2, 'MarkerSize', 5);
hold on;
plot(1:numel(mean_simulation_assets), mean_simulation_assets, ...
     '-o', 'Color', 'black', 'DisplayName', 'Assets', ...
     'LineWidth', 1.2, 'MarkerSize', 5);
hold off;

% Set publication-quality font
set(gca, 'FontName', 'Times New Roman');
set(findall(gcf, '-property', 'FontName'), 'FontName', 'Times New Roman');

xlabel('Period', 'FontSize', 10);
ylabel('Tokens', 'FontSize', 10);
xlim([1 (periods+1)]);

% Create custom x-tick labels with "End" for final period
xticks(1:(periods+1));
xticklabels_array = cellfun(@num2str, num2cell(1:periods), 'UniformOutput', false);
xticklabels_array{end+1} = 'End';
xticklabels(xticklabels_array);

ylim([0 max_y_value]);
legend('show', 'Location', 'northwest', 'FontSize', 9);
grid on;
box on;
set(gca, 'FontSize', 9);
set(gcf, 'Color', 'white');

% Tighten margins
ax = gca;
outerpos = ax.OuterPosition;
ti = ax.TightInset;
left = outerpos(1) + ti(1);
bottom = outerpos(2) + ti(2);
ax_width = outerpos(3) - ti(1) - ti(3);
ax_height = outerpos(4) - ti(2) - ti(4);
ax.Position = [left bottom ax_width ax_height];

% Save as PDF
set(gcf, 'PaperUnits', 'inches');
set(gcf, 'PaperSize', [5 3.5]);
print('-dpdf', fullfile(figuresDir, 'predictedConsumptionAndAssets.pdf'), '-bestfit');

fprintf('  Saved: predictedConsumptionAndAssets.pdf\n');

%--------------------------------------------------------------------------
% FIGURE 3: Predicted Marginal Propensity to Consume (MPC)
%--------------------------------------------------------------------------

figure('Units', 'inches', 'Position', [0, 0, 5, 3.5], ...
       'PaperPositionMode', 'auto', 'Visible', 'off');

plot(1:numel(mean_simulation_mpc), mean_simulation_mpc, ...
     '-o', 'Color', 'blue', 'DisplayName', 'Mean MPC', ...
     'LineWidth', 1.2, 'MarkerSize', 5);

% Set publication-quality font
set(gca, 'FontName', 'Times New Roman');
set(findall(gcf, '-property', 'FontName'), 'FontName', 'Times New Roman');

xlabel('Period', 'FontSize', 10);
ylabel('Predicted MPC', 'FontSize', 10);
xlim([1 (periods+1)]);

% Create custom x-tick labels with "End" for final period
xticks(1:(periods+1));
xticklabels_array = cellfun(@num2str, num2cell(1:periods), 'UniformOutput', false);
xticklabels_array{end+1} = 'End';
xticklabels(xticklabels_array);

ylim([0 1]);
grid on;
box on;
set(gca, 'FontSize', 9);
set(gcf, 'Color', 'white');

% Tighten margins
ax = gca;
outerpos = ax.OuterPosition;
ti = ax.TightInset;
left = outerpos(1) + ti(1);
bottom = outerpos(2) + ti(2);
ax_width = outerpos(3) - ti(1) - ti(3);
ax_height = outerpos(4) - ti(2) - ti(4);
ax.Position = [left bottom ax_width ax_height];

% Save as PDF
set(gcf, 'PaperUnits', 'inches');
set(gcf, 'PaperSize', [5 3.5]);
print('-dpdf', fullfile(figuresDir, 'predictedMpc.pdf'), '-bestfit');

fprintf('  Saved: predictedMpc.pdf\n\n');

%--------------------------------------------------------------------------
% SECTION 12: COMPLETION SUMMARY
%--------------------------------------------------------------------------

elapsedTime = toc;
fprintf('Monte Carlo simulation complete!\n');
fprintf('Total execution time: %.2f seconds (%.2f minutes)\n', ...
        elapsedTime, elapsedTime/60);
fprintf('All figures saved to: %s\n', figuresDir);
