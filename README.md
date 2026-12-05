# D. Face Watch Lab

Quadrante analogico per Wear OS (OnePlus Watch 3 e altri orologi con Wear OS 4 o successivo), nel formato ufficiale Watch Face Format.

![anteprima](design/anteprima-v10.png)

## Cosa mostra
- Ore, minuti e secondi, con la lancetta dei secondi a scorrimento continuo.
- **Fase lunare** reale nell'apertura in alto.
- **Batteria** a ventaglio a ore 9, con zona rossa sotto il 20%.
- **Giorno della settimana** a ventaglio a ore 3.
- **Passi** nel contatore in basso: un giro completo vale 10.000.
- **Data** indicata dalla lancetta a mezzaluna sulla ghiera blu.
- Schermo sempre acceso: quadrante attenuato, solo ore e minuti.

## Installazione
Scarica l'APK dall'ultima release e installalo sull'orologio con Wear Installer 2 o Bugjaeger, con il debug wireless attivo sull'orologio.

## Come è fatto
- `design/face2.html`: disegno del quadrante su canvas, usato anche per le anteprime.
- `tool/export_assets.py`: esporta i livelli PNG e le loro posizioni (`tool/layout.json`).
- `tool/build_xml.py`: genera `watchface/res/raw/watchface.xml`.
- `tool/simulate.py`: ricompone i livelli come l'orologio, per controllare le rotazioni.
- GitHub Actions valida l'XML con il validatore ufficiale, compila con aapt2 e firma l'APK.

## Limiti
- Il quadrante non si personalizza dal menu dell'orologio: niente scelta di colori o complicazioni.
- La chiave di firma è conservata nella cache di GitHub Actions. Se resta inutilizzata per più di 7 giorni viene rigenerata: in quel caso disinstalla la versione vecchia prima di installare la nuova.
- I quadranti di terze parti consumano più batteria di quelli originali OnePlus.
