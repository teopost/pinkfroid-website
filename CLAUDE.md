# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Visual psichedeliche per i concerti dei **Pink Froid** (cover band anni 80/90), proiettate sul maxischermo durante la
live. Tutto il progetto, testi e commenti compresi, è in italiano. Non ci sono build system, test né linter: è un
generatore di siti statici in bash più un motore HTML/JS/WebGL a file unico.

## Comandi

Su questo PC Git Bash non ha `jq`: eseguire lo script da **WSL** (lì c'è).

```bash
wsl bash -c 'cd /mnt/c/work/pinkfroid-website && ./genera-sito.sh'                        # elenca i progetti
wsl bash -c 'cd /mnt/c/work/pinkfroid-website && ./genera-sito.sh "Solo shader"'          # compila in public/
wsl bash -c 'cd /mnt/c/work/pinkfroid-website && ./genera-sito.sh -o /percorso "Nerd"'    # compila altrove
```

- Si compila **un progetto alla volta**; nome della cartella o slug (`palatombolone-2026-v2`). `--pull` fa prima `git pull --ff-only`.
- Lo script scrive in `<uscita>.tmp-PID` e poi sostituisce l'uscita in un colpo solo. Rifiuta di sovrascrivere una
  cartella che non contiene `<meta name="generato-da">`.
- Per provare: aprire `public/index.html` (da `file://`) in Chrome, premere un tasto per partire e **H** per l'aiuto.
  **D** mostra il pannello di debug (sfondo, coreografia, logo, fps, qualità shader).
- Fine riga (`.gitattributes`): `*.txt` CRLF, `*.sh` LF. `_motore/visual-modello.html` è CRLF: le modifiche
  devono restare CRLF.

## Architettura

**Flusso:** `Progetti/` + `Immagini/` + `_motore/visual-modello.html` → `genera-sito.sh` → `public/index.html` + immagini.

- `genera-sito.sh` **non interpreta** le impostazioni. Raccoglie in JSON il testo grezzo di `scaletta.txt`,
  `brano.txt` e `scena.txt` e gli elenchi delle immagini, poi li inserisce nel modello al posto di `<!--DATI-->` come
  `window.SCALETTE`, `SCALETTE_STANDARD`, `SCALETTE_LIBRERIA`, `SCALETTE_SCENE`, `IMMAGINI` e `TELEFILM`.
  Copia solo le immagini, niente `.txt`.
  Le sottocartelle di `Immagini/` con "telefilm" nel nome vanno nei televisori, le altre sono pubblicità.
  Le cartelle che iniziano con `_` sono escluse dagli elenchi.
- **Tutta la logica è nel motore** (`_motore/visual-modello.html`, ~1700 righe, un solo `<script>`), a sezioni:
  1. **Shader** (`<script type="x-shader">`): `fsScene` contiene le 23 funzioni scena e `scene(id)`; `fsPost` fa la
     post-produzione (scanline, aberrazione, viraggio, linea) e **mescola le texture per le dissolvenze**.
     Ogni sfondo è compilato come **programma separato** (`#define SCENA n` iniettato dal JS) con
     `KHR_parallel_shader_compile`. Una dissolvenza avanza solo quando lo sfondo di arrivo è compilato (`scenaPronta`).
     Ci sono tre texture/FBO: attuale, arrivo, terzo (cambio arrivato durante una dissolvenza).
     La qualità è adattiva (`adattaQualita`): se gli fps calano si riduce la risoluzione della scena (max 1280px).
  2. **Locandine**: le coreografie in `MODES` (fluttuanti, tunnel, protagonista, nastro, pioggia, videowall, televisori)
     sono animazioni Web Animations API su `<img>`, gestite da un `setInterval` con fasi run/pause.
  3. **Logo**: entrate e uscite in `LOGO_IN` e `LOGO_OUT`, combinate in `showLogo()`. Tutti i fotogrammi usano la
     stessa lista di trasformazioni (`LT`), così le rotazioni ampie si interpolano davvero.
     Il bagliore è precalcolato in un canvas (`cuociBagliore`).
  4. **Scalette**: `buildScaletta()` legge i `.txt` (`parseConf`: `chiave: valore`, `#` commento) e produce gli
     `steps`. `goStep()` applica un brano. Precedenza: `_standard` < scena < bpm nell'elenco < `brano.txt` del brano.
  5. **Comandi**: tastiera (`keydown`), tocco/gesti, microfono (`AnalyserNode` → `beat`, che anima tutto).
- **Aggiungere un'impostazione di brano**: va inserita in `KNOWN` (altrimenti viene segnalata come sconosciuta),
  letta in `buildScaletta` (avvisi con `w(...)`) e applicata in `goStep`. Va poi documentata in `Progetti/LEGGIMI.txt`
  e mostrata in `aggiornaDebug` se utile. Il valore predefinito deve lasciare invariati i progetti esistenti.
- **Aggiungere uno sfondo**: funzione GLSL in `fsScene`, ramo in `scene()`, nome in `NAMES` (il nome serve anche per
  `sfondi:` nei `.txt`, cercato per sottostringa normalizzata) e indice in `ERA80` o `ERA90`.
  Volendo, una cartella in `Progetti/_scene`.
- Formato e opzioni dei file di progetto (`scaletta.txt` con `brani:` / `scena:`, `_scene`, `_standard`, `_libreria`,
  pause, `fine: nessuno` per lo show continuo) sono spiegati per l'utente in `Progetti/LEGGIMI.txt`: leggerlo prima di
  modificare un progetto.
- `_Assets/` è materiale grezzo (originali, fonti) e non finisce nel sito. `Progetti/_modello brano` è solo un modello da copiare.

## Prestazioni (lezioni imparate)

Lo show gira spesso su PC con GPU integrata (provato su Intel Iris Xe), da `file://`, per ore.
- Non riunire gli sfondi in un unico shader: su Windows/ANGLE la compilazione richiedeva ~20 s nel processo GPU e
  bloccava tutto Chrome al refresh senza cache.
- Niente `filter` CSS sfocati (`drop-shadow`, `blur`) su elementi animati in scala: precalcolarli in un canvas.
- Per misurare, usare un Chrome separato (`--user-data-dir` temporaneo, `--remote-debugging-port`) pilotato via CDP con
  Node 25 (`WebSocket` nativo). Misurare gli intervalli di `requestAnimationFrame` e il tempo GPU con
  `EXT_disjoint_timer_query_webgl2`. Non usare il Chrome dell'utente.

## Chiavetta per la live

La chiavetta serve per proiettare lo show **durante il concerto**: il PC collegato al proiettore apre `index.html` con
doppio clic, **senza Internet e senza server**. Quindi ogni sito sulla chiavetta deve essere completo e indipendente,
e va provato prima della serata.

```
<unità rimovibile, oggi D:>\Pink Froid Visuals\
  LEGGIMI.txt                         per chi la usa: elenco progetti, tasti utili (UTF-8, CRLF)
  <Progetto>\                         un sito completo per OGNI progetto (index.html, Immagini\, Progetti\)
  sorgenti-pinkfroid-website.tar.gz   sorgenti per rigenerare i siti su Linux
```

Sulla chiavetta ci sono anche file personali: **non toccare niente fuori da `Pink Froid Visuals`**.

Procedura:
1. **Committare prima**, così siti e archivio corrispondono a un commit preciso.
2. Trovare la chiavetta: `Get-Volume` → unità `Removable` che contiene `Pink Froid Visuals`. Se non c'è, chiedere.
3. Generare **tutti** i progetti (elenco da `./genera-sito.sh` senza argomenti, così entrano anche i nuovi) in una
   cartella temporanea, non in `public/`, con `-o "<tmp>/<progetto>"`. Ogni progetto deve chiudersi con `Fatto: ...`.
4. Copiare con `robocopy "<tmp>\<p>" "<chiavetta>\Pink Froid Visuals\<p>" /MIR`, **una cartella progetto alla volta**:
   mai `/MIR` su `Pink Froid Visuals` o sulla radice. Codici robocopy 0-7 = successo (1 = file copiati).
   Per un progetto eliminato dal repo, chiedere prima di cancellarne la cartella.
5. Archivio sorgenti: contiene `compose.yaml`, `nginx.conf` e `.env` (solo `LAN_IP`), che vengono dal server di
   pinkfroid.it e **non sono nel repo**, quindi vanno conservati. Estrarre il vecchio archivio in una cartella
   temporanea, sovrascriverci `git archive --format=tar HEAD`, ricomprimere con `tar czf … -C <dir> .` e copiare.
6. `LEGGIMI.txt` della chiavetta: aggiornare la data in prima riga e l'elenco dei progetti, con una riga per i nuovi.
   Show continuo è il progetto pubblicato su pinkfroid.it.
7. Verificare che gli md5 dei file di ogni progetto sulla chiavetta coincidano con quelli generati, archivio compreso.
8. Riferire i progetti aggiornati o aggiunti e il commit. Il sito online pinkfroid.it **non** si aggiorna da qui.

Da ricordare per la live: Chrome o Edge (WebGL2). **M** attiva il microfono: premerlo nella schermata iniziale,
prima dello schermo intero. **F** schermo intero, **L** logo subito, **K** logo on/off, **B** nero.
