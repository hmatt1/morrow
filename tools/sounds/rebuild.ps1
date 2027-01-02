# Run from the delivery root. No access to the game, no model required to reproduce the chosen files.
param([switch]$Rescore)
$ErrorActionPreference='Stop'
function Run([string]$file, [string[]]$more=@()) {
    $extra = @('--with','pillow==13.0.0')
    if ($file -eq 'judge') {$extra = @('--with','torch==2.8.0','--with','transformers==4.57.3','--with','safetensors')}
    if ($file -in 'perform','judge','cast_world','publish_world') {$extra += @('--with','dawdreamer==0.9.0')}
    uv run --no-project --with numpy==2.6.0 --with scipy==1.18.1 --with soundfile==0.14.0 @extra python -I -B "tools/$file.py" @more
    if ($LASTEXITCODE) {throw "$file failed"}
}
Run before
Run perform
if ($Rescore) {
    $env:HF_HOME="$pwd/raw/hf"
    $env:HF_HUB_DISABLE_IMPLICIT_TOKEN='1'
    $env:HF_HUB_DISABLE_TELEMETRY='1'
    $env:HF_HUB_DISABLE_XET='1'
    $env:HF_HUB_DOWNLOAD_TIMEOUT='90'
    hf download laion/clap-htsat-fused --revision 365dea6ef167def6676140ed93bbc43f84dabb28 --include '*.json' --include 'merges.txt' --include model.safetensors --local-dir raw/clap --max-workers 1
    if ($LASTEXITCODE) {throw 'model download failed'}
    Run judge @('--fresh')
}
Run curate
Run listen @('B','A','A')
Run plots
if ($Rescore) {Run judge}
Run cast_world
if ($Rescore) {Run judge @('--world','--fresh')}
Run publish_world
Run atlas
Run plots @('--world')
Run check @('--pack')
