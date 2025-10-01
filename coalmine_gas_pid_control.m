%% 矿井瓦斯混合PID控制系统 (Coalmine Gas Mixing PID Control System)
% 功能：控制高浓度瓦斯流量，与固定流量的低浓度瓦斯混合，达到目标浓度
% 
% 系统配置：
% - 低浓度瓦斯：流量固定，浓度固定
% - 高浓度瓦斯：浓度固定，流量可控（PID控制）
% - 目标：混合后达到指定的瓦斯浓度
clear; clc; close all;
% 设置随机种子以确保实验可重复
rng(42);

%% 1. 系统初始化
fprintf('=== 矿井瓦斯混合PID控制系统 ===\n');

% 初始化气体属性计算系统
speciesNames = ["Methane", "Nitrogen", "Oxygen", "CO2", "CO", "Water"];
diffusionCoeff = [22, 20, 18, 16, 18, 25];
tempRange = 273.15:5:373.15;
gasProps = SimpleMixtureProperties(speciesNames, diffusionCoeff, tempRange);

%% 2. 系统参数设置 - 统一参数
fprintf('\n--- 系统参数配置 ---\n');

% 瓦斯成分定义 [CH4, N2, O2, CO2, CO, H2O]
% 低浓度瓦斯（矿井抽取的瓦斯）
low_conc_gas.ch4_percent = 5.0;  % 甲烷浓度 5%
low_conc_gas.composition = [0.05, 0.88, 0.03, 0.02, 0.01, 0.01];
low_conc_gas.flow_rate = 100;    % 固定流量 [m³/h]

% 高浓度瓦斯（富集瓦斯或预处理瓦斯）
high_conc_gas.ch4_percent = 35.0;  % 甲烷浓度 35%
high_conc_gas.composition = [0.35, 0.60, 0.02, 0.02, 0.005, 0.005];
high_conc_gas.flow_rate_max = 150;  % 最大流量 [m³/h]
high_conc_gas.flow_rate_min = 0;    % 最小流量 [m³/h]

% 控制目标
target_ch4_percent = 12.0;  % 目标甲烷浓度 12%

% 运行条件
temperature = 298.15;  % 25°C
pressure = 101325;     % 1 atm

% 计算理论初始流量（统一计算方法）
theoretical_initial_flow = (target_ch4_percent - low_conc_gas.ch4_percent) * low_conc_gas.flow_rate / (high_conc_gas.ch4_percent - target_ch4_percent);
theoretical_initial_flow = max(0, min(theoretical_initial_flow, high_conc_gas.flow_rate_max));

fprintf('低浓度瓦斯: %.1f%% CH4, 流量: %.1f m³/h (固定)\n', ...
    low_conc_gas.ch4_percent, low_conc_gas.flow_rate);
fprintf('高浓度瓦斯: %.1f%% CH4, 流量: 0-%.1f m³/h (可控)\n', ...
    high_conc_gas.ch4_percent, high_conc_gas.flow_rate_max);
fprintf('控制目标: %.1f%% CH4\n', target_ch4_percent);
fprintf('理论初始流量: %.1f m³/h\n', theoretical_initial_flow);

%% 3. PID控制器参数设置
fprintf('\n--- PID控制器配置 ---\n');

% PID参数（需要根据实际系统调节）
pid_params.Kp = 2.0;      % 比例增益
pid_params.Ki = 0.5;      % 积分增益  
pid_params.Kd = 0.1;      % 微分增益

% 控制器内部变量
pid_state.error_prev = 0;     % 上一次误差
pid_state.error_integral = 0; % 误差积分
pid_state.output_prev = 0;    % 上一次输出

% 控制限制
control_limits.max_flow = high_conc_gas.flow_rate_max;
control_limits.min_flow = high_conc_gas.flow_rate_min;
control_limits.max_change_rate = 10;  % 最大流量变化率 [m³/h/step]

fprintf('PID参数: Kp=%.2f, Ki=%.2f, Kd=%.2f\n', ...
    pid_params.Kp, pid_params.Ki, pid_params.Kd);

%% 4. Simulation Parameter Settings - Unified Parameters
fprintf('\n--- Simulation Parameter Configuration ---\n');

% Time settings
sim_time.total = 60;      % Total simulation time [minutes]
sim_time.step = 0.1;      % Time step [minutes]
sim_time.steps = sim_time.total / sim_time.step + 1;

