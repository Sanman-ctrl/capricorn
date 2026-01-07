<#
Author: Thulani Mngadi
Stops all active triggers in an Azure Synapse Workspace and verifies the 'Stopped' state.
This script is designed for use in an Azure DevOps release pipeline to prevent race 
conditions during deployment.
#>

param (
    [Parameter(Mandatory=$true)]
    [string]$workspaceName,
    
    [Parameter(Mandatory=$true)]
    [string]$resourceGroupName
)

try {
    Write-Host "Starting Pre-Deployment Safety Job for workspace: $workspaceName"

    # 1. Discovery: List all triggers in the target workspace
    $triggers = Get-AzSynapseTrigger -WorkspaceName $workspaceName -ErrorAction Stop

    # Filter for triggers that are currently 'Started'
    $activeTriggers = $triggers | Where-Object { $_.RuntimeState -eq 'Started' }

    if ($null -eq $activeTriggers -or $activeTriggers.Count -eq 0) {
        Write-Host "No active triggers found. Proceeding to deployment."
        exit 0
    }

    Write-Host "Found $($activeTriggers.Count) active trigger(s) to stop."

    # 2. Action: Stop each active trigger
    foreach ($trigger in $activeTriggers) {
        Write-Host "Stopping trigger: $($trigger.Name)..."
        Stop-AzSynapseTrigger -WorkspaceName $workspaceName -Name $trigger.Name -PassThru -ErrorAction Stop
    }

    # 3. Critical Verification: Polling loop to handle asynchronous spin-down
    Write-Host "Entering polling loop to verify trigger states..."
    $allStopped = $false
    $timeoutSeconds = 600 
    $elapsedSeconds = 0
    $interval = 10

    while (-not $allStopped -and $elapsedSeconds -lt $timeoutSeconds) {
        $currentStates = Get-AzSynapseTrigger -WorkspaceName $workspaceName
        $stillRunning = $currentStates | Where-Object { $_.RuntimeState -ne 'Stopped' -and $_.Name -in $activeTriggers.Name }

        if ($null -eq $stillRunning -or $stillRunning.Count -eq 0) {
            $allStopped = $true
            Write-Host "All triggers successfully verified as 'Stopped'."
        }
        else {
            Write-Host "Waiting for triggers to stop: $($stillRunning.Name -join ', ')..."
            Start-Sleep -Seconds $interval
            $elapsedSeconds += $interval
        }
    }

    if (-not $allStopped) {
        Write-Error "Timeout reached: Not all triggers stopped within $timeoutSeconds seconds. Failing job to prevent race conditions."
        exit 1
    }
}
catch {
    Write-Error "An error occurred during trigger suppression: $($_.Exception.Message)"
    exit 1
}