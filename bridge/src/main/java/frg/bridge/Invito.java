package frg.bridge;

import java.io.ByteArrayOutputStream;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;

/**
 * L'invito al tavolo di chi ospita (Fase 9, Issue #138): una riga di lettere e numeri da mandare agli amici. Dentro ci
 * sono gli indirizzi del PC che ospita, la porta e una chiave: nessun server nostro in mezzo. Ogni tavolo ha un invito
 * nuovo, e chi non ce l'ha non entra ({@link Cifra}).
 *
 * Byte: formato e numero di indirizzi (4 bit ciascuno), porta (2), indirizzi IPv4 (4 ciascuno), chiave (10), controllo
 * (2). Si scrive con 32 segni senza 0, 1, I e O, che si confondono, a gruppi di quattro. Il client lo rilegge in
 * client/script/invito.gd: i due vanno cambiati insieme.
 *
 * L'invito è un segreto: non va mai scritto nei registri né nella console.
 */
record Invito(List<String> indirizzi, int porta, byte[] chiave) {

    static final int FORMATO = 1;
    static final int INDIRIZZI_MAX = 4;
    static final int BYTE_CHIAVE = 10;
    private static final int BYTE_CONTROLLO = 2;
    private static final String SEGNI = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

    /** Una chiave nuova, a caso. */
    static byte[] nuovaChiave() {
        final byte[] k = new byte[BYTE_CHIAVE];
        new SecureRandom().nextBytes(k);
        return k;
    }

    String codice() {
        if (indirizzi.isEmpty() || indirizzi.size() > INDIRIZZI_MAX || chiave.length != BYTE_CHIAVE) {
            throw new IllegalStateException("Invito incompleto");
        }
        final ByteArrayOutputStream b = new ByteArrayOutputStream();
        b.write(FORMATO << 4 | indirizzi.size());
        b.write(porta >> 8);
        b.write(porta);
        for (final String i : indirizzi) {
            for (final String parte : i.split("\\.")) {
                b.write(Integer.parseInt(parte));
            }
        }
        b.writeBytes(chiave);
        b.writeBytes(controllo(b.toByteArray()));
        final String s = inSegni(b.toByteArray());
        return String.join("-", s.split("(?<=\\G.{4})"));
    }

    /** L'invito scritto in {@code testo}, con o senza trattini e spazi; IllegalArgumentException se è sbagliato. */
    static Invito leggi(final String testo) {
        final byte[] b = inByte(testo.toUpperCase(Locale.ROOT).replaceAll("[\\s-]", ""));
        final int quanti = b.length == 0 ? 0 : b[0] & 0x0f;
        final int corpo = 3 + quanti * 4 + BYTE_CHIAVE;
        if (b.length == 0 || (b[0] & 0xff) >> 4 != FORMATO || quanti < 1 || quanti > INDIRIZZI_MAX
                || b.length != corpo + BYTE_CONTROLLO
                || !Arrays.equals(controllo(Arrays.copyOf(b, corpo)), Arrays.copyOfRange(b, corpo, b.length))) {
            throw new IllegalArgumentException("Invito non valido");
        }
        final List<String> indirizzi = new ArrayList<>();
        for (int i = 0; i < quanti; i++) {
            final int p = 3 + i * 4;
            indirizzi.add((b[p] & 0xff) + "." + (b[p + 1] & 0xff) + "." + (b[p + 2] & 0xff) + "." + (b[p + 3] & 0xff));
        }
        return new Invito(indirizzi, (b[1] & 0xff) << 8 | b[2] & 0xff, Arrays.copyOfRange(b, corpo - BYTE_CHIAVE, corpo));
    }

    /** Senza chiave né indirizzi: un invito non deve finire in un registro per sbaglio. */
    @Override
    public String toString() {
        return "Invito[" + indirizzi.size() + " indirizzi]";
    }

    private static byte[] controllo(final byte[] corpo) {
        try {
            return Arrays.copyOf(MessageDigest.getInstance("SHA-256").digest(corpo), BYTE_CONTROLLO);
        } catch (final NoSuchAlgorithmException e) {
            throw new IllegalStateException(e); // SHA-256 c'è in ogni Java
        }
    }

    private static String inSegni(final byte[] b) {
        final StringBuilder s = new StringBuilder();
        int resto = 0;
        int bit = 0;
        for (final byte x : b) {
            resto = resto << 8 | x & 0xff;
            bit += 8;
            while (bit >= 5) {
                bit -= 5;
                s.append(SEGNI.charAt(resto >> bit & 31));
            }
            resto &= (1 << bit) - 1;
        }
        if (bit > 0) {
            s.append(SEGNI.charAt(resto << 5 - bit & 31));
        }
        return s.toString();
    }

    private static byte[] inByte(final String s) {
        final ByteArrayOutputStream b = new ByteArrayOutputStream();
        int resto = 0;
        int bit = 0;
        for (int i = 0; i < s.length(); i++) {
            final int v = SEGNI.indexOf(s.charAt(i));
            if (v < 0) {
                throw new IllegalArgumentException("Invito non valido");
            }
            resto = resto << 5 | v;
            bit += 5;
            if (bit >= 8) {
                bit -= 8;
                b.write(resto >> bit);
            }
            resto &= (1 << bit) - 1;
        }
        return b.toByteArray();
    }
}
