%% Coalmine Gas Mixing Neuro-Fuzzy Control System
% Function: Intelligent control system combining neural network adaptive capability and fuzzy control robustness
% 
% System features:
% - Combination of neural network and fuzzy control
% - Adaptive weight adjustment
% - Multi-level intelligent control
% - Optimized control performance

clear; clc; close all;

% Set random seed to ensure reproducible experiments
rng(42);

%% 1. System Initialization
fprintf('=== Coalmine Gas Mixing Neuro-Fuzzy Control System ===\n');

% Initialize gas property calculation system
speciesNames = ["Methane", "Nitrogen", "Oxygen", "CO2", "CO", "Water"];
diffusionCoeff = [22, 20, 18, 16, 18, 25];
tempRange = 273.15:5:373.15;
gasProps = SimpleMixtureProperties(speciesNames, diffusionCoeff, tempRange);

%% 2. System Parameter Settings - Unified Parameters
fprintf('\n--- System Parameter Configuration ---\n');

% Gas composition definition [CH4, N2, O2, CO2, CO, H2O]
% Low concentration gas
low_conc_gas.ch4_percent = 5.0;
low_conc_gas.composition = [0.05, 0.88, 0.03, 0.02, 0.01, 0.01];
low_conc_gas.flow_rate = 100;    % Fixed flow rate [m³/h]

% High concentration gas
high_conc_gas.ch4_percent = 35.0;
high_conc_gas.composition = [0.35, 0.60, 0.02, 0.02, 0.005, 0.005];
high_conc_gas.flow_rate_max = 150;
high_conc_gas.flow_rate_min = 0;

% Control target
target_ch4_percent = 12.0;

% Calculate theoretical initial flow rate (unified calculation method)
theoretical_initial_flow = (target_ch4_percent - low_conc_gas.ch4_percent) * low_conc_gas.flow_rate / (high_conc_gas.ch4_percent - target_ch4_percent);
theoretical_initial_flow = max(0, min(theoretical_initial_flow, high_conc_gas.flow_rate_max));

fprintf('Low concentration gas: %.1f%% CH4, flow rate: %.1f m³/h (fixed)\n', ...
    low_conc_gas.ch4_percent, low_conc_gas.flow_rate);
fprintf('High concentration gas: %.1f%% CH4, flow rate: 0-%.1f m³/h (neuro-fuzzy control)\n', ...
    high_conc_gas.ch4_percent, high_conc_gas.flow_rate_max);
fprintf('Control target: %.1f%% CH4\n', target_ch4_percent);
fprintf('Theoretical initial flow rate: %.1f m³/h\n', theoretical_initial_flow);

%% 3. Neural Network Controller Design
fprintf('\n--- Neural Network Controller Configuration ---\n');

% Neural network structure
nn_config = struct();
nn_config.input_size = 4;        % [error, error rate, target value, current concentration]
nn_config.hidden_layers = [12, 8];
nn_config.output_size = 1;       % Flow rate output

% Create neural network
net = feedforwardnet(nn_config.hidden_layers, 'trainlm');
net.trainParam.lr = 0.01;
net.trainParam.mc = 0.9;
net.trainParam.epochs = 50;
net.trainParam.goal = 1e-5;
net.trainParam.showWindow = false;

% Set input output ranges
net.inputs{1}.range = [-15 15; -50 50; 8 20; 0 40];
net.outputs{1}.range = [0 150];

%% 4. Fuzzy Controller Design
fprintf('\n--- Fuzzy Controller Configuration ---\n');

% Create fuzzy inference system
fis = mamfis('Name', 'NeuroFuzzyController');

% Input 1: Error
fis = addInput(fis, [-15 15], 'Name', 'Error');
fis = addMF(fis, 'Error', 'gaussmf', [3 -10], 'Name', 'NL');
fis = addMF(fis, 'Error', 'gaussmf', [2 -5], 'Name', 'NM');
fis = addMF(fis, 'Error', 'gaussmf', [1.5 0], 'Name', 'ZE');
fis = addMF(fis, 'Error', 'gaussmf', [2 5], 'Name', 'PM');
fis = addMF(fis, 'Error', 'gaussmf', [3 10], 'Name', 'PL');

% Input 2: Error rate
fis = addInput(fis, [-50 50], 'Name', 'ErrorRate');
fis = addMF(fis, 'ErrorRate', 'gaussmf', [10 -30], 'Name', 'NL');
fis = addMF(fis, 'ErrorRate', 'gaussmf', [5 -10], 'Name', 'NM');
fis = addMF(fis, 'ErrorRate', 'gaussmf', [3 0], 'Name', 'ZE');
fis = addMF(fis, 'ErrorRate', 'gaussmf', [5 10], 'Name', 'PM');
fis = addMF(fis, 'ErrorRate', 'gaussmf', [10 30], 'Name', 'PL');

