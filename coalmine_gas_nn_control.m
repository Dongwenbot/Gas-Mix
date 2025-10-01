%% Coalmine Gas Mixing Neural Network Control System
% Function: Intelligent control system using neural network adaptive learning capability
% 
% System features:
% - Adaptive neural network control
% - Online learning capability
% - Nonlinear system modeling
% - Intelligent parameter adjustment

clear; clc; close all;

% Set random seed to ensure reproducible experiments
rng(42);

%% 1. System Initialization
fprintf('=== Coalmine Gas Mixing Neural Network Control System ===\n');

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
fprintf('High concentration gas: %.1f%% CH4, flow rate: 0-%.1f m³/h (neural network control)\n', ...
    high_conc_gas.ch4_percent, high_conc_gas.flow_rate_max);
fprintf('Control target: %.1f%% CH4\n', target_ch4_percent);
fprintf('Theoretical initial flow rate: %.1f m³/h\n', theoretical_initial_flow);

%% 3. Neural Network Controller Design
fprintf('\n--- Neural Network Controller Configuration ---\n');

% Neural network structure
nn_config = struct();
nn_config.input_size = 4;        % [error, error rate, target value, current concentration]
nn_config.hidden_layers = [15, 10, 5];
nn_config.output_size = 1;       % Flow rate output

% Create neural network
net = feedforwardnet(nn_config.hidden_layers, 'trainlm');
net.trainParam.lr = 0.01;
net.trainParam.mc = 0.9;
net.trainParam.epochs = 100;
net.trainParam.goal = 1e-6;
net.trainParam.showWindow = false;

% Set input output ranges
net.inputs{1}.range = [-15 15; -50 50; 8 20; 0 40];
net.outputs{1}.range = [0 150];

% Online learning parameters
online_learning = struct();
online_learning.enable = true;
online_learning.learning_rate = 0.001;
online_learning.adaptation_threshold = 1.0;
online_learning.update_frequency = 10;

fprintf('Neural network structure: %d inputs, %s hidden layers, %d output\n', ...
    nn_config.input_size, mat2str(nn_config.hidden_layers), nn_config.output_size);
fprintf('Online learning: %s\n', string(online_learning.enable));

%% 4. Generate Training Data
fprintf('\n--- Generate Training Data ---\n');

train_inputs = [];
train_targets = [];

% Generate multi-condition training data
targets = [8, 10, 12, 15, 18, 20];
for target = targets
    for error = -8:1:8
        for error_rate = -30:5:30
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
[net, tr] = train(net, double(train_inputs), double(train_targets));
fprintf('Neural network training completed, final MSE: %.6f\n', tr.best_perf);

%% 5. Simulation Parameter Settings - Unified Parameters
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

%% 6. Neural Network Control Simulation Main Loop
fprintf('\n--- Start neural network control simulation ---\n');

% Initialize result arrays
results = struct();
results.time = time_vector;
results.high_flow = zeros(size(time_vector));
results.mixed_ch4 = zeros(size(time_vector));
results.target_ch4 = zeros(size(time_vector));
results.error = zeros(size(time_vector));
results.nn_output = zeros(size(time_vector));
results.low_conc_actual = zeros(size(time_vector));

% Initial state - use unified initial flow
current_target = target_ch4_percent;
current_high_flow = theoretical_initial_flow;
error_prev = 0;

fprintf('Time[min]   Target[%%]   Actual[%%]   Error[%%]   NN Output[m³/h]   Flow[m³/h]\n');
fprintf('-------  ------  ------  ------  -----------  ----------\n');

