param([switch]$Apply)
$ErrorActionPreference = 'Stop'
$workspaceArchive = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$archiveRoot = [IO.Path]::GetFullPath((Join-Path $workspaceArchive 'archivo-historico'))
$archiveSources = @(
    'implementacion_esquema',
    'implementacion_reportes',
    'sesion_chat',
    'output',
    'outputs',
    'levantamiento_web_legacy/capturas',
    'refactorizacion_compensaciones/capturas',
    'refactorizacion_compensaciones/preview',
    'backend/hueso_cash_s_a_bcp_06092026(6).xlsx'
)
$archiveManifest = Join-Path $archiveRoot 'manifiesto.json'
if (Test-Path -LiteralPath $archiveManifest) { throw 'Ya existe un manifiesto: no repetir el traslado.' }
$archiveMoves = @()
$archiveFiles = @()
$archiveLinks = @()
foreach ($archiveRelative in $archiveSources) {
    $archiveSource = [IO.Path]::GetFullPath((Join-Path $workspaceArchive $archiveRelative))
    $archiveDestination = [IO.Path]::GetFullPath((Join-Path $archiveRoot $archiveRelative))
    if (-not $archiveSource.StartsWith($workspaceArchive + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw "Origen fuera del proyecto: $archiveSource" }
    if (-not $archiveDestination.StartsWith($archiveRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw "Destino fuera del archivo: $archiveDestination" }
    if (-not (Test-Path -LiteralPath $archiveSource)) { throw "No existe: $archiveSource" }
    if (Test-Path -LiteralPath $archiveDestination) { throw "Destino ocupado: $archiveDestination" }
    $archiveItem = Get-Item -LiteralPath $archiveSource -Force
    if ($archiveItem.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "No mover enlaces: $archiveSource" }
    $archiveEntries = if ($archiveItem.PSIsContainer) { @(Get-ChildItem -LiteralPath $archiveSource -Recurse -Force) } else { @($archiveItem) }
    foreach ($archiveLink in @($archiveEntries | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint })) {
        if (-not $archiveLink.PSIsContainer -or $archiveLink.LinkType -ne 'Junction' -or $archiveLink.Name -ne 'node_modules') { throw "Enlace no previsto: $($archiveLink.FullName)" }
        # Get-ChildItem no sigue junctions sin -FollowSymlink. Se mueve el enlace
        # como entrada del directorio, sin tocar ni recorrer su destino externo.
        $archiveLinkRelative = [IO.Path]::GetRelativePath($workspaceArchive,$archiveLink.FullName).Replace('\','/')
        $archiveLinks += [pscustomobject]@{origen=$archiveLinkRelative;destino=('archivo-historico/'+$archiveLinkRelative);tipo=$archiveLink.LinkType;target=@($archiveLink.Target)}
    }
    foreach ($archiveFile in @($archiveEntries | Where-Object { -not $_.PSIsContainer })) {
        $archiveFileRelative = [IO.Path]::GetRelativePath($workspaceArchive, $archiveFile.FullName).Replace('\','/')
        $archiveFiles += [pscustomobject]@{ origen=$archiveFileRelative; destino=('archivo-historico/' + $archiveFileRelative); bytes=$archiveFile.Length; sha256=(Get-FileHash -LiteralPath $archiveFile.FullName -Algorithm SHA256).Hash.ToLowerInvariant() }
    }
    $archiveMoves += [pscustomobject]@{ origen=$archiveRelative; destino=('archivo-historico/' + $archiveRelative); absoluteSource=$archiveSource; absoluteDestination=$archiveDestination }
}
$archiveResult = [ordered]@{ fecha='2026-11-12 America/Lima'; aplicado=[bool]$Apply; movimientos=@($archiveMoves | Select-Object origen,destino); archivos=$archiveFiles; enlaces=$archiveLinks; verificados=0 }
if (-not $Apply) {
    [pscustomobject]@{ aplicado=$false; movimientos=$archiveMoves.Count; archivos=$archiveFiles.Count; bytes=($archiveFiles | Measure-Object bytes -Sum).Sum } | ConvertTo-Json
    return
}
New-Item -ItemType Directory -Path $archiveRoot -Force | Out-Null
foreach ($archiveMove in $archiveMoves) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $archiveMove.absoluteDestination) -Force | Out-Null
    Move-Item -LiteralPath $archiveMove.absoluteSource -Destination $archiveMove.absoluteDestination
}
foreach ($archiveFile in $archiveFiles) {
    $archiveCheck = Join-Path $workspaceArchive $archiveFile.destino
    if ((Get-Item -LiteralPath $archiveCheck).Length -ne $archiveFile.bytes -or (Get-FileHash -LiteralPath $archiveCheck -Algorithm SHA256).Hash.ToLowerInvariant() -ne $archiveFile.sha256) { throw "No coincide el contenido archivado: $($archiveFile.destino)" }
    $archiveResult.verificados++
}
foreach ($archiveLink in $archiveLinks) {
    $archiveLinkCheck=Get-Item -LiteralPath (Join-Path $workspaceArchive $archiveLink.destino) -Force
    if ($archiveLinkCheck.LinkType -ne $archiveLink.tipo -or (@($archiveLinkCheck.Target) -join '|') -cne ($archiveLink.target -join '|')) { throw "Cambio el enlace: $($archiveLink.destino)" }
}
$archiveResult | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $archiveManifest -Encoding utf8
[pscustomobject]@{ aplicado=$true; movimientos=$archiveMoves.Count; archivos=$archiveFiles.Count; verificados=$archiveResult.verificados; bytes=($archiveFiles | Measure-Object bytes -Sum).Sum } | ConvertTo-Json
