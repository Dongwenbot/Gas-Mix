classdef SimpleMixtureProperties < handle
    %SIMPLEMIXIUREPROPERTIES Simplified gas mixture properties class
    % This class provides basic gas mixing functionality, including:
    % - Thermodynamic properties of multiple gases
    % - Average property calculations for gas mixtures
    % - Temperature and pressure dependent property calculations
    % - Specifically optimized for low-concentration coalmine gas power generation applications
    
    properties (Access = public)
        SpeciesNames        % Gas species names
        NumSpecies          % Number of gas species
        MolecularWeight     % Molecular weight [g/mol]
        StandardDensity     % Standard density [kg/m³]
        SpecificHeat        % Specific heat [J/(kg·K)]
        DiffusionCoeff      % Diffusion coefficient [mm²/s]
        TemperatureRange    % Temperature range [K]
        HeatingValue        % Lower heating value [MJ/kg] - Important parameter for coalmine gas power generation
        FlammabilityLimits  % Flammability limits [vol%] - [lower limit, upper limit]
    end
    
    methods
        function obj = SimpleMixtureProperties(speciesNames, diffusionCoeff, tempRange)
            %Constructor
            % Input:
            %   speciesNames - String array, gas names
            %   diffusionCoeff - Diffusion coefficient vector [mm²/s]
            %   tempRange - Temperature range vector [K]
            
            obj.SpeciesNames = speciesNames;
            obj.NumSpecies = length(speciesNames);
            obj.DiffusionCoeff = diffusionCoeff;
            obj.TemperatureRange = tempRange;
            
            % Set default gas properties (can be adjusted according to actual gases)
            obj.initializeProperties();
        end
        
        function initializeProperties(obj)
            %Initialize basic properties of various gases
            
            % Default property values (specifically for coalmine gas power generation applications)
            props_data = containers.Map();
            
            % Methane - Main component of coalmine gas
            props_data('Methane') = struct('MW', 16.04, 'rho', 0.668, 'cp', 2220, 'HV', 50.0, 'FL', [5.0, 15.0]);
            props_data('CH4') = props_data('Methane');
            props_data('methane') = props_data('Methane');
            
            % Nitrogen - Main component of air
            props_data('Nitrogen') = struct('MW', 28.014, 'rho', 1.165, 'cp', 1040, 'HV', 0.0, 'FL', [0.0, 0.0]);
            props_data('nitrogen') = props_data('Nitrogen');
            props_data('N2') = props_data('Nitrogen');
            
            % Oxygen - Combustion supporting gas
            props_data('Oxygen') = struct('MW', 31.998, 'rho', 1.331, 'cp', 918, 'HV', 0.0, 'FL', [0.0, 0.0]);
            props_data('oxygen') = props_data('Oxygen');
            props_data('O2') = props_data('Oxygen');
            
            % Carbon Dioxide - Combustion product
            props_data('CO2') = struct('MW', 44.01, 'rho', 1.842, 'cp', 844, 'HV', 0.0, 'FL', [0.0, 0.0]);
            props_data('CarbonDioxide') = props_data('CO2');
            props_data('carbondioxide') = props_data('CO2');
            
            % Carbon Monoxide - Incomplete combustion product, toxic
            props_data('CO') = struct('MW', 28.01, 'rho', 1.165, 'cp', 1040, 'HV', 10.1, 'FL', [12.5, 74.0]);
            props_data('CarbonMonoxide') = props_data('CO');
            props_data('carbonmonoxide') = props_data('CO');
            
            % Water Vapor - Combustion product
            props_data('Water') = struct('MW', 18.015, 'rho', 0.804, 'cp', 1996, 'HV', 0.0, 'FL', [0.0, 0.0]);
            props_data('water') = props_data('Water');
            props_data('H2O') = props_data('Water');
            
            % Hydrogen - Possible blending gas
            props_data('Hydrogen') = struct('MW', 2.016, 'rho', 0.0838, 'cp', 14304, 'HV', 120.0, 'FL', [4.0, 75.0]);
            props_data('hydrogen') = props_data('Hydrogen');
            props_data('H2') = props_data('Hydrogen');
            
            % Ethane - Natural gas component
            props_data('Ethane') = struct('MW', 30.07, 'rho', 1.264, 'cp', 1766, 'HV', 47.8, 'FL', [3.0, 12.4]);
            props_data('ethane') = props_data('Ethane');
            props_data('C2H6') = props_data('Ethane');
            
            % Propane - Natural gas component
            props_data('Propane') = struct('MW', 44.10, 'rho', 1.882, 'cp', 1679, 'HV', 46.4, 'FL', [2.1, 9.5]);
            props_data('propane') = props_data('Propane');
            props_data('C3H8') = props_data('Propane');
            
            % Hydrogen Sulfide - Harmful component in coalmine gas
            props_data('H2S') = struct('MW', 34.08, 'rho', 1.423, 'cp', 1003, 'HV', 15.2, 'FL', [4.3, 45.5]);
            props_data('HydrogenSulfide') = props_data('H2S');
            props_data('hydrogensulfide') = props_data('H2S');
            
            % Assign properties to current species
            obj.MolecularWeight = zeros(1, obj.NumSpecies);
            obj.StandardDensity = zeros(1, obj.NumSpecies);
            obj.SpecificHeat = zeros(1, obj.NumSpecies);
            obj.HeatingValue = zeros(1, obj.NumSpecies);
            obj.FlammabilityLimits = zeros(obj.NumSpecies, 2);
            
            for i = 1:obj.NumSpecies
                species = obj.SpeciesNames(i);
                if props_data.isKey(species)
                    data = props_data(species);
                    obj.MolecularWeight(i) = data.MW;
                    obj.StandardDensity(i) = data.rho;
                    obj.SpecificHeat(i) = data.cp;
                    obj.HeatingValue(i) = data.HV;
                    obj.FlammabilityLimits(i, :) = data.FL;
                else
                    warning('Unknown gas type: %s, using default values', species);
                    obj.MolecularWeight(i) = 29.0;  % Approximate value for air
                    obj.StandardDensity(i) = 1.2;
                    obj.SpecificHeat(i) = 1000;
                    obj.HeatingValue(i) = 0.0;
                    obj.FlammabilityLimits(i, :) = [0.0, 0.0];
                end
            end
        end
        
        function props = calculateMixtureProperties(obj, moleFractions, temperature, pressure)
            %Calculate mixture gas properties
            % Input:
            %   moleFractions - Mole fraction vector
            %   temperature - Temperature [K] (optional, default 298.15K)
            %   pressure - Pressure [Pa] (optional, default 101325Pa)
            % Output:
            %   props - Structure containing mixture properties
            
            if nargin < 3
                temperature = 298.15;  % Standard temperature
            end
            if nargin < 4
                pressure = 101325;     % Standard pressure
            end
            
            % Check mole fractions
            if abs(sum(moleFractions) - 1) > 1e-6
                warning('Sum of mole fractions is not equal to 1, normalizing');
                moleFractions = moleFractions / sum(moleFractions);
            end
            
            % Calculate average molecular weight
            avgMW = sum(moleFractions .* obj.MolecularWeight);
            
            % Calculate mixture density (considering temperature and pressure effects)
            % Using ideal gas equation of state: PV = nRT
            R = 8.314;  % Gas constant [J/(mol·K)]
            avgDensity_std = sum(moleFractions .* obj.StandardDensity);
            % Correction from standard conditions to actual conditions
            avgDensity = avgDensity_std * (pressure/101325) * (298.15/temperature);
            
            % Calculate mixture specific heat
            avgCp = sum(moleFractions .* obj.SpecificHeat);
            
            % Calculate mixture viscosity (simplified version of Wilke mixing rule)
            avgViscosity = obj.estimateViscosity(moleFractions, temperature);
            
            % Calculate mixture thermal conductivity
            avgThermalCond = obj.estimateThermalConductivity(moleFractions, temperature);
            
            % Calculate mixture heating value (important parameter for coalmine gas power generation)
            avgHeatingValue = sum(moleFractions .* obj.HeatingValue);
            
            % Calculate Wobbe Index - gas interchangeability indicator
            wobbeIndex = avgHeatingValue / sqrt(avgMW / 28.97);  % Relative to air specific gravity
            
            % Calculate theoretical air requirement [m³air/m³fuel gas]
            theoreticalAirReq = obj.calculateTheoreticalAir(moleFractions);
            
            % Calculate adiabatic flame temperature (simplified estimation)
            adiabaticFlameTemp = obj.estimateFlameTemperature(moleFractions, temperature);
            
            % Assemble results
            props = struct();
            props.MoleFractions = moleFractions;
            props.Temperature = temperature;
            props.Pressure = pressure;
            props.AvgMolecularWeight = avgMW;
            props.AvgDensity = avgDensity;
            props.AvgSpecificHeat = avgCp;
            props.AvgViscosity = avgViscosity;
            props.AvgThermalConductivity = avgThermalCond;
            props.AvgHeatingValue = avgHeatingValue;
            props.WobbeIndex = wobbeIndex;
            props.TheoreticalAirReq = theoreticalAirReq;
            props.AdiabaticFlameTemp = adiabaticFlameTemp;
            props.SpeciesNames = obj.SpeciesNames;
        end
        
        function airReq = calculateTheoreticalAir(obj, moleFractions)
            %Calculate theoretical air requirement
            % Based on stoichiometric combustion reactions
            
            airReq = 0;
            for i = 1:obj.NumSpecies
                species = obj.SpeciesNames(i);
                moleFrac = moleFractions(i);
                
                % Simplified combustion reaction calculations
                if strcmpi(species, 'Methane') || strcmpi(species, 'CH4')
                    % CH4 + 2O2 -> CO2 + 2H2O
                    airReq = airReq + moleFrac * 2 / 0.21;  % Considering 21% O2 content in air
                elseif strcmpi(species, 'CO')
                    % CO + 0.5O2 -> CO2
                    airReq = airReq + moleFrac * 0.5 / 0.21;
                elseif strcmpi(species, 'Hydrogen') || strcmpi(species, 'H2')
                    % H2 + 0.5O2 -> H2O
                    airReq = airReq + moleFrac * 0.5 / 0.21;
                elseif strcmpi(species, 'Ethane') || strcmpi(species, 'C2H6')
                    % C2H6 + 3.5O2 -> 2CO2 + 3H2O
                    airReq = airReq + moleFrac * 3.5 / 0.21;
                elseif strcmpi(species, 'Propane') || strcmpi(species, 'C3H8')
                    % C3H8 + 5O2 -> 3CO2 + 4H2O
                    airReq = airReq + moleFrac * 5 / 0.21;
                end
            end
        end
        
        function flameTemp = estimateFlameTemperature(obj, moleFractions, initialTemp)
            %Estimate adiabatic flame temperature
            % Simplified calculation based on heating value and specific heat
            
            % Calculate released heat
            totalHeat = sum(moleFractions .* obj.HeatingValue) * 1e6;  % Convert to J/kg
            
            % Estimate average specific heat of combustion products
            avgCp = sum(moleFractions .* obj.SpecificHeat);
            
            % Simplified adiabatic flame temperature estimation
            % ΔT = Q / (m * Cp)
            if avgCp > 0 && totalHeat > 0
                tempRise = totalHeat / avgCp;
                flameTemp = initialTemp + tempRise;
            else
                flameTemp = initialTemp;
            end
            
            % Limit to reasonable range
            flameTemp = min(flameTemp, 3000);  % Maximum 3000K
        end
        
        function visc = estimateViscosity(obj, moleFractions, temperature)
            %Estimate mixture gas viscosity [Pa·s]
            % Using simplified temperature relationship
            
            % Standard viscosity values (298K) [μPa·s] - For coalmine gas power generation related gases
            visc_std = zeros(1, obj.NumSpecies);
            
            for i = 1:obj.NumSpecies
                species = obj.SpeciesNames(i);
                if strcmpi(species, 'Methane') || strcmpi(species, 'CH4')
                    visc_std(i) = 11.1;
                elseif strcmpi(species, 'Nitrogen') || strcmpi(species, 'N2')
                    visc_std(i) = 17.8;
                elseif strcmpi(species, 'Oxygen') || strcmpi(species, 'O2')
                    visc_std(i) = 20.8;
                elseif strcmpi(species, 'CO2')
                    visc_std(i) = 14.9;
                elseif strcmpi(species, 'CO')
                    visc_std(i) = 17.8;
                elseif strcmpi(species, 'Water') || strcmpi(species, 'H2O')
                    visc_std(i) = 9.1;
                elseif strcmpi(species, 'Hydrogen') || strcmpi(species, 'H2')
                    visc_std(i) = 8.9;
                else
                    visc_std(i) = 18.0;  % Default value
                end
            end
            
            % Temperature correction (simplified version of Sutherland formula)
            temp_factor = (temperature/298.15)^0.7;
            visc_corrected = visc_std * temp_factor;
            
            % Mixing rule (linear mixing)
            visc = sum(moleFractions .* visc_corrected) * 1e-6;  % Convert to Pa·s
        end
        
        function k_thermal = estimateThermalConductivity(obj, moleFractions, temperature)
            %Estimate mixture gas thermal conductivity [W/(m·K)]
            
            % Standard thermal conductivity values (298K) [mW/(m·K)] - Coalmine gas power generation related gases
            k_std = zeros(1, obj.NumSpecies);
            
            for i = 1:obj.NumSpecies
                species = obj.SpeciesNames(i);
                if strcmpi(species, 'Methane') || strcmpi(species, 'CH4')
                    k_std(i) = 33.1;
                elseif strcmpi(species, 'Nitrogen') || strcmpi(species, 'N2')
                    k_std(i) = 25.9;
                elseif strcmpi(species, 'Oxygen') || strcmpi(species, 'O2')
                    k_std(i) = 26.2;
                elseif strcmpi(species, 'CO2')
                    k_std(i) = 16.8;
                elseif strcmpi(species, 'CO')
                    k_std(i) = 24.8;
                elseif strcmpi(species, 'Water') || strcmpi(species, 'H2O')
                    k_std(i) = 18.1;
                elseif strcmpi(species, 'Hydrogen') || strcmpi(species, 'H2')
                    k_std(i) = 185.0;
                else
                    k_std(i) = 26.0;  % Default value
                end
            end
            
            % Temperature correction
            temp_factor = (temperature/298.15)^0.8;
            k_corrected = k_std * temp_factor;
            
            % Mixing rule
            k_thermal = sum(moleFractions .* k_corrected) * 1e-3;  % Convert to W/(m·K)
        end
        
        function [isSafe, safetyMsg] = checkCombustionSafety(obj, moleFractions)
            %Check combustion safety
            % Check if the gas mixture is within flammability limits
            
            isSafe = true;
            safetyMsg = {};
            
            for i = 1:obj.NumSpecies
                if obj.FlammabilityLimits(i, 1) > 0  % Gases with flammability limits
                    vol_percent = moleFractions(i) * 100;
                    lower_limit = obj.FlammabilityLimits(i, 1);
                    upper_limit = obj.FlammabilityLimits(i, 2);
                    
                    if vol_percent >= lower_limit && vol_percent <= upper_limit
                        isSafe = false;
                        safetyMsg{end+1} = sprintf('%s concentration %.2f%% is within flammability limits [%.1f%%-%.1f%%]', ...
                            obj.SpeciesNames(i), vol_percent, lower_limit, upper_limit);
                    end
                end
            end
            
            if isSafe
                safetyMsg{1} = 'Gas mixture concentration is within safe range';
            end
        end
        
        function dataStruct = createSimscapeStruct(obj)
            %Create data structure for Simscape (compatible with original format)
            
            dataStruct = struct();
            dataStruct.Species = obj.SpeciesNames;
            dataStruct.NumSpecies = obj.NumSpecies;
            dataStruct.MolecularWeight = obj.MolecularWeight;
            dataStruct.StandardDensity = obj.StandardDensity;
            dataStruct.SpecificHeat = obj.SpecificHeat;
            dataStruct.DiffusionCoeff = obj.DiffusionCoeff;
            dataStruct.TemperatureRange = obj.TemperatureRange;
            dataStruct.HeatingValue = obj.HeatingValue;
            dataStruct.FlammabilityLimits = obj.FlammabilityLimits;
            
            % Add lookup table data (simplified version)
            dataStruct.TemperatureLUT = 273.15:10:573.15;  % 0°C to 300°C
            n_temp = length(dataStruct.TemperatureLUT);
            
            % Create property lookup tables for each gas
            dataStruct.DensityLUT = zeros(obj.NumSpecies, n_temp);
            dataStruct.ViscosityLUT = zeros(obj.NumSpecies, n_temp);
            dataStruct.ThermalConductivityLUT = zeros(obj.NumSpecies, n_temp);
            
            for i = 1:obj.NumSpecies
                for j = 1:n_temp
                    T = dataStruct.TemperatureLUT(j);
                    
                    % Density (ideal gas)
                    dataStruct.DensityLUT(i,j) = obj.StandardDensity(i) * (298.15/T);
                    
                    % Viscosity
                    moleFrac_single = zeros(obj.NumSpecies, 1);
                    moleFrac_single(i) = 1;
                    dataStruct.ViscosityLUT(i,j) = obj.estimateViscosity(moleFrac_single, T);
                    
                    % Thermal conductivity
                    dataStruct.ThermalConductivityLUT(i,j) = obj.estimateThermalConductivity(moleFrac_single, T);
                end
            end
        end
        
        function displayProperties(obj)
            %Display gas property information
            
            fprintf('=== Coalmine Gas Power Generation Gas Mixture Property Information ===\n');
            fprintf('Number of gas species: %d\n', obj.NumSpecies);
            fprintf('Temperature range: %.1f - %.1f K\n', min(obj.TemperatureRange), max(obj.TemperatureRange));
            
            fprintf('\nGas property details:\n');
            fprintf('%-12s %8s %8s %8s %8s %8s %15s\n', 'Gas Name', 'Mol.Wt.', 'Density', 'Sp.Heat', 'Diff.Coeff', 'Heat.Val.', 'Flamm.Limits');
            fprintf('%-12s %8s %8s %8s %8s %8s %15s\n', '', '[g/mol]', '[kg/m³]', '[J/kg·K]', '[mm²/s]', '[MJ/kg]', '[vol%]');
            fprintf('%s\n', repmat('-', 1, 90));
            
            for i = 1:obj.NumSpecies
                fprintf('%-12s %8.3f %8.3f %8.1f %8.1f %8.1f %7.1f-%7.1f\n', ...
                    obj.SpeciesNames(i), obj.MolecularWeight(i), ...
                    obj.StandardDensity(i), obj.SpecificHeat(i), obj.DiffusionCoeff(i), ...
                    obj.HeatingValue(i), obj.FlammabilityLimits(i,1), obj.FlammabilityLimits(i,2));
            end
        end
    end
end