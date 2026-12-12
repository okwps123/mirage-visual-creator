$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$repo=Join-Path $root 'repo'
$source=Join-Path $root 'source'
$remote=Join-Path $root 'remote.git'
$scriptPath=Join-Path $PSScriptRoot 'auto-sync.ps1'
$oldLocal=$env:LOCALAPPDATA
try {
  $env:LOCALAPPDATA=$root
  New-Item -ItemType Directory -Path $source -Force | Out-Null
  git init -q --bare -b main $remote
  git init -q -b main $repo
  git -C $repo config user.name Test
  git -C $repo config user.email test@example.invalid
  git -C $repo remote add origin $remote
  '*.log' | Set-Content (Join-Path $repo '.gitignore')
  git -C $repo add .gitignore
  git -C $repo commit -qm init
  foreach($name in @('cover.md','.env','debug.log','secret.json')){
    'fixture' | Set-Content (Join-Path $source $name)
  }
  $plan=@(& $scriptPath $source $repo -Preview)
  if($plan.Count -ne 1 -or $plan[0] -ne 'cover.md' -or (git -C $repo status --porcelain)){throw 'Bad preview'}
  & $scriptPath $source $repo
  $files=git -C $remote ls-tree --name-only main
  if(($files -join ',') -ne '.gitignore,cover.md'){throw 'Bad remote tree'}
  $before=git -C $repo rev-parse HEAD
  & $scriptPath $source $repo
  if((git -C $repo rev-parse HEAD) -ne $before){throw 'Unexpected commit'}
  $lock=Join-Path $remote 'refs\heads\main.lock'
  $marker=Join-Path $repo '.git\mirage-pending-push'
  'test' | Set-Content $lock
  'updated' | Set-Content (Join-Path $source 'cover.md')
  try { & $scriptPath $source $repo; throw 'Expected rejected push' }
  catch { if($_.Exception.Message -notlike '*pending commit retained*'){throw} }
  finally { Remove-Item -LiteralPath $lock }
  $waiting=git -C $repo rev-parse HEAD
  if(!(Test-Path $marker) -or $waiting -eq $before){throw 'Missing pending record'}
  & $scriptPath $source $repo -Preview
  if((git -C $remote rev-parse main) -ne $before){throw 'Preview retried a push'}
  git -C $repo remote set-url origin (Join-Path $root 'other.git')
  try { & $scriptPath $source $repo; throw 'Accepted a different origin' }
  catch { if($_.Exception.Message -notlike '*differs from HEAD or origin*'){throw} }
  git -C $repo remote set-url origin $remote
  & $scriptPath $source $repo
  if((git -C $remote rev-parse main) -ne $waiting -or (Test-Path $marker)){
    throw 'Retry did not publish the original pending commit'
  }
  Write-Output 'Rejected push, preview, target change and retry checks passed'
  $bad=Join-Path $source 'z-broken.jpg'
  $sibling=Join-Path $source 'a-unrelated.md'
  'new file' | Set-Content $sibling
  [IO.File]::WriteAllBytes($bad,[byte[]](255,216,255,217))
  try {
    & $scriptPath $source $repo
    throw 'Corrupt JPEG accepted'
  } catch {
    if($_.Exception.Message -notlike '*Image preflight failed*'){throw}
  }
  if((git -C $repo status --porcelain) -or (git -C $remote rev-parse main) -ne $waiting){
    throw 'Invalid batch caused partial changes'
  }
  Remove-Item -LiteralPath $bad
  $valid=Join-Path $source 'valid.png'
  $pythonExe=if($env:MIRAGE_PYTHON){$env:MIRAGE_PYTHON}else{'python'}
  & $pythonExe -I -c "import sys; from PIL import Image; Image.new('RGB',(2,2)).save(sys.argv[1])" $valid
  if($LASTEXITCODE -ne 0){throw 'Cannot create PNG fixture'}
  $more=Join-Path $source 'another cover.png'
  Copy-Item -LiteralPath $valid -Destination $more
  $batchPlan=@(& $scriptPath $source $repo -Preview)
  if($batchPlan -notcontains 'another cover.png' -or $batchPlan -notcontains 'valid.png'){
    throw 'Batch preview missing images'
  }
  & $scriptPath $source $repo
  if((git -C $remote ls-tree --name-only main) -notcontains 'valid.png'){throw 'PNG not pushed'}
  Write-Output 'Image preflight, clean rejection and valid PNG recovery passed'
  'local' | Set-Content (Join-Path $repo 'cover.md')
  try { & $scriptPath $source $repo; throw 'Dirty tree accepted' }
  catch { if($_.Exception.Message -notlike '*clean working tree*'){throw} }
  if((Get-Content (Join-Path $repo 'cover.md')) -ne 'local'){throw 'Local change lost'}
  Write-Output 'Preview, filtering, local push, repeat and dirty tree checks passed'
} finally {
  $env:LOCALAPPDATA=$oldLocal
  if((Split-Path -Parent $root) -eq [IO.Path]::GetTempPath().TrimEnd('\','/') -and
     (Split-Path -Leaf $root) -match '^[0-9a-f-]{36}$'){
    Remove-Item -LiteralPath $root -Force -Recurse
  }
}

