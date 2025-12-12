# PowerShell Script: Build Docker Images
# Usage: .\build-docker-images.ps1 [-ImageType "debug"] [-AcrName "myacr"]

param(
    [Parameter(Mandatory=$false)]
    [ValidateSet("debug", "production", "both")]
    [string]$ImageType = "debug",
    
    [Parameter(Mandatory=$false)]
    [string]$AcrName = "",
    
    [Parameter(Mandatory=$false)]
    [string]$Tag = "latest",
    
    [Parameter(Mandatory=$false)]
    [switch]$Push,
    
    [Parameter(Mandatory=$false)]
    [switch]$NoBuild
)

$ErrorActionPreference = "Stop"

Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "  Docker Image Build Script" -ForegroundColor Cyan
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""

# Determine image names
if ([string]::IsNullOrEmpty($AcrName)) {
    $imageNameDebug = "netframework-aks:debug"
    $imageNameProduction = "netframework-aks:production"
} else {
    $imageNameDebug = "$AcrName.azurecr.io/netframework-aks:debug"
    $imageNameProduction = "$AcrName.azurecr.io/netframework-aks:production"
}

# Build .NET application first
if (-not $NoBuild) {
    Write-Host "Step 1: Building .NET Framework application..." -ForegroundColor Cyan
    
    # Restore NuGet packages
    Write-Host "Restoring NuGet packages..." -ForegroundColor Yellow
    nuget restore NetFrameworkAKS.sln
    
    if ($LASTEXITCODE -ne 0) {
        Write-Error "NuGet restore failed"
        exit 1
    }
    
    # Build solution
    Write-Host "Building solution with full debug symbols..." -ForegroundColor Yellow
    msbuild NetFrameworkAKS.sln `
        /p:Configuration=Release `
        /p:Platform="Any CPU" `
        /p:DebugType=full `
        /p:DebugSymbols=true `
        /p:Optimize=false `
        /m
    
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Build failed"
        exit 1
    }
    
    Write-Host "Build completed successfully" -ForegroundColor Green
    Write-Host ""
} else {
    Write-Host "Skipping .NET build (--NoBuild specified)" -ForegroundColor Yellow
    Write-Host ""
}

# Build Docker images
Write-Host "Step 2: Building Docker images..." -ForegroundColor Cyan
Write-Host ""

if ($ImageType -eq "debug" -or $ImageType -eq "both") {
    Write-Host "Building DEBUG image..." -ForegroundColor Yellow
    Write-Host "Image name: $imageNameDebug" -ForegroundColor Gray
    Write-Host ""
    
    docker build -f Dockerfile.debug -t $imageNameDebug .
    
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Docker build failed for debug image"
        exit 1
    }
    
    Write-Host "Debug image built successfully" -ForegroundColor Green
    Write-Host ""
}

if ($ImageType -eq "production" -or $ImageType -eq "both") {
    Write-Host "Building PRODUCTION image..." -ForegroundColor Yellow
    Write-Host "Image name: $imageNameProduction" -ForegroundColor Gray
    Write-Host ""
    
    docker build -f Dockerfile.production -t $imageNameProduction .
    
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Docker build failed for production image"
        exit 1
    }
    
    Write-Host "Production image built successfully" -ForegroundColor Green
    Write-Host ""
}

# Display image information
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "  Built Images" -ForegroundColor Cyan
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""

if ($ImageType -eq "debug" -or $ImageType -eq "both") {
    $imageInfo = docker images $imageNameDebug --format "table {{.Repository}}:{{.Tag}}\t{{.Size}}\t{{.CreatedAt}}"
    Write-Host $imageInfo
}

if ($ImageType -eq "production" -or $ImageType -eq "both") {
    $imageInfo = docker images $imageNameProduction --format "table {{.Repository}}:{{.Tag}}\t{{.Size}}\t{{.CreatedAt}}"
    Write-Host $imageInfo
}

Write-Host ""

# Push to ACR if requested
if ($Push) {
    if ([string]::IsNullOrEmpty($AcrName)) {
        Write-Error "ACR name is required when pushing images. Use -AcrName parameter."
        exit 1
    }
    
    Write-Host "Step 3: Pushing images to Azure Container Registry..." -ForegroundColor Cyan
    Write-Host ""
    
    # Login to ACR
    Write-Host "Logging in to ACR: $AcrName" -ForegroundColor Yellow
    az acr login --name $AcrName
    
    if ($LASTEXITCODE -ne 0) {
        Write-Error "ACR login failed"
        exit 1
    }
    
    if ($ImageType -eq "debug" -or $ImageType -eq "both") {
        Write-Host "Pushing debug image to ACR..." -ForegroundColor Yellow
        docker push $imageNameDebug
        
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Docker push failed for debug image"
            exit 1
        }
    }
    
    if ($ImageType -eq "production" -or $ImageType -eq "both") {
        Write-Host "Pushing production image to ACR..." -ForegroundColor Yellow
        docker push $imageNameProduction
        
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Docker push failed for production image"
            exit 1
        }
    }
    
    Write-Host "Images pushed successfully to ACR" -ForegroundColor Green
    Write-Host ""
}

Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "  Next Steps" -ForegroundColor Cyan
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""

if (-not $Push -and -not [string]::IsNullOrEmpty($AcrName)) {
    Write-Host "To push images to ACR, run:" -ForegroundColor Yellow
    Write-Host "  .\build-docker-images.ps1 -ImageType $ImageType -AcrName $AcrName -Push" -ForegroundColor White
    Write-Host ""
}

if ($ImageType -eq "debug" -or $ImageType -eq "both") {
    Write-Host "To test debug image locally:" -ForegroundColor Yellow
    Write-Host "  docker run -d -p 8080:80 -p 4024:4024 $imageNameDebug" -ForegroundColor White
    Write-Host ""
}

if ($ImageType -eq "production" -or $ImageType -eq "both") {
    Write-Host "To test production image locally:" -ForegroundColor Yellow
    Write-Host "  docker run -d -p 8080:80 $imageNameProduction" -ForegroundColor White
    Write-Host ""
}

Write-Host "To deploy to AKS:" -ForegroundColor Yellow
Write-Host "  .\deploy-to-aks.ps1 -AcrName <acr-name> -ResourceGroup <rg-name>" -ForegroundColor White
Write-Host ""

Write-Host "Script completed successfully!" -ForegroundColor Green
