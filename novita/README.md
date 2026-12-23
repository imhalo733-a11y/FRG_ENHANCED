# Novità non ancora uscite

Ogni PR che cambia ciò che il giocatore vede o prova aggiunge **un file qui**, con il nome del suo argomento, per esempio `novita/zoom-carte.md`. Non tocca `VERSION`, `bridge/pom.xml`, `CHANGELOG.md` né `docs/STATO_PROGETTO.md`: così due lavori paralleli non si scontrano mai.

Dentro si scrive in italiano semplice, come nel `CHANGELOG.md`: una riga in grassetto che dice che cosa cambia, poi i dettagli in punti.

```markdown
**Le carte lontane si leggono meglio**, chiesto dal responsabile dopo la prova a 4.

- L'ingrandimento si apre anche passando sulle pile.
```

Quando serve uno zip da provare, `strumenti/nuova-versione.sh` raccoglie tutti i file nella voce nuova di `CHANGELOG.md` e li cancella (`docs/PIPELINE_SVILUPPO.md`, sezione «Versioni»).