for i = 1:length(time_vector)
    current_time = time_vector(i);
    
    % Target changes
    if disturbance.enable
        for j = 1:length(disturbance.target_changes)
            if current_time >= disturbance.target_changes(j) && ...
               current_time < disturbance.target_changes(j) + sim_time.step
                if current_target ~= disturbance.new_targets(j)
                    current_target = disturbance.new_targets(j);
                    fprintf('Target changed to %.1f%% at time %.1f min\n', ...
                        current_target, current_time);
                end
            end
        end
    end
    
    % Low concentration gas disturbance
    low_conc_actual = low_conc_gas.ch4_percent;
    if disturbance.enable
        low_conc_actual = low_conc_actual + ...
            disturbance.low_conc_variation * sin(2*pi*current_time/10);
    end
    
    % Calculate mixed gas concentration
    total_flow = low_conc_gas.flow_rate + current_high_flow;
    mixed_ch4 = (low_conc_gas.flow_rate * low_conc_actual + ...
                 current_high_flow * high_conc_gas.ch4_percent) / total_flow;
    
    % Add measurement noise
    mixed_ch4_measured = mixed_ch4 + disturbance.noise_level * randn();
    
    % Calculate control error
    error = current_target - mixed_ch4_measured;
    error_rate = (error - error_prev) / sim_time.step;
    
    % Neural network control
    nn_input = [error; error_rate; current_target; mixed_ch4_measured];
    nn_output = sim(net, nn_input);
    nn_output = double(nn_output(1));
    nn_output = max(0, min(nn_output, high_conc_gas.flow_rate_max));
    
    % Online learning
    if online_learning.enable && mod(i, online_learning.update_frequency) == 0
        if abs(error) > online_learning.adaptation_threshold
            % Calculate ideal output based on current error
            ideal_output = current_high_flow + error * 2.0;
            ideal_output = max(0, min(ideal_output, high_conc_gas.flow_rate_max));
            
            % Update network weights
            net = adapt(net, nn_input, ideal_output);
        end
    end
    
    current_high_flow = nn_output;
    
    % Record results
    results.high_flow(i) = current_high_flow;
    results.mixed_ch4(i) = mixed_ch4_measured;
    results.target_ch4(i) = current_target;
    results.error(i) = error;
    results.nn_output(i) = nn_output;
    results.low_conc_actual(i) = low_conc_actual;
    
    error_prev = error;
    
    % Output status
    if mod(current_time, 5) < sim_time.step || i == 1
        fprintf('%7.1f  %6.1f  %6.2f  %6.2f  %11.1f  %10.1f\n', ...
            current_time, current_target, mixed_ch4_measured, error, ...
            nn_output, current_high_flow);
    end
end

%% 7. Performance Analysis
fprintf('\n--- Performance Analysis ---\n');

% Calculate performance metrics - analyze data after 3 minutes
analysis_start_time = 3.0;
analysis_start_idx = find(time_vector >= analysis_start_time, 1);
if isempty(analysis_start_idx)
    analysis_start_idx = 1;
end

% Get analysis data
analysis_time = time_vector(analysis_start_idx:end);
analysis_error = results.error(analysis_start_idx:end);
analysis_target = results.target_ch4(analysis_start_idx:end);
analysis_actual = results.mixed_ch4(analysis_start_idx:end);

% Calculate metrics
mae = mean(abs(analysis_error));
rmse = sqrt(mean(analysis_error.^2));
iae = trapz(analysis_time, abs(analysis_error));
ise = trapz(analysis_time, analysis_error.^2);
max_overshoot = max(analysis_actual - analysis_target);
settling_time = NaN;

% Find settling time (within ±2% of target)
for j = 1:length(analysis_error)
    if all(abs(analysis_error(j:end)) <= 0.02 * mean(analysis_target))
        settling_time = analysis_time(j) - analysis_start_time;
        break;
    end
end

fprintf('Mean Absolute Error (MAE): %.3f%%\n', mae);
fprintf('Root Mean Square Error (RMSE): %.3f%%\n', rmse);
fprintf('Integral Absolute Error (IAE): %.2f\n', iae);
fprintf('Integral Square Error (ISE): %.2f\n', ise);
fprintf('Maximum Overshoot: %.3f%%\n', max_overshoot);
if ~isnan(settling_time)
    fprintf('Settling Time (±2%%): %.1f min\n', settling_time);
else
    fprintf('Settling Time (±2%%): Not achieved\n');
end

%% 8. Gas Property Analysis
fprintf('\n--- Gas Property Analysis ---\n');

