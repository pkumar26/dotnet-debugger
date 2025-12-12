# PowerShell Script: Deploy .NET Framework App to AKS
# Usage: .\deploy-to-aks.ps1 -AcrName "myacr" -ResourceGroup "my-rg" -AksCluster "my-aks"

param(
    [Parameter(Mandatory=$true)]
    [string]$AcrName,
    
    [Parameter(Mandatory=$true)]
    [string]$ResourceGroup,
    
    [Parameter(Mandatory=$false)]
    [string]$AksCluster = "",
    
    [Parameter(Mandatory=$false)]
    [ValidateSet("debug", "production", "both")]
    [string]$ImageType = "debug",
    
    [Parameter(Mandatory=$false)]
    [string]$ImageTag = "latest",
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipBuild,
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipPush,
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipDeploy
)

$ErrorActionPreference = "Stop"

Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "  AKS Deployment Script" -ForegroundColor Cyan
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""

# Detect AKS cluster if not provided
if ([string]::IsNullOrEmpty($AksCluster)) {
    Write-Host "Detecting AKS cluster in resource group: $ResourceGroup" -ForegroundColor Yellow
    $clusters = az aks list --resource-group $ResourceGroup --query "[].name" -o tsv
    if ($clusters) {
        $AksCluster = $clusters[0]
        Write-Host "Found AKS cluster: $AksCluster" -ForegroundColor Green
    } else {
        Write-Error "No AKS cluster found in resource group: $ResourceGroup"
        exit 1
    }
}

# Variables
$projectPath = "src\NetFrameworkAKS"
$solutionFile = "NetFrameworkAKS.sln"
$dockerfileDebug = "Dockerfile.debug"
$dockerfileProduction = "Dockerfile.production"
$imageNameDebug = "$AcrName.azurecr.io/netframework-aks:debug"
$imageNameProduction = "$AcrName.azurecr.io/netframework-aks:production"
$namespace = "netframework-debug"

# Step 1: Build the application
if (-not $SkipBuild) {
    Write-Host "`n[1/5] Building .NET Framework application..." -ForegroundColor Cyan
    
    # Restore NuGet packages
    Write-Host "Restoring NuGet packages..." -ForegroundColor Yellow
    nuget restore $solutionFile
    if ($LASTEXITCODE -ne 0) {
        Write-Error "NuGet restore failed"
        exit 1
    }
    
    # Build solution
    Write-Host "Building solution..." -ForegroundColor Yellow
    msbuild $solutionFile /p:Configuration=Release /p:Platform="Any CPU" /p:DebugType=full /p:DebugSymbols=true /m
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Build failed"
        exit 1
    }
    
    Write-Host "Build completed successfully" -ForegroundColor Green
} else {
    Write-Host "`n[1/5] Skipping build (--SkipBuild specified)" -ForegroundColor Yellow
}

# Step 2: Build Docker images
if (-not $SkipBuild -and -not $SkipPush) {
    Write-Host "`n[2/5] Building Docker images..." -ForegroundColor Cyan
    
    if ($ImageType -eq "debug" -or $ImageType -eq "both") {
        Write-Host "Building debug image: $imageNameDebug" -ForegroundColor Yellow
        docker build -f $dockerfileDebug -t $imageNameDebug .
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Docker build failed for debug image"
            exit 1
        }
    }
    
    if ($ImageType -eq "production" -or $ImageType -eq "both") {
        Write-Host "Building production image: $imageNameProduction" -ForegroundColor Yellow
        docker build -f $dockerfileProduction -t $imageNameProduction .
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Docker build failed for production image"
            exit 1
        }
    }
    
    Write-Host "Docker images built successfully" -ForegroundColor Green
} else {
    Write-Host "`n[2/5] Skipping Docker build" -ForegroundColor Yellow
}

# Step 3: Push images to ACR
if (-not $SkipPush) {
    Write-Host "`n[3/5] Pushing images to Azure Container Registry..." -ForegroundColor Cyan
    
    # Login to ACR
    Write-Host "Logging in to ACR: $AcrName" -ForegroundColor Yellow
    az acr login --name $AcrName
    if ($LASTEXITCODE -ne 0) {
        Write-Error "ACR login failed"
        exit 1
    }
    
    if ($ImageType -eq "debug" -or $ImageType -eq "both") {
        Write-Host "Pushing debug image..." -ForegroundColor Yellow
        docker push $imageNameDebug
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Docker push failed for debug image"
            exit 1
        }
    }
    
    if ($ImageType -eq "production" -or $ImageType -eq "both") {
        Write-Host "Pushing production image..." -ForegroundColor Yellow
        docker push $imageNameProduction
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Docker push failed for production image"
            exit 1
        }
    }
    
    Write-Host "Images pushed successfully to ACR" -ForegroundColor Green
} else {
    Write-Host "`n[3/5] Skipping push to ACR (--SkipPush specified)" -ForegroundColor Yellow
}

