# Materiale di studio

File usati per le analisi, conservati come prova. Non fanno parte del prodotto e la CI non li compila.

| File | Cosa è |
| --- | --- |
| `SondaJsonTest.java.txt` | Sonda della Fase 1 (Issue #2): un test che gioca una partita reale attraverso `ProtocolGuiGame` e registra ogni messaggio in JSON. Ha prodotto gli esempi in `protocol/esempi/`. |

## Come è stata eseguita la sonda

Su una **copia** di `forge/` fuori dal repository (Forge non si modifica mai):

1. copiare il file in `forge-gui-desktop/src/test/java/forge/net/embedded/SondaJsonTest.java` della copia;
2. dalla radice della copia:
   ```bash
   mvn -B -pl forge-gui-desktop -am test -Dtest=SondaJsonTest -Dsurefire.failIfNoSpecifiedTests=false -Dcheckstyle.skip -Dsonda.out=/tmp/sonda.jsonl
   ```
3. il risultato è un file con un messaggio JSON per riga.
