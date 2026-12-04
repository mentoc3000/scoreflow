[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $BundleDirectory,

    [Parameter(Mandatory)]
    [string] $PdfiumDirectory,

    [Parameter(Mandatory)]
    [string] $OutputZip
)

$ErrorActionPreference = 'Stop'

$bundlePath = (Get-Item -LiteralPath $BundleDirectory).FullName
$pdfiumPath = (Get-Item -LiteralPath $PdfiumDirectory).FullName
$outputPath = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($OutputZip)
$requiredFiles = @(
    'scoreflow.exe',
    'flutter_windows.dll',
    'pdfium.dll',
    'data/icudtl.dat',
    'data/app.so',
    'data/flutter_assets/AssetManifest.bin'
)
foreach ($file in $requiredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $bundlePath $file) -PathType Leaf)) {
        throw "Windows build is missing $file"
    }
}

$outputDirectory = Split-Path -Parent $outputPath
New-Item -Path $outputDirectory -ItemType Directory -Force | Out-Null
$candidate = Join-Path $outputDirectory ".$([guid]::NewGuid()).zip"
$scratch = [IO.Directory]::CreateTempSubdirectory('scoreflow-package-')
try {
    $staging = Join-Path $scratch.FullName 'bundle'
    Copy-Item -LiteralPath $bundlePath -Destination $staging -Recurse -Force

    $notices = Join-Path $staging 'licenses/pdfium'
    New-Item -Path $notices -ItemType Directory -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $pdfiumPath 'LICENSE') -Destination $notices
    Copy-Item -LiteralPath (Join-Path $pdfiumPath 'licenses') -Destination (Join-Path $notices 'third-party') -Recurse

    [IO.Compression.ZipFile]::CreateFromDirectory($staging, $candidate)
    $extracted = Join-Path $scratch.FullName 'extracted'
    [IO.Compression.ZipFile]::ExtractToDirectory($candidate, $extracted)
    foreach ($file in ($requiredFiles + 'licenses/pdfium/LICENSE')) {
        if (-not (Test-Path -LiteralPath (Join-Path $extracted $file) -PathType Leaf)) {
            throw "Windows archive is missing $file after extraction"
        }
    }

    [IO.File]::Move($candidate, $outputPath, $true)
    $hash = (Get-FileHash -LiteralPath $outputPath -Algorithm SHA256).Hash
    Write-Output "SHA256 $hash  $outputPath"
} finally {
    if ([IO.File]::Exists($candidate)) {
        [IO.File]::Delete($candidate)
    }
    $scratch.Delete($true)
}