% Output: Flow rate change
fis = addOutput(fis, [-50 50], 'Name', 'FlowChange');
fis = addMF(fis, 'FlowChange', 'gaussmf', [10 -30], 'Name', 'NL');
fis = addMF(fis, 'FlowChange', 'gaussmf', [5 -15], 'Name', 'NM');
fis = addMF(fis, 'FlowChange', 'gaussmf', [3 0], 'Name', 'ZE');
fis = addMF(fis, 'FlowChange', 'gaussmf', [5 15], 'Name', 'PM');
fis = addMF(fis, 'FlowChange', 'gaussmf', [10 30], 'Name', 'PL');

% Simplified fuzzy rules
rule_list = [
    1 1 1 1 1; 1 2 1 1 1; 1 3 2 1 1; 1 4 2 1 1; 1 5 3 1 1;
    2 1 1 1 1; 2 2 2 1 1; 2 3 2 1 1; 2 4 3 1 1; 2 5 3 1 1;
    3 1 2 1 1; 3 2 2 1 1; 3 3 3 1 1; 3 4 4 1 1; 3 5 4 1 1;
    4 1 3 1 1; 4 2 3 1 1; 4 3 4 1 1; 4 4 4 1 1; 4 5 5 1 1;
    5 1 3 1 1; 5 2 4 1 1; 5 3 4 1 1; 5 4 5 1 1; 5 5 5 1 1;
];
fis = addRule(fis, rule_list);

%% 5. Hybrid control strategy design
fprintf('\n--- Hybrid control strategy configuration ---\n');

% Weight adjustment parameters
weight_config = struct();
weight_config.adaptive = true;          % Enable adaptive weight
weight_config.nn_weight_init = 0.6;     % Neural network initial weight
weight_config.fuzzy_weight_init = 0.4;  % Fuzzy control initial weight
weight_config.adaptation_rate = 0.05;   % Weight adaptation rate

% Performance evaluation window
weight_config.eval_window = 20;         % Evaluation window size
weight_config.nn_performance = [];      % Neural network performance history
weight_config.fuzzy_performance = [];   % Fuzzy control performance history

% Control switch threshold
weight_config.error_threshold = 2.0;    % Error threshold
weight_config.stability_threshold = 0.5; % Stability threshold

fprintf('Hybrid control strategy: Neural network + fuzzy control\n');
fprintf('Initial weight: NN=%.1f, Fuzzy=%.1f\n', ...
    weight_config.nn_weight_init, weight_config.fuzzy_weight_init);

%% 6. Generate neural network training data
fprintf('\n--- Generate training data ---\n');

train_inputs = [];
train_targets = [];

% Generate multi-condition training data
targets = [10, 12, 15, 18];
for target = targets
    for error = -5:1:5
        for error_rate = -20:5:20
            current_conc = target + error;
            
            % Based on physical model calculate ideal flow
            if target > low_conc_gas.ch4_percent && target < high_conc_gas.ch4_percent
                ideal_flow = low_conc_gas.flow_rate * (target - low_conc_gas.ch4_percent) / ...
                           (high_conc_gas.ch4_percent - target);
            else
                ideal_flow = 0;
            end
            ideal_flow = max(0, min(ideal_flow, high_conc_gas.flow_rate_max));
            
            % Build input vector
            input_vector = [error; error_rate; target; current_conc];
            train_inputs = [train_inputs, input_vector];
            train_targets = [train_targets, ideal_flow];
        end
    end
end

% Train neural network
fprintf('Start training neural network, samples: %d\n', length(train_targets));
[net, ~] = train(net, double(train_inputs), double(train_targets));
fprintf('Neural network training completed\n');

%% 7. Simulation parameter settings - unified parameters
sim_time.total = 60;
sim_time.step = 0.1;
time_vector = 0:sim_time.step:sim_time.total;

% Disturbance setting - unified disturbance
disturbance.enable = true;
disturbance.low_conc_variation = 0.01;  % Low concentration gas concentration change rate ±1%
disturbance.target_changes = [20, 40];
disturbance.new_targets = [15, 10];

% Measurement noise - unified noise
disturbance.noise_level = 0.1;

%% 8. Hybrid control simulation main loop
fprintf('\n--- Start hybrid control simulation ---\n');

