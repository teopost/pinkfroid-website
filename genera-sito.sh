#!/usr/bin/env bash
# Compila il sito statico di UN progetto (scaletta): si pubblica un sito alla volta.
# Sorgenti: Progetti/ (scalette, brani, scene), Immagini/ e il motore _motore/visual-modello.html.
# Risultato: la cartella di output (normale: public/) è la radice del sito e contiene solo quello che serve al browser:
#
#   public/index.html                la home page: lo show (motore + impostazioni + elenco immagini)
#   public/Immagini/...              logo e immagini delle cartelle di Immagini (non quelle che iniziano con _)
#   public/Progetti/...              solo le immagini di brani, scene, _standard e _libreria (niente .txt, .pdf)
#
# Uso:
#   ./genera-sito.sh "Solo shader logo variato"   (va bene anche solo-shader-logo-variato)
#   ./genera-sito.sh -o /percorso/uscita "Solo shader"
#   ./genera-sito.sh --pull "Solo shader"         prima scarica gli aggiornamenti del repo (git pull --ff-only)
#   ./genera-sito.sh                              elenca i progetti disponibili
#   ./genera-sito.sh --tutti                      compila TUTTI i progetti, ognuno in visuals/<progetto>
#   ./genera-sito.sh --tutti -o /percorso         ... ognuno in /percorso/<progetto>
#
# Con --tutti le cartelle di progetti che non esistono più vengono tolte (solo se generate da questo script).
#
# La cartella di uscita viene sostituita in un colpo solo a fine generazione: il sito in linea non resta mai a metà.
# Richiede bash 4+, jq, coreutils, find.
set -euo pipefail
shopt -u patsub_replacement 2>/dev/null || true   # bash 5.2: "&" nel testo sostituito non deve essere speciale
export LC_ALL=C.UTF-8

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
BASE="$ROOT/Progetti"
IMG_DIR="$ROOT/Immagini"
MODELLO="$ROOT/_motore/visual-modello.html"
MARCA='<meta name="generato-da" content="genera-sito">'

die(){ echo "ERRORE: $*" >&2; exit 1; }

uso(){
  echo "Uso: $0 [-o cartella-uscita] [--pull] \"<progetto>\""
  echo "     $0 --tutti [-o cartella-base] [--pull]     (tutti i progetti, normale: visuals/<progetto>)"
  echo "Progetti disponibili:"
  elenca_dir "$BASE" | sed 's/^/  /'
}

# sottocartelle (non nascoste, non "_..."), in ordine alfabetico senza distinguere maiuscole
elenca_dir(){
  [[ -d $1 ]] || return 0
  find "$1" -mindepth 1 -maxdepth 1 -type d ! -name '_*' ! -name '.*' -printf '%f\n' | sort -f
}

# immagini dirette di una cartella, in ordine alfabetico
elenca_img(){
  [[ -d $1 ]] || return 0
  find "$1" -mindepth 1 -maxdepth 1 -type f \
    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.gif' -o -iname '*.webp' \) \
    -printf '%f\n' | sort -f
}

# contenuto di un file di testo come stringa JSON (senza BOM; "" se manca)
testo_json(){
  if [[ -f $1 ]]; then sed '1s/^\xEF\xBB\xBF//' -- "$1" | jq -Rs .; else echo '""'; fi
}

# elenco immagini di una cartella come array JSON di nomi
img_json(){ elenca_img "$1" | jq -R . | jq -s -c .; }

# percorso relativo -> URL (ogni pezzo codificato come EscapeDataString)
url(){ jq -rn --arg p "$1" '$p | split("/") | map(@uri) | join("/")'; }

# array JSON dei brani (o delle scene) contenuti in una cartella
#   $1 cartella  $2 percorso relativo  $3 file di impostazioni (brano.txt / scena.txt)
brani_json(){
  local dir=$1 rel=$2 file=${3:-brano.txt} nome
  {
    while IFS= read -r nome; do
      jq -n -c --arg cartella "$nome" --arg percorso "$rel/$nome" \
        --argjson config "$(testo_json "$dir/$nome/$file")" \
        --argjson immagini "$(img_json "$dir/$nome")" \
        '{cartella:$cartella, percorso:$percorso, config:$config, immagini:$immagini}'
    done < <(elenca_dir "$dir")
  } | jq -s -c .
}

# JSON sicuro dentro <script>: niente "<" letterali (né "</script>" né "<!--")
js(){ sed 's/</\\u003c/g'; }


