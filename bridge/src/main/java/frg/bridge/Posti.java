package frg.bridge;

import java.util.function.Consumer;

/**
 * I posti di una partita fra più persone (Fase 9), visti da chi la gioca: ognuno riceve i suoi messaggi e manda i suoi
 * comandi. Dove sta il client di un posto non cambia niente per la partita: sullo stesso PC ({@link ServerProtocollo})
 * oppure a casa di un amico ({@link TavoloOnline}).
 */
interface Posti {

    /** Un messaggio per chi occupa quel posto, e per nessun altro. Se il posto è vuoto il messaggio va perso. */
    void invia(int posto, String json);

    /** Chi riceve i messaggi del client di quel posto. */
    void suMessaggio(int posto, Consumer<String> r);

    /** Cosa fare quando il client di quel posto si scollega. */
    void suChiusura(int posto, Runnable r);

    /** Vero se il client di quel posto è ancora collegato. */
    boolean presente(int posto);
}
