function plan = buildfile
% BUILDFILE - Define build tasks using MATLAB Build Tool
% This buildfile performs CI tasks directly via MATLAB/Simulink APIs,
% without depending on Process Advisor (PADV). It uses MBT built-in tasks
% (TestTask, CodeIssuesTask, CleanTask) alongside custom tasks that call
% Simulink APIs directly (slbuild, ModelAdvisor, slwebview, etc.).

import matlab.buildtool.tasks.TestTask
import matlab.buildtool.tasks.CodeIssuesTask
import matlab.buildtool.tasks.CleanTask

plan = buildplan(localfunctions);

%% Built-in Tasks

% CleanTask: Deletes outputs and traces of all tasks
plan("clean") = CleanTask;

% CodeIssuesTask: Analyze source code for issues
plan("codeIssues") = CodeIssuesTask( ...
    SourceFiles = [ ...
        "01_System_Model", ...
        "02_BMS_Models", ...
        "03_VCU_Models"], ...
    WarningThreshold = 10);

% TestTask: Run tests via MATLAB test framework
plan("test") = TestTask( ...
    SelectByFolder = [ ...
        "01_System_Model/Tests", ...
        "02_BMS_Models/Tests", ...
        "03_VCU_Models/Tests"], ...
    SourceFiles = [ ...
        "01_System_Model", ...
        "02_BMS_Models", ...
        "03_VCU_Models"], ...
    OutputDetail = "concise", ...
    TestResults = "test-results/results.xml", ...
    CodeCoverageResults = "test-results/coverage.xml");
plan("test").Dependencies = "codeIssues";

%% Custom Tasks - Direct Simulink API calls

plan("checkModelingStandards").Dependencies = [];
plan("generateWebView").Dependencies = "checkModelingStandards";
plan("runSimulinkTests").Dependencies = "checkModelingStandards";
plan("generateCode").Dependencies = "runSimulinkTests";
plan("fullPipeline").Dependencies = ["generateCode", "generateWebView"];

% Set default task
plan.DefaultTasks = "fullPipeline";

end


%% Task: Check Modeling Standards via Model Advisor
function checkModelingStandardsTask(~)
% Run MISRA and coding standard checks directly via Model Advisor API

openProject(pwd);

models = {'02_BMS_Models/BMS_Software', '03_VCU_Models/VCU_Software'};
checkIDs = { ...
    'mathworks.misra.CodeGenSettings', ...
    'mathworks.codegen.PCGSupport', ...
    'mathworks.misra.BlkSupport', ...
    'mathworks.misra.BlockNames', ...
    'mathworks.misra.AssignmentBlocks', ...
    'mathworks.misra.SwitchDefault', ...
    'mathworks.misra.CompliantCGIRConstructions', ...
    'mathworks.misra.RecursionCompliance', ...
    'mathworks.misra.CompareFloatEquality', ...
    'mathworks.misra.ModelFunctionInterface', ...
    'mathworks.misra.IntegerWordLengths', ...
    'mathworks.misra.BusElementNames'};

outputDir = fullfile(pwd, 'PA_Results');

for i = 1:numel(models)
    modelName = models{i};
    [~, shortName] = fileparts(modelName);

    fprintf('Checking modeling standards for: %s\n', shortName);
    load_system(modelName);

    % Run Model Advisor with specified checks
    app = Simulink.ModelAdvisor.getModelAdvisor(shortName);
    app.deselectAll();
    for j = 1:numel(checkIDs)
        app.selectByID(checkIDs{j});
    end
    app.run();

    % Export results
    resultDir = fullfile(outputDir, shortName, 'model_standards_results');
    if ~exist(resultDir, 'dir'), mkdir(resultDir); end
    report = app.exportReport(fullfile(resultDir, [shortName '_ModelAdvisor']));
    fprintf('  Report saved: %s\n', report);

    close_system(shortName, 0);
end
end


%% Task: Generate Simulink Web View
function generateWebViewTask(~)
% Generate interactive HTML web views of Simulink models

openProject(pwd);

