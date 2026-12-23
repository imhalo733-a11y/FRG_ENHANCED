package frg.bridge;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Random;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** I numeri delle carte per ogni client (Fase 9): cosa può ricavarne chi conosce la lista del mazzo. */
class NumeriCarteTest {

    private static final String GRIMORIO = "1:Library";
    private static final String MANO = "1:Hand";

    private static NumeriCarte.Posto coperta(final int id, final String mucchio) {
        return new NumeriCarte.Posto(id, 1, mucchio, false, false);
    }

    private static NumeriCarte.Posto vista(final int id) {
        return new NumeriCarte.Posto(id, 1, null, true, false);
    }

    /** Un mazzo di carte 1..quante: le prime sette già in mano, come quando il client riceve il primo stato. */
    private static NumeriCarte partita(final long seme, final int quante) {
        final NumeriCarte n = new NumeriCarte(new Random(seme));
        final List<NumeriCarte.Posto> posti = new ArrayList<>();
        for (int i = 1; i <= quante; i++) {
            posti.add(coperta(i, i <= 7 ? MANO : GRIMORIO));
        }
        n.aggiorna(posti);
        return n;
    }

    @Test
    void dalNumeroNonSiRicavaNeLaManoNeLaCartaPescata() {
        final int prove = 4000;
        int manoIndovinata = 0;
        int giocataIndovinata = 0;
        int primaPescata = 0;
        for (int s = 0; s < prove; s++) {
            final NumeriCarte n = partita(s, 60);
            for (int i = 1; i <= 7; i++) {
                manoIndovinata += n.perClient(i) <= 7 ? 1 : 0;
            }
            // L'altro pesca la 8, poi ne gioca una che aveva dall'inizio: il client non deve sapere quale delle due è
            final int numeroPescata = pesca(n, 8);
            n.aggiorna(List.of(vista(3)));
            giocataIndovinata += n.perClient(3) == 3 ? 1 : 0;
            primaPescata += n.perClient(3) == numeroPescata ? 1 : 0;
        }
        assertEquals(7.0 * 7 / 60, (double) manoIndovinata / prove, 0.1, "la mano è a caso fra tutte le carte del mazzo");
        assertEquals(1.0 / 60, (double) giocataIndovinata / prove, 0.01, "il numero di una carta giocata è a caso");
        assertEquals(1.0 / 8, (double) primaPescata / prove, 0.03, "e non dice da quanto tempo era in mano");
    }

    private static int pesca(final NumeriCarte n, final int id) {
        n.aggiorna(List.of(coperta(id, MANO)));
        return n.perClient(id);
    }

    @Test
    void unaCartaTornataInManoSiConfondeConLeAltre() {
        int ritrovata = 0;
        for (int s = 0; s < 4000; s++) {
            final NumeriCarte n = partita(s, 60);
            n.aggiorna(List.of(vista(5)));
            final int conosciuto = n.perClient(5);
            n.aggiorna(List.of(coperta(5, MANO)));
            assertEquals(conosciuto, n.perClient(5), "la si vede entrare in mano");
            n.aggiorna(List.of(vista(2)));
            ritrovata += n.perClient(2) == conosciuto ? 1 : 0;
        }
        assertEquals(1.0 / 7, ritrovata / 4000.0, 0.03, "la prossima carta giocata è lei una volta su sette");
    }

    @Test
    void ilGrimorioArrivaSempreInOrdineEMescolarloNonSiVede() {
        final NumeriCarte n = partita(1, 40);
        final List<Integer> ordine = new ArrayList<>();
        for (int i = 8; i <= 40; i++) {
            ordine.add(i);
        }
        final String prima = grimorio(n, ordine);
        Collections.shuffle(ordine, new Random(5));
        assertEquals(prima, grimorio(n, ordine), "un grimorio mescolato arriva uguale");
        // La cima che si può guardare sta al suo posto, le altre no
        n.aggiorna(List.of(vista(ordine.get(0))));
        final var elenco = JsonParser.parseString(grimorio(n, ordine)).getAsJsonObject().getAsJsonArray("Library");
        assertEquals(n.perClient(ordine.get(0)), elenco.get(0).getAsInt());
        for (int i = 2; i < elenco.size(); i++) {
            assertTrue(elenco.get(i - 1).getAsInt() < elenco.get(i).getAsInt());
        }
    }

    private static String grimorio(final NumeriCarte n, final List<Integer> ordine) {
        final JsonObject o = json("{'tipo':'giocatore','id':1,'proprieta':{'Library':" + ordine + "}}");
        return n.inUscita(o).getAsJsonObject().getAsJsonObject("proprieta").toString();
    }

