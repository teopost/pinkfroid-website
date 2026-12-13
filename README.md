# Pink Froid – visual psichedelici anni 80/90

Visual per maxischermo per i concerti dei **Pink Froid**, cover band anni 80 e 90:
sfondi psichedelici in WebGL (plasma, synthwave, wireframe, laser, frattali, mandala, tunnel 3D…),
locandine e pubblicità d'epoca, telefilm dentro televisori anni 80, logo della band e scalette per serata.

Il progetto è un piccolo **generatore di siti statici**: dalle sorgenti si compila lo show di **un** progetto
(scaletta) alla volta, in una cartella che è la radice del sito da pubblicare.

## Compilare il sito

```bash
./genera-sito.sh                            # elenca i progetti disponibili
./genera-sito.sh "Solo shader"              # compila il progetto in public/
```

Il risultato è in `public/`, che è la radice del sito:

```
public/
  index.html        la home page: lo show completo
  Immagini/...      logo, pubblicità e telefilm
  Progetti/...      solo le immagini di brani e scene (niente .txt né altri file)
```

Va bene anche il nome del progetto con i trattini (`solo-shader`). Altre opzioni:

- `-o <cartella>` compila in un'altra cartella invece di `public/`;
- `--pull` prima di compilare aggiorna il repository (`git pull --ff-only`);
- `--tutti` compila **tutti** i progetti, ognuno in `visuals/<progetto>` (con `-o` in un'altra cartella base);
  toglie le cartelle dei progetti eliminati. `visuals/` non sta nel repository.

`public/` viene sostituita tutta in una volta a fine compilazione (mai a metà) e non sta nel repository.
Serve `jq` (`apt install jq`); su Windows si usa da WSL.

## Usare lo show

Apri `public/index.html` in Chrome o Edge (dal sito pubblicato oppure direttamente dal disco o da una chiavetta USB:
funziona anche offline) e premi **F** per lo schermo intero.
Un tasto qualsiasi fa partire lo show; **→ / Pag giù / Invio** passa al brano successivo, **H** mostra tutti i tasti.

## Sorgenti

- `Progetti/` – un progetto (scaletta) per cartella, con brani e scene descritti in file di testo.
  Tutte le opzioni sono spiegate in [`Progetti/LEGGIMI.txt`](Progetti/LEGGIMI.txt).
- `Immagini/` – le immagini dello show (le cartelle con "telefilm" nel nome vanno nei televisori).
- `_motore/visual-modello.html` – il motore dello show: `genera-sito.sh` ci inserisce impostazioni ed elenco immagini.
- `_Assets/` – materiale di partenza (originali delle immagini, loghi): non finisce nel sito.

Le immagini d'epoca (Radiocorriere, pubblicità, locandine di telefilm) appartengono ai rispettivi titolari dei diritti.