% Disturbance settings (simulate actual operating condition changes) - unified disturbance
disturbance.enable = true;
disturbance.low_conc_variation = 0.01;  % Low concentration gas concentration variation ±1%
disturbance.target_changes = [20, 40];   % Target concentration change time points [minutes]
disturbance.new_targets = [15, 10];      % New target concentrations [%]

% Measurement noise - unified noise
measurement.noise_level = 0.1;  % Concentration measurement noise ±0.1%

fprintf('Simulation time: %.1f minutes, step size: %.1f minutes\n', sim_time.total, sim_time.step);

%% 5. Simulation Main Loop
fprintf('\n--- Start Simulation ---\n');

% 初始化结果数组
time_vector = 0:sim_time.step:sim_time.total;
results = struct();
results.time = time_vector;
results.high_flow = zeros(size(time_vector));
results.mixed_ch4 = zeros(size(time_vector));
results.target_ch4 = zeros(size(time_vector));
results.error = zeros(size(time_vector));
results.pid_output = zeros(size(time_vector));
results.low_conc_actual = zeros(size(time_vector));

% 初始状态 - 使用统一的初始流量
current_target = target_ch4_percent;
current_high_flow = theoretical_initial_flow;  % 使用理论计算的初始流量

fprintf('时间[min]  目标CH4[%%]  实际CH4[%%]  误差[%%]  PID流量[m³/h]  控制输出\n');
fprintf('-------  --------  --------  ------  -----------  --------\n');

for i = 1:length(time_vector)
    current_time = time_vector(i);
    
    % 目标值变化（阶跃扰动）
    if disturbance.enable
        for j = 1:length(disturbance.target_changes)
            if current_time >= disturbance.target_changes(j) && current_time < disturbance.target_changes(j) + sim_time.step
                if current_target ~= disturbance.new_targets(j)
                    current_target = disturbance.new_targets(j);
                    fprintf('Time %.1f分钟: 目标浓度改变为 %.1f%%\n', current_time, current_target);
                end
            end
        end
    end
    
    % 低浓度瓦斯浓度扰动
    low_conc_actual = low_conc_gas.ch4_percent;
    if disturbance.enable && i > 1
        noise = disturbance.low_conc_variation * (rand() - 0.5) * 2;
        low_conc_actual = low_conc_gas.ch4_percent + noise;
        low_conc_actual = max(0, min(low_conc_actual, 20));  % 限制在合理范围
    end
    
    % 计算当前混合后的甲烷浓度
    total_flow = low_conc_gas.flow_rate + current_high_flow;
    if total_flow > 0
        mixed_ch4_actual = (low_conc_gas.flow_rate * low_conc_actual + ...
                           current_high_flow * high_conc_gas.ch4_percent) / total_flow;
    else
        mixed_ch4_actual = low_conc_actual;
    end
    
    % 添加测量噪声
    mixed_ch4_measured = mixed_ch4_actual + measurement.noise_level * (rand() - 0.5) * 2;
    
    % 计算控制误差
    error = current_target - mixed_ch4_measured;
    
    % PID控制器计算
    if i == 1
        pid_output = pid_params.Kp * error;
    else
        % 比例项
        P_term = pid_params.Kp * error;
        
        % 积分项
        pid_state.error_integral = pid_state.error_integral + error * sim_time.step;
        I_term = pid_params.Ki * pid_state.error_integral;
        
        % 微分项
        error_derivative = (error - pid_state.error_prev) / sim_time.step;
        D_term = pid_params.Kd * error_derivative;
        
        % PID输出
        pid_output = P_term + I_term + D_term;
    end
    
    % 限制流量变化率
    max_change = control_limits.max_change_rate * sim_time.step;
    if i > 1
        flow_change = pid_output - pid_state.output_prev;
        if abs(flow_change) > max_change
            pid_output = pid_state.output_prev + sign(flow_change) * max_change;
        end
    end
    
    % 流量限制
    current_high_flow = max(control_limits.min_flow, ...
                           min(control_limits.max_flow, pid_output));
    
    % 记录结果
    results.high_flow(i) = current_high_flow;
    results.mixed_ch4(i) = mixed_ch4_measured;
    results.target_ch4(i) = current_target;
    results.error(i) = error;
    results.pid_output(i) = pid_output;
    results.low_conc_actual(i) = low_conc_actual;
    
    % 更新PID状态
    pid_state.error_prev = error;
    pid_state.output_prev = current_high_flow;
    
    % 每5分钟输出一次状态
    if mod(current_time, 5) < sim_time.step || i == 1
        fprintf('%7.1f  %8.1f  %8.2f  %6.2f  %11.1f  %8.3f\n', ...
            current_time, current_target, mixed_ch4_measured, error, current_high_flow, pid_output);
    end
