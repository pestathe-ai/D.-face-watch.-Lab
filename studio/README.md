# D. Face Studio

App Android per creare da soli i quadranti analogici per Wear OS (OnePlus Watch 3 e altri orologi con Wear OS 4 o successivo). Un'app Dom Studio.

## Come si usa
1. Scegli un **modello di partenza** dal pulsante ✨ in alto, oppure parti dal quadrante blu e acciaio.
2. Cambia i componenti nelle sezioni **Quadrante, Ghiera, Indici, Lancette, Contatori**: l'anteprima si aggiorna subito.
3. Premi **Crea quadrante**, scegli nome e posto (1, 2 o 3), poi **Condividi** il file con Wear Installer 2 o Bugjaeger per installarlo sull'orologio.
4. Sull'orologio il quadrante si chiama "D. Face Mio 1" (o 2, 3).

## Novità v0.7
- Nuova finitura **Avventurina**: vetro scuro pieno di brillantini, come un cielo stellato.
- Nuovo elemento **Medaglione** nella modalità libera, con tre soggetti originali: Terra dalla Luna, Costellazione, Pianeta con anelli.

## Novità v0.6
- Quattro nuove lavorazioni del quadrante: Clous de Paris, Côtes de Genève, Fumé e A settori.

## Novità v0.5
- Schermo sempre acceso (AOD) a basso consumo: fondo nero, trattini delle ore e contorni delle lancette (circa l'1,4% dei pixel accesi). Meno batteria e nessun rischio di segnare lo schermo.

## Novità v0.4.1
- Corretto: dopo una modifica l'orologio mostrava ancora il quadrante vecchio. Ora ogni quadrante creato ha un numero di versione nuovo, così Wear OS lo ridisegna.

## Novità v0.4 - modalità libera
- Interruttore **Guidata / Libera** in alto.
- Nella modalità libera ogni pezzo è un elemento: lo tocchi per selezionarlo, lo trascini con un dito, lo ingrandisci e lo ruoti con due dita.
- Aggiungi indici (9 forme, numeri arabi e romani), contatori (fino a 4: batteria, passi, giorno, data, rotondi o a ventaglio), la fase lunare e testi tuoi (4 caratteri, 7 colori).
- Per ogni elemento: dimensione e rotazione con i cursori, spostamento fine con le frecce, duplica, elimina.
- Si parte dal quadrante della modalità guidata; quadrante, ghiera e lancette si scelgono ancora dalle loro schede.
- Le lancette si possono nascondere mentre lavori.

## Novità v0.3
- Cinque nuove forme di lancette classiche: a mela, alpha, a siringa, a freccia, cattedrale.
- Quattro nuove forme di indici: frecce, trapezi, losanghe, doppie barre.

## Novità v0.2
- Il quadrante creato viene salvato in **Download → D Face Studio**, così Wear Installer 2 lo trova con la scelta del file.
- La condivisione mostra più app.
- Nove modelli di partenza per genere: subacqueo, subacqueo blu, aviatore, da campo, cronografo sportivo, elegante oro, elegante salmone, bordeaux 24 ore, blu acciaio.
- Nuovo stile di indici "Aviatore" (triangolo alle 12 e numeri arabi).

## Novità v0.1
- Modalità guidata con libreria di componenti originali negli stili classici: 8 colori di quadrante e 4 finiture (guilloché, soleil, opalino, granulato); ghiere con data, 24 ore, minuti o nessuna; indici a barre, numeri arabi, romani o punti; lancette a foglia, spada, bastone o dauphine; secondi con coda a luna, cerchio o classici; finiture in acciaio, oro o oro rosa.
- Contatori in quattro posizioni: fase lunare reale, batteria, passi, giorno della settimana, data; laterali a ventaglio o rotondi.
- Anteprima dal vivo con la stessa resa realistica del quadrante finale.
- Il file del quadrante viene creato e firmato **sul telefono**, senza internet: la chiave di firma si crea al primo utilizzo e resta sul telefono.
- Tre posti: puoi tenere fino a tre quadranti tuoi installati insieme.

## Come è fatto
- `assets/renderer/`: motore di disegno (JavaScript su canvas) usato sia per l'anteprima sia per i livelli del quadrante e il `watchface.xml` (Watch Face Format v1).
- `template/`: modello di quadrante con i posti per le immagini; GitHub Actions lo compila con aapt2 in tre varianti.
- `lib/apk/`: riscrittura dell'archivio e firma APK v2 in Dart.
- In CI: il motore viene provato in Chromium su quattro configurazioni, gli XML passano il validatore ufficiale di Google, i quadranti creati con il codice dell'app passano `apksigner verify`.

## Limiti
- Le lancette principali restano al centro: devono girare attorno al perno.
- Al massimo 4 contatori e una fase lunare per quadrante.
- I componenti sono originali e ispirati agli stili classici dell'orologeria: non ci sono loghi né design di marchi esistenti.
- Il nome visibile sull'orologio è "D. Face Mio 1/2/3".
- Per installare serve ancora Wear Installer 2 (o un'app simile) con il debug wireless dell'orologio.