% Initialize result array
results = struct();
results.time = time_vector;
results.high_flow = zeros(size(time_vector));
results.mixed_ch4 = zeros(size(time_vector));
results.target_ch4 = zeros(size(time_vector));
results.error = zeros(size(time_vector));
results.nn_output = zeros(size(time_vector));
results.fuzzy_output = zeros(size(time_vector));
results.nn_weight = zeros(size(time_vector));
results.fuzzy_weight = zeros(size(time_vector));
results.combined_output = zeros(size(time_vector));

% Initial state - use the unified initial flow
current_target = target_ch4_percent;
current_high_flow = theoretical_initial_flow;  % Use the theory computed initial flow
error_prev = 0;
nn_weight = weight_config.nn_weight_init;
fuzzy_weight = weight_config.fuzzy_weight_init;

fprintf('Time[min]   Target[%%]   Actual[%%]   Error[%%]  NN Weight   Fuzzy Weight   Flow[m³/h]\n');
fprintf('-------  ------  ------  ------  ------  -------  ----------\n');

for i = 1:length(time_vector)
    current_time = time_vector(i);
    
    % Target changes
    if disturbance.enable
        for j = 1:length(disturbance.target_changes)
            if current_time >= disturbance.target_changes(j) && ...
               current_time < disturbance.target_changes(j) + sim_time.step
                if current_target ~= disturbance.new_targets(j)
                    current_target = disturbance.new_targets(j);
                    fprintf('Time %.1f minutes: Target concentration changed to %.1f%%\n', ...
                        current_time, current_target);
                end
            end
        end
    end
    
    % Low concentration gas concentration disturbance
    low_conc_actual = low_conc_gas.ch4_percent;
    if disturbance.enable && i > 1
        noise = disturbance.low_conc_variation * (rand() - 0.5) * 2;
        low_conc_actual = low_conc_gas.ch4_percent + noise;
        low_conc_actual = max(0, min(low_conc_actual, 20));
    end
    
    % Compute current concentration
    total_flow = low_conc_gas.flow_rate + current_high_flow;
    if total_flow > 0
        mixed_ch4 = (low_conc_gas.flow_rate * low_conc_actual + ...
                     current_high_flow * high_conc_gas.ch4_percent) / total_flow;
    else
        mixed_ch4 = low_conc_gas.ch4_percent;
    end
    
    % Add measurement noise
    mixed_ch4_measured = mixed_ch4 + disturbance.noise_level * (rand() - 0.5) * 2;
    
    % Compute error and error rate
    error = current_target - mixed_ch4_measured;
    if i == 1
        error_rate = 0;
    else
        error_rate = (error - error_prev) / sim_time.step;
        error_rate = max(-50, min(50, error_rate));
    end
    
    % Neural network control output
    nn_input = [error; error_rate; current_target; mixed_ch4_measured];
    nn_output = sim(net, nn_input);
    nn_output = double(nn_output(1));
    
    % Fuzzy control output
    fuzzy_inputs = [error, error_rate];
    fuzzy_change = evalfis(fis, fuzzy_inputs);
    fuzzy_output = current_high_flow + fuzzy_change;
    fuzzy_output = max(0, min(fuzzy_output, high_conc_gas.flow_rate_max));
    
    % Adaptive weight adjustment
    if weight_config.adaptive && i > weight_config.eval_window
        % Compute recent performance
        recent_errors = abs(results.error(i-weight_config.eval_window+1:i));
        current_performance = mean(recent_errors);
        
        % Estimate the individual performance of controllers
        nn_error_estimate = abs(current_target - ...
            ((low_conc_gas.flow_rate * low_conc_gas.ch4_percent + ...
              nn_output * high_conc_gas.ch4_percent) / ...
             (low_conc_gas.flow_rate + nn_output)));
        
        fuzzy_error_estimate = abs(current_target - ...
            ((low_conc_gas.flow_rate * low_conc_gas.ch4_percent + ...
              fuzzy_output * high_conc_gas.ch4_percent) / ...
             (low_conc_gas.flow_rate + fuzzy_output)));
        
        % Weight adjustment
        if nn_error_estimate < fuzzy_error_estimate
            nn_weight = min(0.9, nn_weight + weight_config.adaptation_rate);
        else
            nn_weight = max(0.1, nn_weight - weight_config.adaptation_rate);
        end
        fuzzy_weight = 1 - nn_weight;
    end
    
    % Hybrid control output
    combined_output = nn_weight * nn_output + fuzzy_weight * fuzzy_output;
    combined_output = max(0, min(combined_output, high_conc_gas.flow_rate_max));
    
    current_high_flow = combined_output;
    
    % Record result
    results.high_flow(i) = current_high_flow;
    results.mixed_ch4(i) = mixed_ch4_measured;
    results.target_ch4(i) = current_target;
    results.error(i) = error;
    results.nn_output(i) = nn_output;
    results.fuzzy_output(i) = fuzzy_output;
    results.nn_weight(i) = nn_weight;
    results.fuzzy_weight(i) = fuzzy_weight;
    results.combined_output(i) = combined_output;
    
    error_prev = error;
    
    % Output status
    if mod(current_time, 5) < sim_time.step || i == 1
        fprintf('%7.1f  %6.1f  %6.2f  %6.2f  %6.2f  %7.2f  %10.1f\n', ...
            current_time, current_target, mixed_ch4_measured, error, ...
            nn_weight, fuzzy_weight, current_high_flow);
    end
