# PowerShell Script: Cleanup AKS Deployment
# Usage: .\cleanup.ps1 [-Namespace "netframework-debug"] [-DeleteNamespace]

param(
    [Parameter(Mandatory=$false)]
    [string]$Namespace = "netframework-debug",
    
    [Parameter(Mandatory=$false)]
    [switch]$DeleteNamespace,
    
    [Parameter(Mandatory=$false)]
    [switch]$Force
)

$ErrorActionPreference = "Stop"

Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "  AKS Cleanup Script" -ForegroundColor Cyan
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""

# Check if namespace exists
$namespaceExists = kubectl get namespace $Namespace -o name 2>$null

if ([string]::IsNullOrEmpty($namespaceExists)) {
    Write-Host "Namespace '$Namespace' does not exist. Nothing to clean up." -ForegroundColor Yellow
    exit 0
}

# Show current resources
Write-Host "Current resources in namespace '$Namespace':" -ForegroundColor Yellow
Write-Host ""
kubectl get all -n $Namespace
Write-Host ""

# Confirm deletion
if (-not $Force) {
    $confirmation = Read-Host "Do you want to delete these resources? (yes/no)"
    if ($confirmation -ne "yes") {
        Write-Host "Cleanup cancelled" -ForegroundColor Yellow
        exit 0
    }
}

Write-Host ""
Write-Host "Cleaning up resources..." -ForegroundColor Cyan
Write-Host ""

# Delete deployments
Write-Host "Deleting deployments..." -ForegroundColor Yellow
kubectl delete deployment -n $Namespace -l app=netframework-app --ignore-not-found=true

# Delete services
Write-Host "Deleting services..." -ForegroundColor Yellow
kubectl delete service -n $Namespace -l app=netframework-app --ignore-not-found=true

# Delete configmaps
Write-Host "Deleting configmaps..." -ForegroundColor Yellow
kubectl delete configmap -n $Namespace --all --ignore-not-found=true

# Delete ingress
Write-Host "Deleting ingress..." -ForegroundColor Yellow
kubectl delete ingress -n $Namespace --all --ignore-not-found=true

# Delete namespace if requested
if ($DeleteNamespace) {
    Write-Host ""
    Write-Host "Deleting namespace '$Namespace'..." -ForegroundColor Yellow
    kubectl delete namespace $Namespace --ignore-not-found=true
    
    # Wait for namespace deletion
    Write-Host "Waiting for namespace to be deleted..." -ForegroundColor Yellow
    $timeout = 120
    $elapsed = 0
    
    while ($elapsed -lt $timeout) {
        $namespaceExists = kubectl get namespace $Namespace -o name 2>$null
        if ([string]::IsNullOrEmpty($namespaceExists)) {
            break
        }
        Start-Sleep -Seconds 5
        $elapsed += 5
    }
    
    if ($elapsed -ge $timeout) {
        Write-Warning "Namespace deletion is taking longer than expected. It may still be in Terminating state."
    } else {
        Write-Host "Namespace deleted successfully" -ForegroundColor Green
    }
} else {
    Write-Host ""
    Write-Host "Namespace '$Namespace' was not deleted. Use -DeleteNamespace flag to remove it." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "Cleanup completed!" -ForegroundColor Green
Write-Host "=====================================" -ForegroundColor Cyan
