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

