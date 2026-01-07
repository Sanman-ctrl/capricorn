<#
.SYNOPSIS
    Restarts triggers in an Azure Synapse Workspace after deployment.
.DESCRIPTION
    This script iterates through triggers and starts them to restore operational state.
#>

param (
    [Parameter(Mandatory=$true)]
    [string]$workspaceName,
    
    [Parameter(Mandatory=$true)]
    [string]$resourceGroupName
)

try {
    Write-Host "Starting Post-Deployment Restoration Job for workspace: $workspaceName"

    # 1. Discovery: List all triggers in the target workspace
    $triggers = Get-AzSynapseTrigger -WorkspaceName $workspaceName -ErrorAction Stop

    if ($null -eq $triggers -or $triggers.Count -eq 0) {
        Write-Host "No triggers found in the workspace to start."
        exit 0
    }

    # 2. Filtering: Identify triggers that are currently 'Stopped'
    $stoppedTriggers = $triggers | Where-Object { $_.RuntimeState -eq 'Stopped' }

    if ($null -eq $stoppedTriggers -or $stoppedTriggers.Count -eq 0) {
        Write-Host "All triggers are already started or in an intermediate state."
        exit 0
    }

    Write-Host "Found $($stoppedTriggers.Count) trigger(s) to start."

    # 3. Action: Start each stopped trigger
    foreach ($trigger in $stoppedTriggers) {
        Write-Host "Starting trigger: $($trigger.Name)..."
        Start-AzSynapseTrigger -WorkspaceName $workspaceName -Name $trigger.Name -PassThru -ErrorAction Stop
    }

    Write-Host "Post-deployment restoration complete. All relevant triggers have been signaled to start."
}
catch {
    Write-Error "An error occurred during trigger restoration: $($_.Exception.Message)"
    exit 1
}