models = { ...
    '01_System_Model/Architecture_Overview/EV_ControlSystem_Architecture', ...
    '01_System_Model/Architecture_Overview/EV_VehicleLevel_Architecture', ...
    '02_BMS_Models/BMS_Software', ...
    '03_VCU_Models/VCU_Software'};

outputDir = fullfile(pwd, 'PA_Results');

for i = 1:numel(models)
    modelPath = models{i};
    [~, shortName] = fileparts(modelPath);

    fprintf('Generating web view for: %s\n', shortName);
    load_system(modelPath);

    webviewDir = fullfile(outputDir, shortName, 'webview');
    if ~exist(webviewDir, 'dir'), mkdir(webviewDir); end

    slwebview(shortName, ...
        'SearchScope', 'all', ...
        'LookUnderMasks', 'all', ...
        'FileName', fullfile(webviewDir, [shortName '_webview']));

    close_system(shortName, 0);
    fprintf('  Web view saved to: %s\n', webviewDir);
end
end


%% Task: Run Simulink Tests
function runSimulinkTestsTask(~)
% Run Simulink Test Manager tests directly via sltest API

openProject(pwd);

testFiles = { ...
    '01_System_Model/Tests/EV_SysLevel_MiL.mldatx', ...
    '02_BMS_Models/Tests/BMS_Tests.mldatx', ...
    '02_BMS_Models/Tests/BMS_Tests_SiL.mldatx', ...
    '03_VCU_Models/Tests/EV2M_VCU_MiLtests.mldatx'};

resultDir = fullfile(pwd, 'PA_Results', 'test_results');
if ~exist(resultDir, 'dir'), mkdir(resultDir); end

allPassed = true;
for i = 1:numel(testFiles)
    testFile = testFiles{i};
    [~, testName] = fileparts(testFile);

    fprintf('Running test: %s\n', testName);

    % Run via Simulink Test
    suite = sltest.testmanager.TestSuite(testFile);
    results = sltest.testmanager.run(suite);

    % Export results
    resultFile = fullfile(resultDir, [testName '_results.mldatx']);
    sltest.testmanager.exportResults(results, resultFile);

    % Generate JUnit XML
    junitDir = fullfile(pwd, 'PA_Results', 'junit');
    if ~exist(junitDir, 'dir'), mkdir(junitDir); end
    sltest.testmanager.exportResults(results, ...
        fullfile(junitDir, [testName '_JUnit.xml']), ...
        'ExportToFile', true, ...
        'FormatType', 'JUnit');

    % Check pass/fail
    outcome = results.getOutcome();
    if outcome ~= sltest.testmanager.TestResultOutcome.Passed
        allPassed = false;
        fprintf('  FAILED: %s\n', testName);
    else
        fprintf('  PASSED: %s\n', testName);
    end
end

assert(allPassed, 'One or more Simulink tests failed.');
end


%% Task: Generate Code via Embedded Coder
function generateCodeTask(~)
% Generate C code directly via slbuild (Embedded Coder)

openProject(pwd);

models = {'02_BMS_Models/BMS_Software', '03_VCU_Models/VCU_Software'};
codeDir = fullfile(pwd, 'GeneratedArtifacts', 'CodeGen');
if ~exist(codeDir, 'dir'), mkdir(codeDir); end

for i = 1:numel(models)
    modelPath = models{i};
    [~, shortName] = fileparts(modelPath);

    fprintf('Generating code for: %s\n', shortName);
    load_system(modelPath);

    % Generate code using Embedded Coder
    slbuild(shortName, 'GenerateCodeOnly', true);

    fprintf('  Code generation complete for: %s\n', shortName);
    close_system(shortName, 0);
end
end


%% Task: Full Pipeline Summary
function fullPipelineTask(~)
% Final task that summarizes the pipeline results
fprintf('\n========================================\n');
fprintf(' Build Pipeline Complete\n');
fprintf('========================================\n');
fprintf(' Results in: PA_Results/\n');
fprintf(' Generated code in: GeneratedArtifacts/CodeGen/\n');
fprintf('========================================\n');
end