end

%% 9. Performance analysis
fprintf('\n--- Performance analysis ---\n');

% Compute performance metrics - only compute3 minutes after data
% Find3 minutes after data start index
analysis_start_time = 3.0;  % 3 minutes after analysis starts
analysis_start_idx = find(time_vector >= analysis_start_time, 1);
if isempty(analysis_start_idx)
    analysis_start_idx = 1;  % If simulation time is not enough3 minutes, start from the beginning
end

% Get3 minutes after time vector and data
analysis_time = time_vector(analysis_start_idx:end);
analysis_error = results.error(analysis_start_idx:end);
analysis_mixed_ch4 = results.mixed_ch4(analysis_start_idx:end);
analysis_high_flow = results.high_flow(analysis_start_idx:end);
analysis_target_ch4 = results.target_ch4(analysis_start_idx:end);

fprintf('Performance metrics calculation time range: %.1f - %.1f 分钟\n', analysis_start_time, time_vector(end));

% Steady state error - based on data 3 minutes after the last 20%
steady_state_start = round(0.8 * length(analysis_error));
if steady_state_start < 1
    steady_state_start = 1;
end
steady_state_error = mean(abs(analysis_error(steady_state_start:end)));

% Overshoot calculation - only consider target changes after 3 minutes
target_changes_idx = [];
for j = 1:length(disturbance.target_changes)
    if disturbance.target_changes(j) >= analysis_start_time
        idx = find(analysis_time >= disturbance.target_changes(j), 1);
        if ~isempty(idx)
            target_changes_idx(end+1) = idx;
        end
    end
end

overshoot = 0;
if ~isempty(target_changes_idx)
    for j = 1:length(target_changes_idx)
        start_idx = target_changes_idx(j);
        if j < length(target_changes_idx)
            end_idx = target_changes_idx(j+1) - 1;
        else
            end_idx = length(analysis_mixed_ch4);
        end
        
        target_val = analysis_target_ch4(start_idx);
        segment_max = max(analysis_mixed_ch4(start_idx:end_idx));
        segment_overshoot = max(0, segment_max - target_val);
        overshoot = max(overshoot, segment_overshoot);
    end
end

% Integral error index - only compute3 minutes after data
IAE = trapz(analysis_time, abs(analysis_error));
RMSE = sqrt(mean(analysis_error.^2));
control_smoothness = std(diff(analysis_high_flow));

fprintf('Steady State Error: %.3f%%\n', steady_state_error);
fprintf('Maximum Overshoot: %.3f%%\n', overshoot);
fprintf('Integral Absolute Error (IAE): %.2f\n', IAE);
fprintf('Root Mean Square Error (RMSE): %.3f%%\n', RMSE);
fprintf('Control Smoothness: %.2f\n', control_smoothness);
fprintf('Final Weights: NN=%.2f, Fuzzy=%.2f\n', nn_weight, fuzzy_weight);

%% 10. Visualize result and save image
fprintf('\n--- Generate control chart ---\n');

fig1 = figure('Position', [100, 100, 1400, 1000], 'Name', 'Neural Network-Fuzzy Hybrid Control System');

% Concentration control
subplot(3, 2, 1);
plot(time_vector, results.target_ch4, 'r--', 'LineWidth', 2);
hold on;
plot(time_vector, results.mixed_ch4, 'b-', 'LineWidth', 1.5);
xlabel('Time (min)');
ylabel('CH4 Concentration (%)');
title('Concentration Control Effect');
legend('Target Concentration', 'Actual Concentration');
grid on;

% Control error
subplot(3, 2, 2);
plot(time_vector, results.error, 'g-', 'LineWidth', 1.5);
xlabel('Time (min)');
ylabel('Error (%)');
title('Control Error');
grid on;

