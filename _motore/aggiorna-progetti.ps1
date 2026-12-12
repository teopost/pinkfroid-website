# Rigenera gli show: per ogni cartella in "Progetti" crea nella cartella principale un file
# visual-<progetto>.html, completo di impostazioni ed elenco immagini.
# Si lancia con doppio clic su aggiorna-progetti.bat, dopo ogni modifica a progetti o immagini.
#   Progetti\<nome>      un progetto (scaletta); le cartelle che iniziano con _ non sono progetti
#   Progetti\_standard   impostazioni (brano.txt) e immagini di base per tutti i brani
#   Progetti\_libreria   brani configurati una volta e usabili in qualsiasi progetto
#   Progetti\_scene      scene (scena.txt) usabili in qualsiasi progetto; <progetto>\_scene per quelle di uno solo
#   Immagini\<cartella>  immagini dello show: se il nome della cartella contiene "telefilm" vanno nei televisori,
#                        altrimenti sono pubblicita'. Le cartelle che iniziano con _ vengono ignorate.
$ErrorActionPreference = 'Stop'
$motore = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $motore
$base = Join-Path $root 'Progetti'
$imgDir = Join-Path $root 'Immagini'
$modello = Join-Path $motore 'visual-modello.html'
$MARCA = '<meta name="generato-da" content="aggiorna-progetti">'
$imgExt = '.jpg','.jpeg','.png','.gif','.webp'
$utf8 = New-Object Text.UTF8Encoding $false

function Read-Text($path){
  if(Test-Path -LiteralPath $path){ return [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8) } else { return '' }
}
function Get-Images($dir){
  return ,@(Get-ChildItem -LiteralPath $dir -File | Where-Object { $imgExt -contains $_.Extension.ToLower() } |
           Sort-Object Name | ForEach-Object { $_.Name })
}
function Get-Brani($dir, $rel, $file = 'brano.txt'){
  $out = @()
  if(-not (Test-Path -LiteralPath $dir)){ return ,$out }
  foreach($bd in Get-ChildItem -LiteralPath $dir -Directory | Where-Object { $_.Name -notlike '_*' } | Sort-Object Name){
    $out += [ordered]@{ cartella = $bd.Name; percorso = "$rel/$($bd.Name)"
                        config = (Read-Text (Join-Path $bd.FullName $file)); immagini = (Get-Images $bd.FullName) }
  }
  return ,$out
}
function Url($p){ return (($p -split '/') | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/' }
function Js($obj, $depth = 6){
  # JSON sicuro dentro <script>: "</" non deve chiudere il tag
  return (ConvertTo-Json -InputObject $obj -Depth $depth -Compress).Replace('</', '<\/')
}

if(-not (Test-Path -LiteralPath $modello)){ throw "Manca il motore: $modello" }

# ---- immagini ----
$pubblicita = @(); $telefilm = @()
if(Test-Path -LiteralPath $imgDir){
  foreach($d in Get-ChildItem -LiteralPath $imgDir -Directory | Where-Object { $_.Name -notlike '_*' } | Sort-Object Name){
    $isTv = $d.Name -match '(?i)telefilm'
    $n = 0
    foreach($f in (Get-Images $d.FullName)){
      $src = Url "Immagini/$($d.Name)/$f"
      if($isTv){ $telefilm += [ordered]@{ src = $src } }
      else { $pubblicita += [ordered]@{ src = $src; bw = ($f -like 'radiocorriere*') } }
      $n++
    }
    Write-Host ("  Immagini\{0}: {1} {2}" -f $d.Name, $n, $(if($isTv){'telefilm'}else{'pubblicita'}))
  }
}

# ---- parti comuni a tutti i progetti ----
$standard = [ordered]@{ config = ''; immagini = @(); percorso = 'Progetti/_standard' }
$libreria = @(); $sceneComuni = @()
if(Test-Path -LiteralPath $base){
  $std = Join-Path $base '_standard'
  if(Test-Path -LiteralPath $std){ $standard.config = Read-Text (Join-Path $std 'brano.txt'); $standard.immagini = Get-Images $std }
  $libreria = Get-Brani (Join-Path $base '_libreria') 'Progetti/_libreria'
  $sceneComuni = Get-Brani (Join-Path $base '_scene') 'Progetti/_scene' 'scena.txt'
}

# ---- un file visual-<progetto>.html per ogni progetto ----
$tpl = Read-Text $modello
$fatti = @()
if(Test-Path -LiteralPath $base){
  foreach($sd in Get-ChildItem -LiteralPath $base -Directory | Where-Object { $_.Name -notlike '_*' } | Sort-Object Name){
    $progetto = [ordered]@{
      cartella = $sd.Name
      config = (Read-Text (Join-Path $sd.FullName 'scaletta.txt'))
      brani = (Get-Brani $sd.FullName "Progetti/$($sd.Name)")
      scene = (Get-Brani (Join-Path $sd.FullName '_scene') "Progetti/$($sd.Name)/_scene" 'scena.txt')
    }
    $dati = "<script>`r`n" +
      "window.IMMAGINI = $(Js @($pubblicita));`r`n" +
      "window.TELEFILM = $(Js @($telefilm));`r`n" +
      "window.SCALETTE = $(Js @($progetto) 7);`r`n" +
      "window.SCALETTE_STANDARD = $(Js $standard);`r`n" +
      "window.SCALETTE_LIBRERIA = $(Js @($libreria));`r`n" +
      "window.SCALETTE_SCENE = $(Js @($sceneComuni));`r`n" +
      "</script>"
    $titolo = [Net.WebUtility]::HtmlEncode("Pink Froid - $($sd.Name)")
    $html = $tpl.Replace('<!--DATI-->', $dati).Replace('<!--MARCA-->', $MARCA).Replace('<title>RETRO VISUALS 80/90</title>', "<title>$titolo</title>")
    $nome = 'visual-' + (($sd.Name -replace '\s+', '-') -replace '[\\/:*?"<>|]', '') + '.html'
    [IO.File]::WriteAllText((Join-Path $root $nome), $html, $utf8)
    $fatti += $nome
    Write-Host ("  {0}  ({1} cartelle brano, {2} scene)" -f $nome, $progetto.brani.Count, $progetto.scene.Count)
  }
}

# ---- toglie i visual-*.html generati in passato per progetti che non esistono piu' ----
foreach($f in Get-ChildItem -LiteralPath $root -File -Filter 'visual-*.html'){
  if($fatti -contains $f.Name){ continue }
  if((Read-Text $f.FullName).Contains($MARCA)){ Remove-Item -LiteralPath $f.FullName; Write-Host "  tolto $($f.Name) (progetto non piu' presente)" }
}
Write-Host ("Fatto: {0} show, {1} pubblicita', {2} telefilm." -f $fatti.Count, $pubblicita.Count, $telefilm.Count)
