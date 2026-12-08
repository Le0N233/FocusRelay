param([string]$BuildDirectory='',[string]$ArchivePath='')
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
if(!$BuildDirectory){$BuildDirectory=Join-Path $root 'artifacts/FocusRelay'}
if(!$ArchivePath){$ArchivePath=Join-Path $root 'artifacts/FocusRelay-win-x64.zip'}
$runtimeFiles=@('FocusRelay.exe','FocusRelay.exe.config','app/FocusRelay.ps1','app/Initialize-FocusRelay.ps1',
 'app/config.example.json','app/assets/FocusRelay.ico','app/tests/Test-DeskView.ps1','app/tests/Test-AiReviewIntegration.ps1')
foreach($folder in @('modules','ui')){
 $runtimeFiles+=@(Get-ChildItem -LiteralPath (Join-Path $root "src/app/$folder") -File | Where-Object Extension -in @('.ps1','.cs') | ForEach-Object {"app/$folder/$($_.Name)"})
}
foreach($relative in $runtimeFiles){
 if(!(Test-Path -LiteralPath (Join-Path $BuildDirectory $relative) -PathType Leaf)){throw "Build FocusRelay before packaging. Missing $relative."}
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.IO.Compression
$null=[IO.Directory]::CreateDirectory((Split-Path $ArchivePath))
if(Test-Path -LiteralPath $ArchivePath){Remove-Item -LiteralPath $ArchivePath}
$zip=[IO.Compression.ZipFile]::Open($ArchivePath,[IO.Compression.ZipArchiveMode]::Create)
try{
 foreach($relative in $runtimeFiles){
  $path=Join-Path $BuildDirectory $relative
  $null=[IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$path,('FocusRelay/'+$relative),[IO.Compression.CompressionLevel]::Optimal)
 }
}finally{$zip.Dispose()}
Get-FileHash -Algorithm SHA256 $ArchivePath
