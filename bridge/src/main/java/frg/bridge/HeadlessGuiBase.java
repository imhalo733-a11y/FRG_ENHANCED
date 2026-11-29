package frg.bridge;

import forge.gamemodes.match.HostedMatch;
import forge.gui.download.GuiDownloadService;
import forge.gui.interfaces.IGuiBase;
import forge.gui.interfaces.IGuiGame;
import forge.item.PaperCard;
import forge.localinstance.skin.FSkinProp;
import forge.localinstance.skin.ISkinImage;
import forge.sound.IAudioClip;
import forge.sound.IAudioMusic;
import forge.util.FSerializableFunction;
import forge.util.ImageFetcher;
import org.jupnp.UpnpServiceConfiguration;

import java.io.File;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.function.Consumer;
import java.util.function.Supplier;

/**
 * Base di Forge senza finestre (rischio R4 di docs/IGUIGAME.md).
 *
 * Forge si aspetta un'interfaccia grafica con un suo thread (l'«EDT» di Swing). Qui il ruolo
 * è svolto da un unico thread del ponte: i comandi del client vengono eseguiti lì, come fa
 * l'interfaccia desktop di Forge. Finestre, suoni e immagini non esistono: i metodi relativi
 * non fanno nulla e lo dicono nel registro.
 */
public final class HeadlessGuiBase implements IGuiBase {

    private final String assetsDir;
    private final Supplier<IGuiGame> nuovaInterfaccia;
    private final ExecutorService threadInterfaccia = Executors.newSingleThreadExecutor(r -> {
        final Thread t = new Thread(r, "frg-interfaccia");
        t.setDaemon(true);
        return t;
    });
    private volatile Thread thread;

    /**
     * @param assetsDir cartella forge-gui di Forge (con «res/»), terminata da separatore
     * @param nuovaInterfaccia l'interfaccia di partita da dare a Forge quando la chiede
     */
    public HeadlessGuiBase(final String assetsDir, final Supplier<IGuiGame> nuovaInterfaccia) {
        this.assetsDir = assetsDir;
        this.nuovaInterfaccia = nuovaInterfaccia;
        try {
            threadInterfaccia.submit(() -> thread = Thread.currentThread()).get();
        } catch (final Exception e) {
            throw new IllegalStateException("Impossibile avviare il thread dell'interfaccia", e);
        }
    }

    @Override public boolean isRunningOnDesktop() { return true; }
    @Override public boolean isLibgdxPort() { return false; }
    @Override public String getCurrentVersion() { return "FRG_ENHANCED"; }
    @Override public String getUserAgent() { return "FRG_ENHANCED (ponte)"; }

    @Override
    public void invokeInEdtNow(final Runnable proc) {
        if (isGuiThread()) {
            proc.run();
        } else {
            invokeInEdtAndWait(proc);
        }
    }

    @Override
    public void invokeInEdtLater(final Runnable proc) {
        threadInterfaccia.execute(proc);
    }

    @Override
    public void invokeInEdtAndWait(final Runnable proc) {
        if (isGuiThread()) {
            proc.run();
            return;
        }
        final Future<?> f = threadInterfaccia.submit(proc);
        try {
            f.get();
        } catch (final InterruptedException e) {
            Thread.currentThread().interrupt();
        } catch (final Exception e) {
            throw new IllegalStateException(e);
        }
    }

    @Override
    public void runBackgroundTask(final String message, final Runnable task) {
        final Thread t = new Thread(task, "frg-lavoro");
        t.setDaemon(true);
        t.start();
    }

    @Override public boolean isGuiThread() { return Thread.currentThread() == thread; }
    @Override public String getAssetsDir() { return assetsDir; }
    @Override public ImageFetcher getImageFetcher() { return null; }
    @Override public ISkinImage getSkinIcon(final FSkinProp skinProp) { return null; }
    @Override public ISkinImage getUnskinnedIcon(final String path) { return null; }
    @Override public ISkinImage getCardArt(final PaperCard card, final boolean backFace) { return null; }
    @Override public ISkinImage createLayeredImage(final PaperCard card, final FSkinProp background, final String overlayFilename, final float opacity) { return null; }
    @Override public void clearImageCache() { }
    @Override public String encodeSymbols(final String str, final boolean formatReminderText) { return str; }
    @Override public int getAvatarCount() { return 0; }
    @Override public int getSleevesCount() { return 0; }
    @Override public float getScreenScale() { return 1f; }
    @Override public void preventSystemSleep(final boolean preventSleep) { }

    @Override
    public void download(final GuiDownloadService service, final Consumer<Boolean> callback) {
        if (callback != null) {
            callback.accept(false);
        }
    }

    @Override public void copyToClipboard(final String text) { }
    @Override public void browseToUrl(final String url) { }
    @Override public void showCardList(final String title, final String message, final List<PaperCard> list) { }
    @Override public boolean showBoxedProduct(final String title, final String message, final List<PaperCard> list) { return false; }

    @Override
    public void showBugReportDialog(final String title, final String text, final boolean showExitAppBtn) {
        System.err.println("[ponte] Errore segnalato da Forge: " + title + "\n" + text);
    }

    @Override public void showImageDialog(final ISkinImage image, final String message, final String title) { }

    @Override
    public int showOptionDialog(final String message, final String title, final FSkinProp icon, final List<String> options, final int defaultOption) {
        // Nessuna finestra: come l'interfaccia di test di Forge, nessuna scelta (mai «sì» per sbaglio)
        System.err.println("[ponte] Finestra non mostrata: " + title + ": " + message);
        return -1;
    }

    @Override
    public String showInputDialog(final String message, final String title, final FSkinProp icon, final String initialInput, final List<String> inputOptions, final boolean isNumeric) {
        System.err.println("[ponte] Richiesta di testo non mostrata: " + title + ": " + message);
        return initialInput;
    }

    @Override public String showFileDialog(final String title, final String defaultDir) { return null; }
    @Override public File getSaveFile(final File defaultFile) { return defaultFile; }

    @Override
    public <T> List<T> order(final String title, final String top, final int remainingObjectsMin, final int remainingObjectsMax, final List<T> sourceChoices, final List<T> destChoices) {
        return new ArrayList<>(sourceChoices);
    }

    @Override
    public <T> List<T> getChoices(final String message, final int min, final int max, final Collection<T> choices, final Collection<T> selected, final FSerializableFunction<T, String> display) {
        final List<T> lista = new ArrayList<>(choices);
        return new ArrayList<>(lista.subList(0, Math.max(0, Math.min(lista.size(), min))));
    }

    @Override public PaperCard chooseCard(final String title, final String message, final List<PaperCard> list) { return list.isEmpty() ? null : list.get(0); }
    @Override public boolean isSupportedAudioFormat(final File file) { return false; }
    @Override public IAudioClip createAudioClip(final String filename) { return null; }
    @Override public IAudioMusic createAudioMusic(final String filename) { return null; }
    @Override public void startAltSoundSystem(final String filename, final boolean isSynchronized) { }
    @Override public void showSpellShop() { }
    @Override public void showBazaar() { }
    @Override public IGuiGame getNewGuiGame() { return nuovaInterfaccia.get(); }
    @Override public HostedMatch hostMatch() { return new HostedMatch(); }
    @Override public UpnpServiceConfiguration getUpnpPlatformService() { return null; }
    @Override public boolean hasNetGame() { return false; }
}
