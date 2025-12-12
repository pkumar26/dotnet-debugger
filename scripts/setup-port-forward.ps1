# PowerShell Script: Setup Port Forwarding for Remote Debugging
# Usage: .\setup-port-forward.ps1 [-Namespace "netframework-debug"]

param(
    [Parameter(Mandatory=$false)]
    [string]$Namespace = "netframework-debug",
    
    [Parameter(Mandatory=$false)]
    [int]$HttpPort = 8080,
    
    [Parameter(Mandatory=$false)]
    [int]$DebugPort = 4024,
    
    [Parameter(Mandatory=$false)]
    [int]$DebugDiscoveryPort = 4025,
    
    [Parameter(Mandatory=$false)]
    [ValidateSet("debug", "production")]
    [string]$Version = "debug"
)

$ErrorActionPreference = "Stop"

Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "  Port Forwarding Setup" -ForegroundColor Cyan
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""

# Get pod name
Write-Host "Finding pod in namespace: $Namespace with version: $Version..." -ForegroundColor Yellow
$podName = kubectl get pod -n $Namespace -l "app=netframework-app,version=$Version" -o jsonpath='{.items[0].metadata.name}' 2>$null

if ([string]::IsNullOrEmpty($podName)) {
    Write-Error "No pod found with label app=netframework-app,version=$Version in namespace $Namespace"
    Write-Host "Available pods:" -ForegroundColor Yellow
    kubectl get pods -n $Namespace
    exit 1
}

Write-Host "Found pod: $podName" -ForegroundColor Green
Write-Host ""

# Check if pod is ready
Write-Host "Checking pod status..." -ForegroundColor Yellow
$podStatus = kubectl get pod -n $Namespace $podName -o jsonpath='{.status.phase}'

if ($podStatus -ne "Running") {
    Write-Warning "Pod is not in Running state. Current state: $podStatus"
    Write-Host "Waiting for pod to be ready..." -ForegroundColor Yellow
    kubectl wait --for=condition=ready pod -n $Namespace $podName --timeout=120s
}

Write-Host "Pod is ready" -ForegroundColor Green
Write-Host ""

# Verify remote debugger is running (for debug version)
if ($Version -eq "debug") {
    Write-Host "Verifying remote debugger is running..." -ForegroundColor Yellow
    $debuggerProcess = kubectl exec -n $Namespace $podName -- powershell "Get-Process msvsmon -ErrorAction SilentlyContinue" 2>$null
    
    if ([string]::IsNullOrEmpty($debuggerProcess)) {
        Write-Warning "Remote debugger (msvsmon.exe) is not running in the container"
        Write-Host "Attempting to start remote debugger..." -ForegroundColor Yellow
        kubectl exec -n $Namespace $podName -- powershell "Start-Process 'C:\Program Files\Microsoft Visual Studio 17.0\Common7\IDE\Remote Debugger\x64\msvsmon.exe' -ArgumentList '/noauth', '/anyuser', '/silent'"
        Start-Sleep -Seconds 5
    } else {
        Write-Host "Remote debugger is running" -ForegroundColor Green
    }
    Write-Host ""
}

# Display port forwarding configuration
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "  Port Forwarding Configuration" -ForegroundColor Cyan
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Local Port        -> Container Port      -> Purpose" -ForegroundColor White
Write-Host "--------------------------------------------------------------" -ForegroundColor White
Write-Host "$HttpPort             -> 80                       -> HTTP Application" -ForegroundColor White

if ($Version -eq "debug") {
    Write-Host "$DebugPort            -> 4024                     -> Remote Debugger" -ForegroundColor White
    Write-Host "$DebugDiscoveryPort            -> 4025                     -> Debugger Discovery" -ForegroundColor White
}

Write-Host ""

# Build port-forward command
if ($Version -eq "debug") {
    $portForwardCmd = "kubectl port-forward -n $Namespace $podName ${HttpPort}:80 ${DebugPort}:4024 ${DebugDiscoveryPort}:4025"
} else {
    $portForwardCmd = "kubectl port-forward -n $Namespace $podName ${HttpPort}:80"
}

Write-Host "Starting port forwarding..." -ForegroundColor Yellow
Write-Host "Command: $portForwardCmd" -ForegroundColor Gray
Write-Host ""
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "  Access Information" -ForegroundColor Cyan
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Application URL:  http://localhost:$HttpPort" -ForegroundColor Green

if ($Version -eq "debug") {
    Write-Host "Debug Endpoint:   localhost:$DebugPort" -ForegroundColor Green
    Write-Host ""
    Write-Host "To attach debugger in Visual Studio:" -ForegroundColor Yellow
    Write-Host "  1. Open Visual Studio 2022" -ForegroundColor White
    Write-Host "  2. Debug > Attach to Process (Ctrl+Alt+P)" -ForegroundColor White
    Write-Host "  3. Connection type: Remote (no authentication)" -ForegroundColor White
    Write-Host "  4. Connection target: localhost:$DebugPort" -ForegroundColor White
    Write-Host "  5. Select process: w3wp.exe" -ForegroundColor White
    Write-Host "  6. Attach" -ForegroundColor White
}

Write-Host ""
Write-Host "Press Ctrl+C to stop port forwarding" -ForegroundColor Yellow
Write-Host ""
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""

# Start port forwarding (this will block until Ctrl+C)
try {
    Invoke-Expression $portForwardCmd
}
catch {
    Write-Host ""
    Write-Host "Port forwarding stopped" -ForegroundColor Yellow
}
