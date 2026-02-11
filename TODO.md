# 🚀 Kernel_panic TODO

## 🔴 PRIORITÀ ALTA (Bug & Core)
- [X] a volte i nemici sono intrappolati in sacche e non sono raggiungibili
- [X] Sistemare collisioni proiettili/muri
- [X] Verificare che il game over si attivi correttamente
- [X] Bilanciare la velocità dei nemici rispetto alla rotazione player
- [X] evitare che il player rimanga intrappolato in una sacca
- [X] se i nemici spawnati sono troppo pochi, riprovare
- [X] fare scomparire le monete dopo un po' 	
- [X] aggiungere negozio
- [X] usare gli item core nel player, sostituendoli alle attuali variabili
- [X] aggiungere la proprietà sound nell'arma
- [ ] definire tutte le armi e proiettili (per questi ultimi definire una bullet_scene, perché altrimenti usa la fallback_bullet scene)
- [ ] getire meglio il passaggio tra un livello e l'altro
- [X] aggiungere un portale quando si arriva al 75% dei nemici distrutti. Se non lo si raggiunge entro un determinato tempo (timer e beep, o audio alarm) allora i nemici rimanenti raddoppiano velocità e damage  di collisione e proiettili e anche range per individuare il player

## 🟡 PRIORITÀ MEDIA (Feature)
- [X] Aggiungere contatore nemici a schermo (UI)
- [X] gestire sprites non generati proceduralmente
- [ ] generare gli sfondi proceduralmente?
- [X] aggiungere suono di esplosione dei nemici (collegarlo alla scena explosion e in modo random)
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
- [X] il player può girare solo se c'è un minimo di velocità
- [ ] aggiungere credits sulla pagina iniziale
- [ ] dare bonus quando si entra nel gate
- [ ] torrette che sparano ?

## 🟢 PRIORITÀ BASSA (Polishing)
- [X] variare musica di sottofondo
- [X] Creare un menu iniziale "Start Game"
- [ ] Migliorare l'estetica dei proiettili
- [X] aggiugnere minimappa
- [X] Creare onda d'urto per l'esplosione dei nemici
- [X] aggiungere videata con opzioni (es musica, volume)
- [X] Verificare risoluzione
- [X] quando si preme esc durante il gioco, proporre Settings o Quit
- [ ] splash screen iniziale con titolo (anche sulla videata di start)
- [X] evitare la croce centrale nella creazione della scena
- [X] effetto shake se il player è  coplito da un colpo che infligge danno N, dove N è definito in custom/general/shake_hit_level
- [X] esplosioni
- [ ] audio su fine livello
- [ ] audio su vittoria
- [ ] audio su game over
- [ ] introdurre boss ogni 10 livelli (con scheramata a sé stante)
- [ ] Implementare un sistema di punteggio
- [X] aumentare sensazione di pericolo quando s è colpiti
- [ ] anziché un bordo con le stelle, fare qualcosa che ricordi l'informatica  (porte logiche)
- [ ] aggiungere il suono sul click dei vari tasti (es  monete nel negozio)
- [ ] togliere eccessivi controlli di sicurezza su oggetti presenti all'interno dei tscn
- [ ] unificare load_available_items di shop.gd con load_music_dynamically in audio_manager.gd  --> dovrebbero finire in una utility
- [ ] migliorare UI pulsanti negozio +fire rate +damage
- [ ] aggiornare readme
- [ ] completare tutte le properties di godot
- [ ] descrizione e tema su itch.io
- [ ] eliminare tutti i files non utiliizzati
- [ ] refactor codice duplicato
- [ ] mettere commenti in inglese
- [ ] rivedere READMME.MD




Icons from https://game-icons.net license https://creativecommons.org/licenses/by/3.0/
by Delapouite, https://delapouite.com



Esplosioni: 
https://niiiemand.itch.io/niiiemands-explosion-sfx

Audio effetti: 
https://theartbros.itch.io/70-video-game-effects

Collisioni audio:
https://epesami.itch.io/collision-audio-pack

Musica:
https://davidkbd.itch.io/interstellar-edm-metal-music-pack


Mibile Joystick graphics: https://hannemann.itch.io/virtual-joystick-pack-free