    @Test
    void ilComandanteTieneIlSuoNumero() {
        for (int s = 0; s < 50; s++) {
            final NumeriCarte n = partita(s, 30);
            n.aggiorna(List.of(new NumeriCarte.Posto(99, 1, null, true, true)));
            n.aggiorna(List.of(new NumeriCarte.Posto(99, 1, MANO, false, true)));
            for (int i = 1; i <= 7; i++) {
                n.aggiorna(List.of(vista(i)));
                assertTrue(n.perClient(i) != 99);
            }
            n.aggiorna(List.of(new NumeriCarte.Posto(99, 1, null, true, true)));
            assertEquals(99, n.perClient(99));
        }
    }

    @Test
    void ogniNumeroDelMessaggioSiTraduceEDaIndietroLoStesso() {
        final NumeriCarte n = partita(3, 60);
        for (int i = 1; i <= 7; i++) {
            n.aggiorna(List.of(vista(i)));
        }
        final int a = n.perClient(1);
        final int b = n.perClient(2);
        assertTrue(a != 1 && b != 2, "questo seme rimescola le due carte della prova");
        traduce(n, "{'nuovi':[{'tipo':'carta','id':1,'proprieta':{'Zone':'Battlefield','AttachedCards':[2],'ExiledWith':2,"
                        + "'EntityAttachedTo':{'rif':'carta','id':2},'Damage':2}},{'tipo':'statoCarta','id':17,'proprieta':{'Power':2}}]}",
                "{'nuovi':[{'tipo':'carta','id':A,'proprieta':{'Zone':'Battlefield','AttachedCards':[B],'ExiledWith':B,"
                        + "'EntityAttachedTo':{'rif':'carta','id':B},'Damage':2}},{'tipo':'statoCarta','id':" + (a * 16 + 1) + ",'proprieta':{'Power':2}}]}", a, b);
        traduce(n, "{'modificati':[{'tipo':'partita','id':1,'proprieta':{'Turn':2,'CombatView':[{'attaccanti':[1],"
                        + "'difensore':{'rif':'giocatore','id':1},'bloccanti':[2],'bloccantiPrevisti':null}]}},"
                        + "{'tipo':'giocatore','id':1,'proprieta':{'CommanderDamage':{'2':7},'Life':1}}]}",
                "{'modificati':[{'tipo':'partita','id':1,'proprieta':{'Turn':2,'CombatView':[{'attaccanti':[A],"
                        + "'difensore':{'rif':'giocatore','id':1},'bloccanti':[B],'bloccantiPrevisti':null}]}},"
                        + "{'tipo':'giocatore','id':1,'proprieta':{'CommanderDamage':{'B':7},'Life':1}}]}", a, b);
        traduce(n, "{'testo':'Fonte del danno: Orco (2), scegli 1','carta':1,'giocatore':1,'min':1}",
                "{'testo':'Fonte del danno: Orco (B), scegli 1','carta':A,'giocatore':1,'min':1}", a, b);
        traduce(n, "{'carte':[1,2],'agibili':[2],'min':1,'max':2,'bersagli':[{'rif':'giocatore','id':2},{'rif':'carta','id':2}]}",
                "{'carte':[A,B],'agibili':[B],'min':1,'max':2,'bersagli':[{'rif':'giocatore','id':2},{'rif':'carta','id':B}]}", a, b);

        final String clic = n.inArrivo("{\"v\":1,\"tipo\":\"comando\",\"dati\":{\"azione\":\"carta\",\"id\":" + a + "}}");
        assertEquals(json("{'v':1,'tipo':'comando','dati':{'azione':'carta','id':1}}"), JsonParser.parseString(clic));
        final String giocatore = "{\"v\":1,\"tipo\":\"comando\",\"dati\":{\"azione\":\"giocatore\",\"id\":" + a + "}}";
        assertEquals(giocatore, n.inArrivo(giocatore), "i giocatori non cambiano numero");
        final String tavolo = n.inArrivo("{\"tipo\":\"controllo\",\"dati\":{\"n\":5,\"zone\":{\"" + a
                + "\":[\"Battlefield\",1]},\"pila\":[" + b + ",null],\"campo\":[[" + a + ",2,2,1]]}}");
        assertEquals(json("{'tipo':'controllo','dati':{'n':5,'zone':{'1':['Battlefield',1]},'pila':[2,null],'campo':[[1,2,2,1]]}}"),
                JsonParser.parseString(tavolo));
    }

    private static void traduce(final NumeriCarte n, final String prima, final String atteso, final int a, final int b) {
        final JsonObject originale = json(prima);
        final JsonObject copia = originale.deepCopy();
        assertEquals(json(atteso.replace("'A'", "'" + a + "'").replace("'B'", "'" + b + "'")
                .replaceAll("(?<=[\\[(:,])A(?=[,\\]})])", String.valueOf(a)).replaceAll("(?<=[\\[(:,])B(?=[,\\]})])", String.valueOf(b))),
                n.inUscita(originale));
        assertEquals(copia, originale, "l'originale serve al registro: non si tocca");
    }

    private static JsonObject json(final String s) {
        return JsonParser.parseString(s.replace('\'', '"')).getAsJsonObject();
    }
}
