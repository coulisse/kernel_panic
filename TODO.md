# 🚀 Kernel_panic TODO

## 🔴 PRIORITÀ ALTA (Bug & Core)
- [X] a volte i nemici sono intrappolati in sacche e non sono raggiungibili
- [X] Sistemare collisioni proiettili/muri
- [X] Verificare che il game over si attivi correttamente
- [X] Bilanciare la velocità dei nemici rispetto alla rotazione player
- [X] evitare che il player rimanga intrappolato in una sacca
- [X] se i nemici spawnati sono troppo pochi, riprovare
- [X] fare scomparire le monete dopo un po' 	
- [ ] aggiungere negozio
	- ( ) acquisto radar per mini mappa
	- ( ) velocità
	- ( ) frenata
	- ( ) guidabilità
	- ( ) diversi tipi di proiettili
	
## 🟡 PRIORITÀ MEDIA (Feature)
- [X] Aggiungere contatore nemici a schermo (UI)
- [X] gestire sprites non generati proceduralmente
- [ ] aggiungere power up, bonus ecc...
- [ ] passare da un livello ad un altro generando una progressione di:
	- complessità di livelli
	- variazioni grafiche 
	- complessita di nemici
- [X] modificare collisioni con bordi (fisica astronave + vibrazione bordo)
- [ ] grafica
	- ( ) sfondi
	- ( ) player
	- ( ) proiettili
	- ( ) nemici
- [X] nemici: gestire resistenza (in base al danno causato dal proiettile)
- [X] nemici: gestire nemici che sparano
- [ ] nemici: gestire traiettorie di ricerca diverse in base alla tipologia di nemico
- [ ] nemici: non devono sparare contro un muro quando sono a ridosso del muro stesso
- [X] evitare che i nemici sembrino scemi quando sono vicini ai muri... se sta incastrato fargli prendere altra direzione
- [X] non visualizzare l'area di gioco  mentre si sta facendo lo spawn dei nemici: - [ ] quando si fa lo spawn continuare a mostrare la barra di caricamento
- [X] i nemici sparano tutti assieme. Devono essere random
- [X] il return su settings da menu principale, non torna al menu principale

## 🟢 PRIORITÀ BASSA (Polishing)
- [ ] variare musica di sottofondo
- [X] Creare un menu iniziale "Start Game"
- [ ] Migliorare l'estetica dei proiettili
- [X] aggiugnere minimappa
- [X] Creare onda d'urto per l'esplosione dei nemici
- [X] aggiungere videata con opzioni (es musica, volume)
- [X] Verificare risoluzione
- [X] quando si preme esc durante il gioco, proporre Settings o Quit
- [ ] splash screen iniziale con titolo (anche sulla videata di start)
- [ ] evitare la croce centrale nella creazione della scena
- [ ] effetti shake
- [ ] esplosioni
- [ ] audio su fine livello
- [ ] audio su vittoria
- [ ] audio su game over
- [ ] introdurre boss ogni 10 livelli (con scheramata a sé stante)
- [ ] Implementare un sistema di punteggio
- [ ] aumentare sensazione di pericolo quando s è colpiti
- [ ] introdurre portali che si aprono quando si arriva ad una percentuale tra il 65% e 85% dei nemici distrutti
- [ ] generare gli sfondi proceduralmente?
- [ ] anziché un bordo con le stelle, fare qualcosa che ricordi l'informatica






************************************************************************************
TODO: SHOP 
************************************************************************************
Ho la necessità di sviluppare un sistema di negozio per il gioco.
- Astronave al centro
- Slot ai 4 lati dell'astronave
- magazzino con items  laterale a destra
- se prendo dall'inventarioo e trascino su astronave acquisto;
- se lo trasicno su uno slot occupato non posso acquistare
- se trascino da slot a magazzino vendo a metà prezzo
- Quando vendo l'arma il prezzo è la  metà del suo valore complessivo, compresi i powerup
- ogni volta che compro o che vendo deve essere richiesta una conferma
- in alto in centro devono essereci i crediti disponibili espressi  in valluta [ kb ]
- in basso a destra ci deve essere il pulsante di "return" per tornare al gioco
- ogni arma ha un fire rate che può essere incrementato  fino a n volte  e ogni incremento ha un costo
- ogni arma ha un damage (cioè i danni che può infliggere)  che può essere incrementato  fino a n volte e ogni incremento ha un costo
- di fianco ad ogni slot  di arma avrò un più sul power up che sul fire rate e quando lo premo acquisto, ma il tutto deve stare in una capacità energetica massima (quindi occore bilanciare tra rate e potenza)
- ci deve essere anche la possibilità di acquistare oggetti /  funzionalità non rivendibili che sono: velocità astronave, scudo, mappa (eventualmente ma in seguito un drone di supporto)
- Quindi gli oggetti (items) dovranno essere catalogati come weapon oppure utility e non occuperanno uno dei 4 slot, ma verranno depositati in un corey system
- La vita non è aquistabile... magari durante il gioco ci potrà essere questo bonus
- L'oggetto Player, dovrà quindi avere ad esso collegato tutte  queste informazioni

Gli oggetti acquistabili sono tutti quelli presenti come *.tres in res://scenes/items/buyable/ e devono essere caricati dinamicamente
Per ora non modificare ancora il player o altre dinamiche di gioco, ma concentrati solamente sulla scena del negozio sapendo che successivamente si dovrà modificare anche il resto del gioco, ma te lo dirò io; tutti gli oggetti o variabili devono essere in inglese.