# copia le immagini di una cartella (solo quelle) nella stessa posizione sotto l'uscita
copia_img(){
  local src=$1 rel=$2 f
  while IFS= read -r f; do
    mkdir -p -- "$TMP/$rel"
    cp -p -- "$src/$f" "$TMP/$rel/$f"
  done < <(elenca_img "$src")
}

# copia le immagini di tutte le sottocartelle brano/scena di una cartella
copia_img_brani(){
  local dir=$1 rel=$2 nome
  while IFS= read -r nome; do copia_img "$dir/$nome" "$rel/$nome"; done < <(elenca_dir "$dir")
}

# ---- argomenti ----
OUT=''; PULL=0; PROGETTO=''; TUTTI=0
while (($#)); do
  case $1 in
    -o|--uscita) [[ $# -ge 2 ]] || die "-o vuole una cartella"; OUT=$2; shift 2 ;;
    --pull) PULL=1; shift ;;
    -a|--tutti) TUTTI=1; shift ;;
    -h|--help) uso; exit 0 ;;
    -*) die "opzione sconosciuta: $1" ;;
    *) [[ -z $PROGETTO ]] || die "un progetto alla volta"; PROGETTO=$1; shift ;;
  esac
done
command -v jq >/dev/null || die "manca jq (apt install jq)"
[[ -f $MODELLO ]] || die "manca il motore: $MODELLO"

if ((PULL)); then
  echo "Aggiorno il repository..."
  git -C "$ROOT" pull --ff-only
fi

