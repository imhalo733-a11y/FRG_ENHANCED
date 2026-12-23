package frg.bridge;

import javax.crypto.Cipher;
import javax.crypto.Mac;
import javax.crypto.spec.IvParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Arrays;
import java.util.function.Consumer;
import java.util.zip.GZIPInputStream;
import java.util.zip.GZIPOutputStream;

/**
 * Il canale cifrato fra chi ospita e un amico (Fase 9). La chiave arriva con l'invito ({@link Invito}): chi non ce l'ha
 * non legge niente, non scrive niente e non entra. Niente certificati: per un PC di casa non ne esistono di verificabili.
 *
 * All'inizio ognuno manda 16 byte a caso (il «sale»); dalla chiave dell'invito e dai due sali nascono quattro chiavi, una
 * per cifrare e una per firmare in ogni direzione, diverse a ogni collegamento. Poi ogni messaggio è: 16 byte a caso (IV),
 * il testo cifrato con AES-256-CBC, la firma HMAC-SHA256 di contatore, IV e testo cifrato. Il contatore non si manda: ogni
 * lato conta da sé, così un messaggio ripetuto, tolto o spostato non torna e il collegamento si chiude.
 *
 * Dentro la cifra il primo byte dice se il resto è testo (0) o testo compresso con gzip (1): lo stato di un tavolo a
 * quattro è grande, e la linea di casa in uscita è lenta. Solo chi ospita comprime.
 * L'altra metà è client/script/cifra_online.gd: le due vanno cambiate insieme.
 */
final class Cifra {

    static final int SALE = 16;
    private static final int IV = 16;
    private static final int FIRMA = 32;
    private static final int COMPRIMI_DA = 1024;
    private static final byte TESTO = 0;
    private static final byte COMPRESSO = 1;

    private final SecureRandom caso = new SecureRandom();
    private final SecretKeySpec cifraIn;
    private final SecretKeySpec firmaIn;
    private final SecretKeySpec cifraOut;
    private final SecretKeySpec firmaOut;
    private long ricevuti;
    private long inviati;

    private Cifra(final byte[] chiave, final byte[] saleAmico, final byte[] saleTavolo, final String io, final String altro) {
        cifraOut = new SecretKeySpec(deriva(chiave, "frg1 " + io + " cifra", saleAmico, saleTavolo), "AES");
        firmaOut = new SecretKeySpec(deriva(chiave, "frg1 " + io + " firma", saleAmico, saleTavolo), "HmacSHA256");
        cifraIn = new SecretKeySpec(deriva(chiave, "frg1 " + altro + " cifra", saleAmico, saleTavolo), "AES");
        firmaIn = new SecretKeySpec(deriva(chiave, "frg1 " + altro + " firma", saleAmico, saleTavolo), "HmacSHA256");
    }

    /** Il lato di chi ospita. */
    static Cifra tavolo(final byte[] chiave, final byte[] saleAmico, final byte[] saleTavolo) {
        return new Cifra(chiave, saleAmico, saleTavolo, "tavolo", "amico");
    }

    /** Il lato dell'amico: in Java serve solo alle prove, nel gioco lo fa Godot. */
    static Cifra amico(final byte[] chiave, final byte[] saleAmico, final byte[] saleTavolo) {
        return new Cifra(chiave, saleAmico, saleTavolo, "amico", "tavolo");
    }

    static byte[] nuovoSale() {
        final byte[] s = new byte[SALE];
        new SecureRandom().nextBytes(s);
        return s;
    }

    /** Cifra un messaggio e lo consegna a {@code invio} senza lasciar passare avanti un altro: l'ordine conta. */
    synchronized void invia(final String testo, final Consumer<byte[]> invio) {
        try {
            final byte[] utf = testo.getBytes(StandardCharsets.UTF_8);
            final ByteArrayOutputStream chiaro = new ByteArrayOutputStream(utf.length / 4 + 64);
            if (utf.length >= COMPRIMI_DA) {
                chiaro.write(COMPRESSO);
                try (GZIPOutputStream z = new GZIPOutputStream(chiaro)) {
                    z.write(utf);
                }
            } else {
                chiaro.write(TESTO);
                chiaro.write(utf);
            }
            final byte[] iv = new byte[IV];
            caso.nextBytes(iv);
            final Cipher c = Cipher.getInstance("AES/CBC/PKCS5Padding");
            c.init(Cipher.ENCRYPT_MODE, cifraOut, new IvParameterSpec(iv));
            final byte[] cifrato = c.doFinal(chiaro.toByteArray());
            final byte[] firma = firma(firmaOut, inviati, iv, cifrato);
            inviati++;
            invio.accept(ByteBuffer.allocate(IV + cifrato.length + FIRMA).put(iv).put(cifrato).put(firma).array());
        } catch (final GeneralSecurityException | IOException e) {
            throw new IllegalStateException(e);
        }
    }

    /** Il testo di un messaggio arrivato; null se la firma non torna: chiave sbagliata, o messaggio toccato per strada. */
    synchronized String apri(final byte[] m) {
        if (m.length < IV + 16 + FIRMA) {
            return null;
        }
        final byte[] iv = Arrays.copyOf(m, IV);
        final byte[] cifrato = Arrays.copyOfRange(m, IV, m.length - FIRMA);
        try {
            if (!MessageDigest.isEqual(firma(firmaIn, ricevuti, iv, cifrato), Arrays.copyOfRange(m, m.length - FIRMA, m.length))) {
                return null;
            }
            ricevuti++;
            final Cipher c = Cipher.getInstance("AES/CBC/PKCS5Padding");
            c.init(Cipher.DECRYPT_MODE, cifraIn, new IvParameterSpec(iv));
            final byte[] chiaro = c.doFinal(cifrato);
            if (chiaro.length == 0) {
                return null;
            }
            if (chiaro[0] == COMPRESSO) {
                return daGzip(chiaro);
            }
            return new String(chiaro, 1, chiaro.length - 1, StandardCharsets.UTF_8);
        } catch (final GeneralSecurityException | IOException e) {
            return null;
        }
    }

    /** Quanto può diventare grande un messaggio compresso: un tavolo a quattro sta molto sotto. */
    private static final int MASSIMO = 16 * 1024 * 1024;

    private static String daGzip(final byte[] chiaro) throws IOException {
        try (GZIPInputStream z = new GZIPInputStream(
                new ByteArrayInputStream(chiaro, 1, chiaro.length - 1))) {
            final byte[] b = z.readNBytes(MASSIMO + 1);
            return b.length > MASSIMO ? null : new String(b, StandardCharsets.UTF_8);
        }
    }

    private static byte[] firma(final SecretKeySpec chiave, final long contatore, final byte[] iv, final byte[] cifrato)
            throws GeneralSecurityException {
        final Mac h = Mac.getInstance("HmacSHA256");
        h.init(chiave);
        h.update(ByteBuffer.allocate(8).putLong(contatore).array());
        h.update(iv);
        return h.doFinal(cifrato);
    }

    private static byte[] deriva(final byte[] chiave, final String uso, final byte[] saleAmico, final byte[] saleTavolo) {
        try {
            final Mac h = Mac.getInstance("HmacSHA256");
            h.init(new SecretKeySpec(chiave, "HmacSHA256"));
            h.update(uso.getBytes(StandardCharsets.UTF_8));
            h.update(saleAmico);
            return h.doFinal(saleTavolo);
        } catch (final GeneralSecurityException e) {
            throw new IllegalStateException(e);
        }
    }
}