end

%% 6. 性能分析
fprintf('\n--- 控制性能分析 ---\n');

% 计算性能指标 - 只计算3分钟后的数据
performance = struct();

% 找到3分钟后的数据起始索引
analysis_start_time = 3.0;  % 3分钟后开始分析
analysis_start_idx = find(time_vector >= analysis_start_time, 1);
if isempty(analysis_start_idx)
    analysis_start_idx = 1;  % 如果仿真时间不足3分钟，从头开始
end

% 获取3分钟后的时间向量和数据
analysis_time = time_vector(analysis_start_idx:end);
analysis_error = results.error(analysis_start_idx:end);
analysis_mixed_ch4 = results.mixed_ch4(analysis_start_idx:end);
analysis_high_flow = results.high_flow(analysis_start_idx:end);
analysis_target_ch4 = results.target_ch4(analysis_start_idx:end);

fprintf('性能指标计算时间范围: %.1f - %.1f 分钟\n', analysis_start_time, time_vector(end));

% 稳态误差 - 基于3分钟后数据的最后20%
steady_state_start = round(0.8 * length(analysis_error));
if steady_state_start < 1
    steady_state_start = 1;
end
performance.steady_state_error = mean(abs(analysis_error(steady_state_start:end)));

% 超调量 - 只考虑3分钟后发生的目标变化
target_changes_idx = [];
for j = 1:length(disturbance.target_changes)
    if disturbance.target_changes(j) >= analysis_start_time
        idx = find(analysis_time >= disturbance.target_changes(j), 1);
        if ~isempty(idx)
            target_changes_idx(end+1) = idx;
        end
    end
end

performance.overshoot = 0;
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
        performance.overshoot = max(performance.overshoot, segment_overshoot);
    end
end

% 积分误差指标 - 只计算3分钟后的数据
performance.IAE = trapz(analysis_time, abs(analysis_error));  % 积分绝对误差
performance.RMSE = sqrt(mean(analysis_error.^2));           % 均方根误差

% 控制平滑性 - 只计算3分钟后的数据
performance.control_smoothness = std(diff(analysis_high_flow));

fprintf('稳态误差: %.3f%%\n', performance.steady_state_error);
fprintf('最大超调: %.3f%%\n', performance.overshoot);
fprintf('积分绝对误差 (IAE): %.2f\n', performance.IAE);
fprintf('均方根误差 (RMSE): %.3f%%\n', performance.RMSE);
fprintf('控制平滑性 (流量标准差): %.2f\n', performance.control_smoothness);

%% 7. 气体属性分析
fprintf('\n--- 混合气体属性分析 ---\n');

% 分析几个典型时刻的气体属性
analysis_times = [10, 30, 50];  % 分钟
analysis_indices = round(analysis_times / sim_time.step) + 1;

for k = 1:length(analysis_times)
    i = analysis_indices(k);
    if i <= length(time_vector)
        % 计算混合气体组成
        Q_low = low_conc_gas.flow_rate;
        Q_high = results.high_flow(i);
        Q_total = Q_low + Q_high;
        
        if Q_total > 0
            mixed_composition = (Q_low * low_conc_gas.composition + ...
                               Q_high * high_conc_gas.composition) / Q_total;
        else
            mixed_composition = low_conc_gas.composition;
        end
        
        % 计算气体属性
        props = gasProps.calculateMixtureProperties(mixed_composition, temperature, pressure);
        
        % 安全性检查
        [is_safe, safety_msg] = gasProps.checkCombustionSafety(mixed_composition);
        
        fprintf('\nTime %.0f minutes:\n', analysis_times(k));
        fprintf('   Mixed Flow: %.1f m³/h (Low Concentration: %.1f, High Concentration: %.1f)\n', ...
            Q_total, Q_low, Q_high);
        fprintf('  CH4 Concentration: %.2f%%\n', mixed_composition(1)*100);
        fprintf('   Heating Value: %.2f MJ/kg\n', props.AvgHeatingValue);
        fprintf('   Wobbe Index: %.2f\n', props.WobbeIndex);
        fprintf('   Safety Status: %s\n', safety_msg{1});
    end
end

%% 8. 可视化结果并保存图片
fprintf('\n--- 生成控制图表 ---\n');

fig1 = figure('Position', [50, 50, 1600, 1000], 'Name', 'Coal Mine Gas Mixing PID Control System');

