
// Jenkinsfile demonstrating ALL MATLAB Jenkins plugin build steps:
//   runMATLABCommand, runMATLABTests, runMATLABBuild
// Requires: MATLAB Plugin for Jenkins (jenkinsci/matlab-plugin)

pipeline {
    agent any

    tools {
        matlab 'R2025b' // MATLAB installation configured in Jenkins Global Tool Configuration
    }

    environment {
        MLM_LICENSE_TOKEN = credentials('matlab-license-token')
    }

    stages {
        // Stage 1: Demonstrates runMATLABCommand
        stage('Run MATLAB Command - Model Standards') {
            steps {
                runMATLABCommand(
                    command: '''
                        openProject(pwd);
                        runprocess( ...
                            Tasks = {'padv.builtin.task.RunModelStandards|sl_model_file|EV_2Motor_Controllers|02_BMS_Models/BMS_Software.slx', ...
                                     'padv.builtin.task.RunModelStandards|sl_model_file|EV_2Motor_Controllers|03_VCU_Models/VCU_Software.slx'}, ...
                            Process = 'CIPipeline', ...
                            Force = false, ...
                            ExitInBatchMode = false, ...
                            RerunFailedTasks = true, ...
                            RerunErroredTasks = true, ...
                            GenerateJUnitForProcess = true);
                    '''
                )
            }
            post {
                always {
                    junit 'PA_Results/junit/*.xml'
                    archiveArtifacts artifacts: 'PA_Results/BMS_Software/model_standards_results/**,PA_Results/VCU_Software/model_standards_results/**', allowEmptyArchive: true
                }
            }
        }

        // Stage 2: Demonstrates runMATLABTests
        stage('Run MATLAB Tests') {
            steps {
                runMATLABTests(
                    selectByFolder: ['01_System_Model/Tests', '02_BMS_Models/Tests', '03_VCU_Models/Tests'],
                    sourceFolder: ['01_System_Model', '02_BMS_Models', '03_VCU_Models'],
                    testResultsJUnit: 'test-results/results.xml',
                    testResultsPDF: 'test-results/results.pdf',
                    codeCoverageCobertura: 'test-results/coverage.xml'
                )
            }
            post {
                always {
                    junit 'test-results/results.xml'
                    archiveArtifacts artifacts: 'test-results/**', allowEmptyArchive: true
                }
            }
        }

        // Stage 3: Demonstrates runMATLABBuild
        stage('Run MATLAB Build - Full Pipeline') {
            steps {
                runMATLABBuild(
                    tasks: 'generateReport',
                    buildOptions: '-continueOnFailure'
                )
            }
            post {
                always {
                    archiveArtifacts artifacts: 'PA_Results/**,GeneratedArtifacts/**,ProcessAdvisorReport.pdf', allowEmptyArchive: true
                }
            }
        }
    }

    post {
        always {
            // Collect all artifacts
            archiveArtifacts artifacts: 'derived/artifacts.dmr', allowEmptyArchive: true
        }
    }
}