# ---- tutti i progetti: ognuno nella sua cartella sotto la cartella base ----
if ((TUTTI)); then
  [[ -z $PROGETTO ]] || die "con --tutti non si indica un progetto"
  BASEOUT=$(realpath -m -- "${OUT:-$ROOT/visuals}")
  case $BASEOUT in "$ROOT"|"$ROOT/Progetti"*|"$ROOT/Immagini"*|"$ROOT/_motore"*|"$ROOT/public"*|/) die "cartella base non valida: $BASEOUT" ;; esac
  mkdir -p -- "$BASEOUT"
  mapfile -t PROGETTI < <(elenca_dir "$BASE")
  ((${#PROGETTI[@]})) || die "nessun progetto in $BASE"
  for p in "${PROGETTI[@]}"; do "$ROOT/genera-sito.sh" -o "$BASEOUT/$p" "$p"; done
  # toglie i siti di progetti eliminati (solo cartelle che contengono un sito generato da qui)
  while IFS= read -r d; do
    printf '%s\n' "${PROGETTI[@]}" | grep -Fxq -- "$d" && continue
    if [[ -f $BASEOUT/$d/index.html ]] && grep -q 'name="generato-da"' "$BASEOUT/$d/index.html"; then
      rm -rf -- "${BASEOUT:?}/$d"; echo "Tolto: $d (progetto non più presente)"
    fi
  done < <(find "$BASEOUT" -mindepth 1 -maxdepth 1 -type d -printf '%f\n')
  echo "Tutti i progetti (${#PROGETTI[@]}) sono in $BASEOUT"
  exit 0
fi

if [[ -z $PROGETTO ]]; then uso; exit 1; fi
OUT=${OUT:-$ROOT/public}

# il progetto si può indicare col nome della cartella o con quello del file (spazi -> trattini)
slug(){ local s; s=$(sed -E 's/[[:space:]]+/-/g; s/[\\/:*?"<>|]//g' <<<"$1"); printf '%s' "${s,,}"; }
NOME=''
while IFS= read -r d; do
  if [[ $d == "$PROGETTO" || $(slug "$d") == "$(slug "$PROGETTO")" ]]; then NOME=$d; break; fi
done < <(elenca_dir "$BASE")
[[ -n $NOME ]] || { echo "Progetto non trovato: $PROGETTO" >&2; uso >&2; exit 1; }
PDIR="$BASE/$NOME"

OUT=$(realpath -m -- "$OUT")
case $OUT in "$ROOT"|"$ROOT/Progetti"*|"$ROOT/Immagini"*|"$ROOT/_motore"*|/) die "cartella di uscita non valida: $OUT" ;; esac
TMP="$OUT.tmp-$$"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p -- "$TMP"

echo "Genero il sito di \"$NOME\" in $OUT"

# ---- immagini dello show ----
IMMAGINI='[]'; TELEFILM='[]'; NPUB=0; NTV=0
while IFS= read -r d; do
  n=0; pub=(); tv=()
  while IFS= read -r f; do
    src=$(url "Immagini/$d/$f")
    if [[ ${d,,} == *telefilm* ]]; then
      tv+=("$(jq -n -c --arg s "$src" '{src:$s}')")
    else
      bw=false; [[ ${f,,} == radiocorriere* ]] && bw=true
      pub+=("$(jq -n -c --arg s "$src" --argjson bw "$bw" '{src:$s, bw:$bw}')")
    fi
    n=$((n+1))
  done < <(elenca_img "$IMG_DIR/$d")
  if [[ ${d,,} == *telefilm* ]]; then
    ((${#tv[@]})) && TELEFILM=$(jq -c -n --argjson a "$TELEFILM" '$a + [inputs]' < <(printf '%s\n' "${tv[@]}"))
    NTV=$((NTV+n)); tipo=telefilm
  else
    ((${#pub[@]})) && IMMAGINI=$(jq -c -n --argjson a "$IMMAGINI" '$a + [inputs]' < <(printf '%s\n' "${pub[@]}"))
    NPUB=$((NPUB+n)); tipo=pubblicita
  fi
  copia_img "$IMG_DIR/$d" "Immagini/$d"
  echo "  Immagini/$d: $n $tipo"
done < <(elenca_dir "$IMG_DIR")
copia_img "$IMG_DIR" "Immagini"          # logo (ed eventuali altre immagini sciolte)

# ---- parti comuni ----
STANDARD=$(jq -n -c --argjson config "$(testo_json "$BASE/_standard/brano.txt")" \
  --argjson immagini "$(img_json "$BASE/_standard")" \
  '{config:$config, immagini:$immagini, percorso:"Progetti/_standard"}')
LIBRERIA=$(brani_json "$BASE/_libreria" "Progetti/_libreria")
SCENE_COMUNI=$(brani_json "$BASE/_scene" "Progetti/_scene" scena.txt)
copia_img "$BASE/_standard" "Progetti/_standard"
copia_img_brani "$BASE/_libreria" "Progetti/_libreria"
copia_img_brani "$BASE/_scene" "Progetti/_scene"

# ---- il progetto ----
BRANI=$(brani_json "$PDIR" "Progetti/$NOME")
SCENE=$(brani_json "$PDIR/_scene" "Progetti/$NOME/_scene" scena.txt)
PROG=$(jq -n -c --arg cartella "$NOME" --argjson config "$(testo_json "$PDIR/scaletta.txt")" \
  --argjson brani "$BRANI" --argjson scene "$SCENE" \
  '[{cartella:$cartella, config:$config, brani:$brani, scene:$scene}]')
copia_img_brani "$PDIR" "Progetti/$NOME"
copia_img_brani "$PDIR/_scene" "Progetti/$NOME/_scene"

DATI="<script>
window.IMMAGINI = $(js <<<"$IMMAGINI");
window.TELEFILM = $(js <<<"$TELEFILM");
window.SCALETTE = $(js <<<"$PROG");
window.SCALETTE_STANDARD = $(js <<<"$STANDARD");
window.SCALETTE_LIBRERIA = $(js <<<"$LIBRERIA");
window.SCALETTE_SCENE = $(js <<<"$SCENE_COMUNI");
</script>"

TPL=$(<"$MODELLO")
grep -q '<!--DATI-->' <<<"$TPL" || die "nel modello manca il segnaposto <!--DATI-->"
HTML=${TPL/'<!--DATI-->'/"$DATI"}
HTML=${HTML/'<!--MARCA-->'/"$MARCA"}
printf '%s\n' "$HTML" > "$TMP/index.html"

# ---- sostituisce la cartella di uscita in un colpo solo ----
chmod -R a+rX -- "$TMP"
if [[ -e $OUT ]]; then
  [[ -f $OUT/index.html ]] && grep -q 'name="generato-da"' "$OUT/index.html" \
    || die "$OUT esiste e non sembra un sito generato da qui: non lo tocco"
  mv -- "$OUT" "$OUT.old-$$"
  mv -- "$TMP" "$OUT"
  rm -rf -- "$OUT.old-$$"
else
  mv -- "$TMP" "$OUT"
fi
trap - EXIT

NB=$(jq length <<<"$BRANI"); NS=$(jq length <<<"$SCENE")
echo "Fatto: $OUT/index.html  ($NB cartelle brano, $NS scene, $NPUB pubblicita', $NTV telefilm, $(du -sh -- "$OUT" | cut -f1))"