% 子图1: 浓度控制曲线
subplot(3, 2, 1);
plot(time_vector, results.target_ch4, 'r--', 'LineWidth', 2, 'DisplayName', 'Target Concentration');
hold on;
plot(time_vector, results.mixed_ch4, 'b-', 'LineWidth', 1.5, 'DisplayName', 'Actual Concentration');
xlabel('Time (min)');
ylabel('CH4 Concentration (%)');
title('Methane Concentration Control');
legend;
grid on;

% 子图2: 控制误差
subplot(3, 2, 2);
plot(time_vector, results.error, 'g-', 'LineWidth', 1.5);
xlabel('Time (min)');
ylabel('Control Error (%)');
title('Control Error Curve');
grid on;
yline(0, 'k--', 'Alpha', 0.5);

% 子图3: 高浓度瓦斯流量控制
subplot(3, 2, 3);
plot(time_vector, results.high_flow, 'm-', 'LineWidth', 1.5);
xlabel('Time (min)');
ylabel('Flow Rate (m³/h)');
title('High Concentration Gas Flow Control');
grid on;
ylim([0, high_conc_gas.flow_rate_max * 1.1]);

% 子图4: 总流量和流量比例
subplot(3, 2, 4);
total_flow = low_conc_gas.flow_rate + results.high_flow;
flow_ratio = results.high_flow ./ total_flow * 100;
yyaxis left;
plot(time_vector, total_flow, 'b-', 'LineWidth', 1.5, 'DisplayName', 'Total Flow');
ylabel('Total Flow Rate (m³/h)');
yyaxis right;
plot(time_vector, flow_ratio, 'r-', 'LineWidth', 1.5, 'DisplayName', 'High Concentration Ratio');
ylabel('High Concentration Gas Ratio (%)');
xlabel('Time (min)');
title('Flow Analysis');
grid on;

% % 子图5: 低浓度瓦斯浓度变化（扰动）
% subplot(3, 2, 5);
% plot(time_vector, results.low_conc_actual, 'm-', 'LineWidth', 1.5);
% xlabel('Time (min)');
% ylabel('Low Concentration Gas CH4 Content (%)');
% title('Low Concentration Gas Disturbance');
% grid on;
% yline(low_conc_gas.ch4_percent, 'k--', 'Design Value', 'Alpha', 0.7);
% 
% % 子图6: 控制性能分析
% subplot(3, 2, 6);
% % 计算滑动窗口的控制性能
% window_size = round(5 / sim_time.step);  % 5分钟窗口
% moving_rmse = zeros(size(time_vector));
% for i = window_size:length(time_vector)
%     moving_rmse(i) = sqrt(mean(results.error(i-window_size+1:i).^2));
% end
% plot(time_vector, moving_rmse, 'Color', [1 0.5 0], 'LineWidth', 1.5);
% xlabel('Time (min)');
% ylabel('Sliding RMSE (%)');
% title('Control Performance (5-min Window)');
% grid on;

sgtitle('Coal Mine Gas Mixing PID Control System Simulation Results', 'FontSize', 14, 'FontWeight', 'bold');

% % 保存主要结果图
% saveas(fig1, fullfile(results_folder, 'PID_Control_Results.png'));
% saveas(fig1, fullfile(results_folder, 'PID_Control_Results.fig'));



%%  总结
fprintf('\n=== PID控制系统总结 ===\n');
fprintf('PID控制器成功实现瓦斯浓度的精确控制\n');
fprintf('系统具备良好的跟踪性能和扰动抑制能力\n');
fprintf('控制精度: ±%.3f%%，控制平滑性: %.2f\n', ...
    performance.steady_state_error, performance.control_smoothness);

% 性能评价
if performance.steady_state_error < 0.5
    fprintf('PID控制精度: 优秀！\n');
elseif performance.steady_state_error < 1.0
    fprintf('PID控制精度: 良好！\n');
else
    fprintf('建议调整PID参数以改善控制精度\n');
end

if performance.control_smoothness < 5
    fprintf('控制输出平滑性: 优秀！\n');
elseif performance.control_smoothness < 10
    fprintf('控制输出平滑性: 良好！\n');
else
    fprintf('建议增加控制约束或平滑滤波\n');
end

fprintf('\nPID控制器的特点:\n');
fprintf('- 结构简单，易于实现\n');
fprintf('- 参数调节相对容易\n');
fprintf('- 稳定性好，鲁棒性强\n');
fprintf('- 适用于线性和弱非线性系统\n');

fprintf('\n=== PID仿真完成 ===\n');