% Flow output
subplot(3, 2, 3);
plot(time_vector, results.high_flow, 'b-', 'LineWidth', 1.5);
xlabel('Time (min)');
ylabel('Flow Rate (m³/h)');
title('High Concentration Gas Flow');
grid on;

% Controller weight
subplot(3, 2, 4);
plot(time_vector, results.nn_weight, 'r-', 'LineWidth', 1.5);
hold on;
plot(time_vector, results.fuzzy_weight, 'b-', 'LineWidth', 1.5);
xlabel('Time (min)');
ylabel('Weight');
title('Controller Weight Changes');
legend('Neural Network Weight', 'Fuzzy Control Weight');
grid on;

% Controller output comparison
subplot(3, 2, 5);
plot(time_vector, results.nn_output, 'r:', 'LineWidth', 1);
hold on;
plot(time_vector, results.fuzzy_output, 'b:', 'LineWidth', 1);
plot(time_vector, results.combined_output, 'k-', 'LineWidth', 2);
xlabel('Time (min)');
ylabel('Flow Rate (m³/h)');
title('Controller Output Comparison');
legend('Neural Network Output', 'Fuzzy Control Output', 'Hybrid Output');
grid on;

% Performance evaluation
subplot(3, 2, 6);
error_abs = abs(results.error);
plot(time_vector, error_abs, 'g-', 'LineWidth', 1);
hold on;
plot(time_vector, movmean(error_abs, 50), 'r-', 'LineWidth', 2);
xlabel('Time (min)');
ylabel('Absolute Error (%)');
title('Control Accuracy Assessment');
legend('Instantaneous Error', 'Moving Average Error');
grid on;

sgtitle('Neural Network-Fuzzy Hybrid Control System Simulation Results', 'FontSize', 14, 'FontWeight', 'bold');

% % Save main result chart
% saveas(fig1, fullfile(results_folder, 'NeuroFuzzy_Control_Results.png'));
% saveas(fig1, fullfile(results_folder, 'NeuroFuzzy_Control_Results.fig'));


%% 11. 3D Visualization Analysis
fig2 = figure('Position', [150, 150, 1200, 800], 'Name', 'Neural Network-Fuzzy Hybrid Control 3D Analysis');

% Weight change 3D chart
subplot(2, 2, 1);
scatter3(time_vector, results.nn_weight, results.fuzzy_weight, 20, results.error, 'filled');
xlabel('Time (min)');
ylabel('Neural Network Weight');
zlabel('Fuzzy Control Weight');
title('Weight Change Trajectory');
colorbar;

% Error-weight relationship
subplot(2, 2, 2);
scatter3(results.error, results.nn_weight, results.mixed_ch4, 20, time_vector, 'filled');
xlabel('Control Error (%)');
ylabel('Neural Network Weight');
zlabel('CH4 Concentration (%)');
title('Error-Weight-Concentration Relationship');
colorbar;

% Controller output comparison
subplot(2, 2, 3);
plot3(time_vector, results.nn_output, results.fuzzy_output, 'b-', 'LineWidth', 1.5);
hold on;
scatter3(time_vector, results.nn_output, results.fuzzy_output, 15, results.combined_output, 'filled');
xlabel('Time (min)');
ylabel('Neural Network Output (m³/h)');
zlabel('Fuzzy Control Output (m³/h)');
title('Controller Output Trajectory');
colorbar;

% Performance radar chart
subplot(2, 2, 4);
metrics = {'Steady State Error', 'Overshoot', 'IAE', 'RMSE', 'Smoothness', 'Adaptation Speed'};
values = [steady_state_error/2, overshoot/5, IAE/200, RMSE/3, control_smoothness/10, weight_config.adaptation_rate/0.05];
values = min(values, 1);

angles = linspace(0, 2*pi, length(metrics)+1);
values_plot = [values, values(1)];

polarplot(angles, values_plot, 'bo-', 'LineWidth', 2, 'MarkerSize', 8, 'MarkerFaceColor', 'blue');
hold on;
polarplot(angles, ones(size(angles)), 'r--');
thetaticks(angles(1:end-1)*180/pi);
thetaticklabels(metrics);
title('Hybrid Control Performance Radar Chart');

% Save 3D analysis chart
% saveas(fig2, fullfile(results_folder, 'NeuroFuzzy_Control_3D_Analysis.png'));
% saveas(fig2, fullfile(results_folder, 'NeuroFuzzy_Control_3D_Analysis.fig'));


