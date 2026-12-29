package it.colora.pictura_nativo;

import android.Manifest;
import android.app.Activity;
import android.app.AlertDialog;
import android.content.ActivityNotFoundException;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.ColorSpace;
import android.graphics.ImageDecoder;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.os.Handler;
import android.os.Looper;
import android.provider.DocumentsContract;
import android.provider.Settings;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.nio.ByteBuffer;
import java.util.HashMap;
import java.util.Map;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.PluginRegistry;

/**
 * Funzioni native di Pictura su Android: cartella dei disegni, località, immagini del sistema.
 *
 * I disegni si leggono e si scrivono come file normali, quindi per una cartella condivisa con
 * altre app (quella che un servizio di sincronizzazione tiene aggiornata) serve l'accesso ai file.
 */
public class PicturaNativoPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware,
        PluginRegistry.ActivityResultListener, PluginRegistry.RequestPermissionsResultListener {
    private static final int CARTELLA = 47101, ACCESSO = 47102, FILE = 47103, POSIZIONE = 47104;

    private MethodChannel canale;
    private Context contesto;
    private ActivityPluginBinding legame;
    private Localita localita;
    private MethodChannel.Result scelta, attesaLocalita;
    private final Handler principale = new Handler(Looper.getMainLooper());

    @Override
    public void onAttachedToEngine(FlutterPluginBinding b) {
        contesto = b.getApplicationContext();
        localita = new Localita(contesto);
        canale = new MethodChannel(b.getBinaryMessenger(), "pictura_nativo");
        canale.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(FlutterPluginBinding b) {
        canale.setMethodCallHandler(null);
    }

    @Override
    public void onAttachedToActivity(ActivityPluginBinding b) {
        legame = b;
        b.addActivityResultListener(this);
        b.addRequestPermissionsResultListener(this);
    }

    @Override
    public void onDetachedFromActivity() {
        if (legame != null) {
            legame.removeActivityResultListener(this);
            legame.removeRequestPermissionsResultListener(this);
        }
        legame = null;
    }

    @Override
    public void onReattachedToActivityForConfigChanges(ActivityPluginBinding b) {
        onAttachedToActivity(b);
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        onDetachedFromActivity();
    }

    private Activity attivita() {
        return legame == null ? null : legame.getActivity();
    }

    @Override
    public void onMethodCall(MethodCall call, final MethodChannel.Result result) {
        switch (call.method) {
            case "localita":
                trovaLocalita(result);
                break;
            case "scegliCartella":
                scegliCartella(result);
                break;
            case "apriSegnalibro": {
                String p = call.argument("segnalibro");
                File f = p == null ? null : new File(p);
                result.success(f != null && accessoAiFile() && f.isDirectory() ? risposta(f) : null);
                break;
            }
            case "scaricaCartella":
                // su Android i file della cartella ci sono già: li porta l'app di sincronizzazione
                result.success(0);
                break;
            case "segnalaModifica":
            case "mostraNelFinder":
                result.success(null);
                break;
            case "inPng": {
                final byte[] dati = call.argument("bytes");
                new Thread(() -> {
                    final byte[] png = dati == null ? null : inPng(dati);
                    principale.post(() -> result.success(png));
                }).start();
                break;
            }
            default:
                result.notImplemented();
        }
    }

    // ---- località

    private boolean permesso(String p) {
        return contesto.checkCallingOrSelfPermission(p) == PackageManager.PERMISSION_GRANTED;
    }

    private void trovaLocalita(MethodChannel.Result result) {
        if (permesso(Manifest.permission.ACCESS_COARSE_LOCATION)) {
            localita.trova(result::success);
            return;
        }
        Activity a = attivita();
        if (a == null || attesaLocalita != null || Build.VERSION.SDK_INT < 23) {
            result.success(null);
            return;
        }
        attesaLocalita = result;
        a.requestPermissions(new String[]{Manifest.permission.ACCESS_COARSE_LOCATION}, POSIZIONE);
    }

    // ---- cartella dei disegni

    private boolean accessoAiFile() {
        if (Build.VERSION.SDK_INT >= 30) return Environment.isExternalStorageManager();
        return Build.VERSION.SDK_INT < 23 || permesso(Manifest.permission.WRITE_EXTERNAL_STORAGE);
    }

    private static Map<String, Object> risposta(File f) {
        Map<String, Object> r = new HashMap<>();
        r.put("path", f.getPath());
        r.put("nome", f.equals(Environment.getExternalStorageDirectory()) ? "Memoria interna" : f.getName());
        r.put("segnalibro", f.getPath());
        return r;
    }

    private void concludi(Object valore) {
        MethodChannel.Result r = scelta;
        scelta = null;
        if (r != null) r.success(valore);
    }

    private void fallisci(String codice, String messaggio) {
        MethodChannel.Result r = scelta;
        scelta = null;
        if (r != null) r.error(codice, messaggio, null);
    }

    private void scegliCartella(MethodChannel.Result result) {
        final Activity a = attivita();
        if (a == null || scelta != null) {
            result.success(null);
            return;
        }
        scelta = result;
        if (accessoAiFile()) {
            apriScelta(a);
        } else if (Build.VERSION.SDK_INT >= 30) {
            new AlertDialog.Builder(a)
                    .setTitle("Accesso ai file")
                    .setMessage("Per tenere i disegni in una cartella condivisa, Android chiede di consentire a Pictura "
                            + "l'accesso ai file. Nella schermata che si apre, attivare la voce e tornare indietro.")
                    .setNegativeButton("Annulla", (d, w) -> concludi(null))
                    .setPositiveButton("Continua", (d, w) -> apriImpostazioni(a))
                    .setOnCancelListener(d -> concludi(null))
                    .show();
        } else {
            a.requestPermissions(new String[]{Manifest.permission.READ_EXTERNAL_STORAGE,
                    Manifest.permission.WRITE_EXTERNAL_STORAGE}, FILE);
        }
    }

    private void apriImpostazioni(Activity a) {
        try {
            a.startActivityForResult(new Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                    Uri.parse("package:" + contesto.getPackageName())), ACCESSO);
        } catch (ActivityNotFoundException e) {
            try {
                a.startActivityForResult(new Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION), ACCESSO);
            } catch (ActivityNotFoundException e2) {
                fallisci("accesso", "su questo dispositivo non si può consentire l'accesso ai file");
            }
        }
    }

    private void apriScelta(Activity a) {
        try {
            a.startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), CARTELLA);
        } catch (ActivityNotFoundException e) {
            fallisci("scelta", "manca l'app File del sistema");
        }
    }

    private void dopoAccesso() {
        Activity a = attivita();
        if (a == null) {
            concludi(null);
        } else if (accessoAiFile()) {
            apriScelta(a);
        } else {
            fallisci("accesso", "l'accesso ai file non è stato consentito");
        }
    }

    /** Percorso vero della cartella scelta, oppure null se non sta nella memoria del dispositivo. */
    private static File percorso(Uri albero) {
        String chi = albero.getAuthority();
        String id = DocumentsContract.getTreeDocumentId(albero);
        if ("com.android.providers.downloads.documents".equals(chi)) {
            if (id.startsWith("raw:")) return new File(id.substring(4));
            if ("downloads".equals(id)) return Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS);
            return null;
        }
        if (!"com.android.externalstorage.documents".equals(chi)) return null;
        int i = id.indexOf(':');
        String volume = i < 0 ? id : id.substring(0, i);
        String resto = i < 0 ? "" : id.substring(i + 1);
        File base = "primary".equals(volume) ? Environment.getExternalStorageDirectory()
                : "home".equals(volume) ? Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS)
                : new File("/storage/" + volume);
        return resto.isEmpty() ? base : new File(base, resto);
    }

    @Override
    public boolean onActivityResult(int codice, int esito, Intent dati) {
        if (codice == ACCESSO) {
            dopoAccesso();
            return true;
        }
        if (codice != CARTELLA) return false;
        Uri u = esito == Activity.RESULT_OK && dati != null ? dati.getData() : null;
        if (u == null) {
            concludi(null);
            return true;
        }
        File f = percorso(u);
        if (f == null) {
            fallisci("cartella", "questa cartella sta solo nel cloud. Sceglierne una nella memoria del dispositivo, "
                    + "tenuta aggiornata da un'app di sincronizzazione");
        } else if (!f.isDirectory()) {
            fallisci("cartella", "la cartella non è leggibile");
        } else {
            concludi(risposta(f));
        }
        return true;
    }

    @Override
    public boolean onRequestPermissionsResult(int codice, String[] permessi, int[] esiti) {
        if (codice == POSIZIONE) {
            MethodChannel.Result r = attesaLocalita;
            attesaLocalita = null;
            if (r == null) return true;
            if (permesso(Manifest.permission.ACCESS_COARSE_LOCATION)) localita.trova(r::success); else r.success(null);
            return true;
        }
        if (codice == FILE) {
            dopoAccesso();
            return true;
        }
        return false;
    }

    // ---- immagini lette dal sistema (HEIC e altre)

    private static byte[] inPng(byte[] dati) {
        Bitmap b = null;
        try {
            if (Build.VERSION.SDK_INT >= 28) {
                // ImageDecoder raddrizza già l'immagine secondo i dati EXIF
                b = ImageDecoder.decodeBitmap(ImageDecoder.createSource(ByteBuffer.wrap(dati)), (d, info, s) -> {
                    d.setAllocator(ImageDecoder.ALLOCATOR_SOFTWARE);
                    d.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB));
                });
            } else {
                b = BitmapFactory.decodeByteArray(dati, 0, dati.length);
            }
            if (b == null) return null;
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            return b.compress(Bitmap.CompressFormat.PNG, 100, out) ? out.toByteArray() : null;
        } catch (Exception | OutOfMemoryError e) {
            return null;
        } finally {
            if (b != null) b.recycle();
        }
    }
}
