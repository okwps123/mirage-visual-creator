param(
  [Parameter(Mandatory=$true)][string]$SourcePath,
  [Parameter(Mandatory=$true)][string]$RepoPath,
  [switch]$Watch,
  [switch]$Preview,
  [int]$DebounceSeconds=8
)
$ErrorActionPreference='Stop'
if($Watch -and $Preview){throw 'Preview is a single run'}
$SourcePath=(Get-Item -LiteralPath $SourcePath).FullName
$RepoPath=(Get-Item -LiteralPath $RepoPath).FullName
$logDir=Join-Path $env:LOCALAPPDATA 'MirageAutoSync'
$log=Join-Path $logDir 'sync.log'
if(!$Preview){New-Item -ItemType Directory -Force -Path $logDir | Out-Null}
function Log([string]$m){Add-Content -LiteralPath $log -Value "$(Get-Date -Format s) $m" -Encoding UTF8}
$marker=Join-Path $RepoPath '.git\mirage-pending-push'
function Get-SyncHead {
  $sha=& git -C $RepoPath rev-parse --verify HEAD
  if($LASTEXITCODE -ne 0 -or !$sha){throw 'Cannot read HEAD'}
  return $sha
}
function Get-PushTargetHash {
  $urls=@(& git -C $RepoPath remote get-url --push --all origin)
  if($LASTEXITCODE -ne 0 -or $urls.Count -ne 1){throw 'Expected one push URL for origin'}
  $hash=[Security.Cryptography.SHA256]::Create()
  try{
    return [Convert]::ToBase64String($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($urls[0])))
  }finally{$hash.Dispose()}
}
function Send-PendingSync {
  $record=Get-Content -LiteralPath $marker -Raw | ConvertFrom-Json
  $sha=Get-SyncHead
  if($record.commit -cne $sha -or $record.target -cne (Get-PushTargetHash)){
    throw 'Pending sync differs from HEAD or origin. Inspect before retrying.'
  }
  & git -C $RepoPath push origin ($sha+':refs/heads/main')
  if($LASTEXITCODE -ne 0){throw 'git push failed; pending commit retained'}
  Remove-Item -LiteralPath $marker -Force
  Log "Pushed $sha to origin/main"
}
function Sync-Once {
  if(!(Test-Path -LiteralPath $SourcePath -PathType Container)){throw "Source folder not found: $SourcePath"}
  if(!(Test-Path -LiteralPath (Join-Path $RepoPath '.git'))){throw "Not a Git repository: $RepoPath"}
  $src=$SourcePath.TrimEnd('\')+'\'
  $dst=$RepoPath.TrimEnd('\')+'\'
  if($src.StartsWith($dst,[StringComparison]::OrdinalIgnoreCase) -or
     $dst.StartsWith($src,[StringComparison]::OrdinalIgnoreCase)){throw 'Use separate folders'}
  $branch=& git -C $RepoPath branch --show-current
  if($LASTEXITCODE -ne 0 -or $branch -ne 'main'){throw 'Expected main branch'}
  $status=& git -C $RepoPath status --porcelain --untracked-files=normal
  if($LASTEXITCODE -ne 0 -or $status){throw 'Sync requires a clean working tree and index'}
  if(Test-Path -LiteralPath $marker){
    if($Preview){Write-Warning 'Pending push will not be retried in preview'}
    else{Send-PendingSync}
  }
  if(!$Preview){$targetHash=Get-PushTargetHash}
  $verified=@{}
  $changed=New-Object 'System.Collections.Generic.List[string]'
  $exclude=@('.git','.github','node_modules','.venv','venv','__pycache__','.cache','secrets','secret','credentials')
  Get-ChildItem -LiteralPath $SourcePath -File -Recurse -Force | ForEach-Object {
    $rel=$_.FullName.Substring($SourcePath.TrimEnd('\','/').Length).TrimStart('\','/')
    $parts=$rel -split '[\\/]'
    if($parts | Where-Object {$exclude -contains $_}){return}
    if($rel -match '(^|[\\/])\.env($|\.)' -and $rel -notmatch '\.env\.example$'){return}
    if($rel -match '(?i)(token|credential|secret).*\.json$|\.(pem|key|p12|pfx|keystore|jks|kdbx)$'){return}
    if($_.Attributes -band [IO.FileAttributes]::ReparsePoint){return}
    $dest=Join-Path $RepoPath $rel
    $cursor=$RepoPath
    foreach($part in $parts){
      $cursor=Join-Path $cursor $part
      if((Test-Path -LiteralPath $cursor) -and
         ((Get-Item -Force -LiteralPath $cursor).Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw "Linked destination: $rel"
      }
    }
    & git -C $RepoPath check-ignore -q -- $rel
    if($LASTEXITCODE -eq 0){return}
    if($LASTEXITCODE -ne 1){throw "Cannot check ignore rules: $rel"}
    if(Test-Path -LiteralPath $dest -PathType Leaf){
      if((Get-FileHash -LiteralPath $_.FullName).Hash -eq (Get-FileHash -LiteralPath $dest).Hash){return}
    }
    $changed.Add($rel)
  }
  # Amortize Python startup without exceeding the Windows command line limit.
  $images=@($changed | Where-Object {$_ -match '\.(jpe?g|png|gif|webp)$'})
  $pythonExe=if($env:MIRAGE_PYTHON){$env:MIRAGE_PYTHON}else{'python'}
  for($start=0;$start -lt $images.Count;$start=$end){
    $paths=New-Object 'System.Collections.Generic.List[string]'
    $length=0
    $end=$start
    while($end -lt $images.Count){
      $full=Join-Path $SourcePath $images[$end]
      if($paths.Count -and ($length+$full.Length -gt 16000)){break}
      $paths.Add($full)
      $length+=$full.Length+3
      $end++
    }
    $batch=$paths.ToArray()
    $digests=@(& $pythonExe -I (Join-Path $PSScriptRoot 'verify-image.py') @batch)
    if($LASTEXITCODE -ne 0 -or $digests.Count -ne $batch.Count){
      $failed=$images[$start+[Math]::Min($digests.Count,$batch.Count-1)]
      throw "Image preflight failed: $failed. Check the file and Pillow installation."
    }
    for($i=0;$i -lt $digests.Count;$i++){
      if($digests[$i] -notmatch '^[0-9a-f]{64}$'){throw 'Invalid image checksum'}
      $verified[$images[$start+$i]]=$digests[$i]
    }
  }
  # Complete preflight for the entire batch before writing any working files.
  if($Preview){foreach($rel in $changed){Write-Output $rel};return}
  foreach($rel in $changed){
    $dest=Join-Path $RepoPath $rel
    $dir=Split-Path -Parent $dest
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Copy-Item -LiteralPath (Join-Path $SourcePath $rel) -Destination $dest -Force
    if($verified.ContainsKey($rel) -and (Get-FileHash -LiteralPath $dest).Hash -ne $verified[$rel]){
      throw "Image changed during sync: $rel. Inspect the working tree."
    }
  }
  if(!$changed.Count){Log 'No changes';return}
  foreach($path in $changed){
    & git --literal-pathspecs -C $RepoPath add -- $path
    if($LASTEXITCODE -ne 0){throw "git add failed: $path"}
  }
  & git -C $RepoPath diff --cached --quiet
  if($LASTEXITCODE -eq 0){Log 'No changes';return}
  if($LASTEXITCODE -ne 1){throw 'git diff failed'}
  & git -C $RepoPath commit -m ("chore(sync): update Mirage Skill " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
  if($LASTEXITCODE -ne 0){throw 'git commit failed'}
  @{commit=(Get-SyncHead);target=$targetHash} | ConvertTo-Json -Compress |
    Set-Content -LiteralPath $marker -Encoding Ascii
  Send-PendingSync
}
if(!$Watch){Sync-Once;exit 0}
$w=New-Object IO.FileSystemWatcher $SourcePath
$w.IncludeSubdirectories=$true
$w.NotifyFilter=[IO.NotifyFilters]::FileName -bor [IO.NotifyFilters]::DirectoryName -bor [IO.NotifyFilters]::LastWrite -bor [IO.NotifyFilters]::Size
$w.EnableRaisingEvents=$true
foreach($e in @('Changed','Created','Deleted','Renamed')){Register-ObjectEvent $w $e -SourceIdentifier "Mirage_$e" | Out-Null}
$pending=$true
$delay=0
$last=Get-Date
Log "Watcher started: $SourcePath"
try{
  while($true){
    $ev=Wait-Event -Timeout 2
    if($ev -and $ev.SourceIdentifier -like 'Mirage_*'){Remove-Event -EventIdentifier $ev.EventIdentifier -ErrorAction SilentlyContinue;$pending=$true;$delay=$DebounceSeconds;$last=Get-Date}
    if($pending -and ((Get-Date)-$last).TotalSeconds -ge $delay){
      try{
        Sync-Once
        $pending=$false
      }catch{
        Log ("Sync error: "+$_.Exception.Message)
        $pending=Test-Path -LiteralPath $marker
        $delay=60
        $last=Get-Date
      }
    }
  }
}finally{
  $w.EnableRaisingEvents=$false;$w.Dispose()
  Get-EventSubscriber | Where-Object {$_.SourceIdentifier -like 'Mirage_*'} | Unregister-Event -Force
  Log 'Watcher stopped'
}
