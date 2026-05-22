
// TeamCity pipeline demonstrating ALL MATLAB TeamCity plugin build steps:
//   Run MATLAB Command, Run MATLAB Tests, Run MATLAB Build

import jetbrains.buildServer.configs.kotlin.v2019_2.*
import jetbrains.buildServer.configs.kotlin.v2019_2.buildSteps.*
import jetbrains.buildServer.configs.kotlin.v2019_2.triggers.*
import jetbrains.buildServer.configs.kotlin.v2019_2.vcs.*

// Requires MATLAB TeamCity Plugin v1.3.0+
version = "2024.12"

project {
    description = "EV LaunchMode - CI/CD with MATLAB TeamCity Plugin"

    vcsRoot(GitRepo)

    buildType(RunMATLABCommand)
    buildType(RunMATLABTests)
    buildType(RunMATLABBuild)

    buildTypesOrder = arrayListOf(RunMATLABCommand, RunMATLABTests, RunMATLABBuild)
}

object GitRepo : GitVcsRoot({
    name = "EV_LaunchMode"
    url = "https://github.com/yitingw3/EV_LaunchMode.git"
    branch = "refs/heads/main"
    branchSpec = "+:refs/heads/*"
})

// Build Configuration 1: Demonstrates Run MATLAB Command
object RunMATLABCommand : BuildType({
    name = "Run MATLAB Command - Model Standards"
    description = "Demonstrates the Run MATLAB Command build step"

    vcs {
        root(GitRepo)
    }

    steps {
        // Demonstrates: Run MATLAB Command build step
        step {
            name = "Check Modeling Standards"
            type = "matlab-command"
            param("command", """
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
            """.trimIndent())
        }

        // Demonstrates: Run MATLAB Command for report generation
        step {
            name = "Generate Model Comparison"
            type = "matlab-command"
            param("command", """
                openProject(pwd);
                runprocess( ...
                    Tasks = {'processLibrary.task.GenInteractiveCompareRprt|sl_model_file|EV_2Motor_Controllers|02_BMS_Models/BMS_Software.slx', ...
                             'processLibrary.task.GenInteractiveCompareRprt|sl_model_file|EV_2Motor_Controllers|03_VCU_Models/VCU_Software.slx'}, ...
                    Process = 'CIPipeline', ...
                    Force = false, ...
                    ExitInBatchMode = false, ...
                    RerunFailedTasks = true, ...
                    RerunErroredTasks = true, ...
                    GenerateJUnitForProcess = true);
            """.trimIndent())
        }
    }

    artifactRules = """
        PA_Results/** => PA_Results.zip
        derived/artifacts.dmr => derived.zip
    """.trimIndent()

    features {
        feature {
            type = "xml-report-plugin"
            param("xmlReportParsing.reportType", "junit")
            param("xmlReportParsing.reportDirs", "PA_Results/junit/*.xml")
        }
    }

    triggers {
        vcs {
            branchFilter = "+:refs/heads/main"
        }
    }
})

// Build Configuration 2: Demonstrates Run MATLAB Tests
object RunMATLABTests : BuildType({
    name = "Run MATLAB Tests"
    description = "Demonstrates the Run MATLAB Tests build step"

    vcs {
        root(GitRepo)
    }

    steps {
        // Demonstrates: Run MATLAB Tests build step
        step {
            name = "Run Simulink Tests"
            type = "matlab-tests"
            param("selectByFolder", """
                01_System_Model/Tests
                02_BMS_Models/Tests
                03_VCU_Models/Tests
            """.trimIndent())
            param("sourceFolder", """
                01_System_Model
                02_BMS_Models
                03_VCU_Models
            """.trimIndent())
            param("testResultsJUnit", "test-results/results.xml")
            param("testResultsPDF", "test-results/results.pdf")
            param("codeCoverageCobertura", "test-results/coverage.xml")
        }
    }

    artifactRules = """
        test-results/** => test-results.zip
    """.trimIndent()

    features {
        feature {
            type = "xml-report-plugin"
            param("xmlReportParsing.reportType", "junit")
            param("xmlReportParsing.reportDirs", "test-results/results.xml")
        }
    }

    dependencies {
        snapshot(RunMATLABCommand) {
            onDependencyFailure = FailureAction.RUN
        }
    }
})

// Build Configuration 3: Demonstrates Run MATLAB Build
object RunMATLABBuild : BuildType({
    name = "Run MATLAB Build - Full Pipeline"
    description = "Demonstrates the Run MATLAB Build build step using buildfile.m"

    vcs {
        root(GitRepo)
    }

    steps {
        // Demonstrates: Run MATLAB Build build step
        step {
            name = "Run Build - Full Pipeline"
            type = "matlab-build"
            param("tasks", "generateReport")
            param("buildOptions", "-continueOnFailure")
        }
    }

    artifactRules = """
        PA_Results/** => PA_Results.zip
        GeneratedArtifacts/** => GeneratedArtifacts.zip
        ProcessAdvisorReport.pdf
    """.trimIndent()

    features {
        feature {
            type = "xml-report-plugin"
            param("xmlReportParsing.reportType", "junit")
            param("xmlReportParsing.reportDirs", "PA_Results/junit/*.xml")
        }
    }

    dependencies {
        snapshot(RunMATLABTests) {
            onDependencyFailure = FailureAction.RUN
        }
    }
})