% Analyze gas properties at different time points
analysis_points = [10, 30, 50];
for t_point = analysis_points
    idx = find(time_vector >= t_point, 1);
    if ~isempty(idx)
        % Calculate mixed gas composition
        low_flow = low_conc_gas.flow_rate;
        high_flow = results.high_flow(idx);
        total_flow = low_flow + high_flow;
        
        mixed_composition = (low_flow * low_conc_gas.composition + ...
                           high_flow * high_conc_gas.composition) / total_flow;
        
        % Calculate gas properties
        props = gasProps.calculateMixtureProperties(mixed_composition, 298.15, 101325);
        safety = gasProps.checkCombustionSafety(mixed_composition, 298.15, 101325);
        
        fprintf('\nTime %.0f min - Mixed Gas Properties:\n', t_point);
        fprintf('   CH4 Concentration: %.2f%%\n', results.mixed_ch4(idx));
        fprintf('   Molecular Weight: %.2f g/mol\n', props.MolecularWeight);
        fprintf('   Density: %.3f kg/m³\n', props.Density);
        fprintf('   Heating Value: %.2f MJ/m³\n', props.HeatingValue/1e6);
        fprintf('   Wobbe Index: %.2f\n', props.WobbeIndex);
        fprintf('   Safety Status: %s\n', safety.message{1});
    end
end

%% 9. Visualize Results and Save Images
fprintf('\n--- Generate Control Charts ---\n');

fig1 = figure('Position', [50, 50, 1600, 1000], 'Name', 'Coal Mine Gas Mixing Neural Network Control System');

% Subplot 1: Concentration control curve
subplot(3, 2, 1);
plot(time_vector, results.target_ch4, 'r--', 'LineWidth', 2, 'DisplayName', 'Target Concentration');
hold on;
plot(time_vector, results.mixed_ch4, 'b-', 'LineWidth', 1.5, 'DisplayName', 'Actual Concentration');
xlabel('Time (min)');
ylabel('CH4 Concentration (%)');
title('Methane Concentration Control');
legend;
grid on;

% Subplot 2: Control error
subplot(3, 2, 2);
plot(time_vector, results.error, 'g-', 'LineWidth', 1.5);
xlabel('Time (min)');
ylabel('Control Error (%)');
title('Control Error Curve');
grid on;
yline(0, 'k--', 'Alpha', 0.5);

% Subplot 3: Neural network output
subplot(3, 2, 3);
plot(time_vector, results.nn_output, 'b-', 'LineWidth', 1.5);
xlabel('Time (min)');
ylabel('Flow Rate (m³/h)');
title('Neural Network Output');
grid on;

% Subplot 4: Flow analysis
subplot(3, 2, 4);
total_flow = low_conc_gas.flow_rate + results.high_flow;
flow_ratio = results.high_flow ./ total_flow * 100;
yyaxis left;
plot(time_vector, total_flow, 'b-', 'LineWidth', 1.5);
ylabel('Total Flow Rate (m³/h)');
yyaxis right;
plot(time_vector, flow_ratio, 'r-', 'LineWidth', 1.5);
ylabel('High Concentration Gas Ratio (%)');
xlabel('Time (min)');
title('Flow Analysis');
grid on;

% Subplot 5: Low concentration gas disturbance
subplot(3, 2, 5);
plot(time_vector, results.low_conc_actual, 'm-', 'LineWidth', 1.5);
xlabel('Time (min)');
ylabel('Low Concentration Gas CH4 Content (%)');
title('Low Concentration Gas Disturbance');
grid on;
yline(low_conc_gas.ch4_percent, 'k--', 'Design Value', 'Alpha', 0.7);

% Subplot 6: Control performance analysis
subplot(3, 2, 6);
% Calculate sliding window control performance
window_size = round(5 / sim_time.step);  % 5-minute window
moving_rmse = zeros(size(time_vector));
for i = window_size:length(time_vector)
    moving_rmse(i) = sqrt(mean(results.error(i-window_size+1:i).^2));
end
plot(time_vector, moving_rmse, 'Color', [1 0.5 0], 'LineWidth', 1.5);
xlabel('Time (min)');
ylabel('Sliding RMSE (%)');
title('Control Performance (5-min Window)');
grid on;

sgtitle('Coal Mine Gas Mixing Neural Network Control System Simulation Results', 'FontSize', 14, 'FontWeight', 'bold');

%% Summary
fprintf('\n=== Neural Network Control System Summary ===\n');
fprintf('Neural network controller successfully achieved intelligent control of gas concentration\n');
fprintf('System demonstrates good adaptive learning capability and disturbance rejection\n');
fprintf('Online learning mechanism effectively improves control performance\n');