# Step 4: Get AKS credentials
Write-Host "`n[4/5] Configuring kubectl for AKS cluster..." -ForegroundColor Cyan
az aks get-credentials --resource-group $ResourceGroup --name $AksCluster --overwrite-existing
if ($LASTEXITCODE -ne 0) {
    Write-Error "Failed to get AKS credentials"
    exit 1
}
Write-Host "kubectl configured for cluster: $AksCluster" -ForegroundColor Green

# Step 5: Deploy to AKS
if (-not $SkipDeploy) {
    Write-Host "`n[5/5] Deploying to AKS..." -ForegroundColor Cyan
    
    # Update deployment YAML with ACR image name
    $deploymentDebugPath = "k8s\deployment-debug.yaml"
    $deploymentProductionPath = "k8s\deployment-production.yaml"
    
    if ($ImageType -eq "debug" -or $ImageType -eq "both") {
        Write-Host "Updating debug deployment manifest..." -ForegroundColor Yellow
        $content = Get-Content $deploymentDebugPath -Raw
        $content = $content -replace '<YOUR_ACR_NAME>', $AcrName
        $content | Set-Content "$deploymentDebugPath.tmp"
    }
    
    if ($ImageType -eq "production" -or $ImageType -eq "both") {
        Write-Host "Updating production deployment manifest..." -ForegroundColor Yellow
        $content = Get-Content $deploymentProductionPath -Raw
        $content = $content -replace '<YOUR_ACR_NAME>', $AcrName
        $content | Set-Content "$deploymentProductionPath.tmp"
    }
    
    # Create namespace
    Write-Host "Creating namespace: $namespace" -ForegroundColor Yellow
    kubectl apply -f k8s\namespace.yaml
    
    # Apply ConfigMap
    Write-Host "Applying ConfigMap..." -ForegroundColor Yellow
    kubectl apply -f k8s\configmap.yaml
    
    # Deploy application
    if ($ImageType -eq "debug" -or $ImageType -eq "both") {
        Write-Host "Deploying debug version..." -ForegroundColor Yellow
        kubectl apply -f "$deploymentDebugPath.tmp"
        Remove-Item "$deploymentDebugPath.tmp"
    }
    
    if ($ImageType -eq "production" -or $ImageType -eq "both") {
        Write-Host "Deploying production version..." -ForegroundColor Yellow
        kubectl apply -f "$deploymentProductionPath.tmp"
        Remove-Item "$deploymentProductionPath.tmp"
    }
    
    # Apply services
    Write-Host "Creating services..." -ForegroundColor Yellow
    kubectl apply -f k8s\service.yaml
    
    # Wait for pods to be ready
    Write-Host "`nWaiting for pods to be ready..." -ForegroundColor Yellow
    if ($ImageType -eq "debug" -or $ImageType -eq "both") {
        kubectl wait --for=condition=ready pod -n $namespace -l app=netframework-app,version=debug --timeout=300s
    }
    if ($ImageType -eq "production" -or $ImageType -eq "both") {
        kubectl wait --for=condition=ready pod -n $namespace -l app=netframework-app,version=production --timeout=300s
    }
    
    Write-Host "`nDeployment completed successfully!" -ForegroundColor Green
    
    # Display status
    Write-Host "`n=====================================" -ForegroundColor Cyan
    Write-Host "  Deployment Status" -ForegroundColor Cyan
    Write-Host "=====================================" -ForegroundColor Cyan
    kubectl get pods -n $namespace -o wide
    Write-Host ""
    kubectl get svc -n $namespace
    
    # Display next steps
    Write-Host "`n=====================================" -ForegroundColor Cyan
    Write-Host "  Next Steps" -ForegroundColor Cyan
    Write-Host "=====================================" -ForegroundColor Cyan
    Write-Host ""
    
    if ($ImageType -eq "debug" -or $ImageType -eq "both") {
        Write-Host "To access the debug application and remote debugger:" -ForegroundColor Yellow
        Write-Host "  kubectl port-forward -n $namespace svc/netframework-app-debug 8080:80 4024:4024" -ForegroundColor White
        Write-Host "  Then browse to: http://localhost:8080" -ForegroundColor White
        Write-Host "  Attach debugger to: localhost:4024" -ForegroundColor White
        Write-Host ""
    }
    
    if ($ImageType -eq "production" -or $ImageType -eq "both") {
        Write-Host "To get the production application external IP:" -ForegroundColor Yellow
        Write-Host "  kubectl get svc -n $namespace netframework-app-prod" -ForegroundColor White
        Write-Host ""
    }
    
    Write-Host "To view logs:" -ForegroundColor Yellow
    Write-Host "  kubectl logs -n $namespace -l app=netframework-app -f" -ForegroundColor White
    Write-Host ""
    
} else {
    Write-Host "`n[5/5] Skipping deployment to AKS (--SkipDeploy specified)" -ForegroundColor Yellow
}

Write-Host "`nScript completed successfully!" -ForegroundColor Green
