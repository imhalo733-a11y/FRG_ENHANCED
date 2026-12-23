**Le contromagie ora si possono usare**, e altri difetti trovati facendo giocare al computer decine di partite con mazzi sempre diversi.

- **Contromagie e copie** (Issue #139): Forge chiedeva di scegliere una magia sulla pila, ma cliccarla non faceva niente. Restava solo «Annulla». Ora gli oggetti che puoi scegliere hanno il bordo rosa e si cliccano; mentre scegli se ne vedono fino a 10.
- **La vita non resta più rossa** dopo un danno (Issue #143, dalla 0.7.0-alpha.52): se il lampo finiva proprio mentre il tavolo si disegnava, il numero restava rosso finché non cambiava altro.
- **Frasi sistemate** (Issue #142): «Seleziona le creature da bloccareSycorax» è «Scegli le creature che bloccano Sycorax»; «Scegl;i una carta da il tuo grimorio» è «Scegli una carta dal tuo grimorio»; alcune domande in inglese ora sono in italiano. Gli avvisi su più righe non perdono più l'ultima, e i voti si leggono: «Planeswalk 2 (Giocatore, IA)». I testi delle carte restano in inglese.
- **Un errore a fine partita** (Issue #111): il ponte e Forge potevano aggiornare il gioco nello stesso istante, da due parti. Mentre si gioca non si vedeva, ma ogni tanto faceva fallire i controlli automatici.
- Per chi sviluppa: `strumenti/caccia-bug.py` fa giocare molte partite, anche con un pilota che sceglie a caso, e riassume cosa guardare.
