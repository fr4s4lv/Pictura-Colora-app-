package it.colora.pictura_nativo;

import android.annotation.SuppressLint;
import android.content.Context;
import android.location.Address;
import android.location.Geocoder;
import android.location.Location;
import android.location.LocationListener;
import android.location.LocationManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;

import java.util.List;
import java.util.Locale;

/** Trova il nome della località attuale; il permesso è già stato chiesto da chi la usa. */
final class Localita {
    interface Fine {
        void nome(String nome);
    }

    private static final long RECENTE = 2 * 60 * 60 * 1000L;

    private final Context contesto;
    private final Handler principale = new Handler(Looper.getMainLooper());
    private LocationListener ascolto;
    private Fine fine;

    Localita(Context contesto) {
        this.contesto = contesto;
    }

    @SuppressLint("MissingPermission")
    void trova(Fine f) {
        if (fine != null) {
            f.nome(null);
            return;
        }
        fine = f;
        final LocationManager lm = (LocationManager) contesto.getSystemService(Context.LOCATION_SERVICE);
        if (lm == null) {
            chiudi(null);
            return;
        }
        try {
            Location migliore = null;
            for (String p : lm.getProviders(true)) {
                Location l = posizioneNota(lm, p);
                if (l != null && (migliore == null || l.getTime() > migliore.getTime())) migliore = l;
            }
            if (migliore != null && System.currentTimeMillis() - migliore.getTime() < RECENTE) {
                nomina(migliore);
                return;
            }
            // con la posizione approssimativa la rete è la fonte più rapida
            String fonte = null;
            for (String p : new String[]{"fused", LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER}) {
                if (lm.getAllProviders().contains(p) && lm.isProviderEnabled(p)) {
                    fonte = p;
                    break;
                }
            }
            if (fonte == null) {
                if (migliore != null) nomina(migliore); else chiudi(null);
                return;
            }
            final Location vecchia = migliore;
            ascolto = new LocationListener() {
                @Override public void onLocationChanged(Location l) {
                    ferma(lm);
                    nomina(l);
                }
                @Override public void onStatusChanged(String p, int s, Bundle b) {}
                @Override public void onProviderEnabled(String p) {}
                @Override public void onProviderDisabled(String p) {}
            };
            lm.requestLocationUpdates(fonte, 0, 0, ascolto, Looper.getMainLooper());
            principale.postDelayed(() -> {
                if (ascolto == null) return;
                ferma(lm);
                if (vecchia != null) nomina(vecchia); else chiudi(null);
            }, 18000);
        } catch (SecurityException | IllegalArgumentException e) {
            ferma(lm);
            chiudi(null);
        }
    }

    @SuppressLint("MissingPermission")
    private static Location posizioneNota(LocationManager lm, String p) {
        try {
            return lm.getLastKnownLocation(p);
        } catch (SecurityException | IllegalArgumentException e) {
            return null; // fonte che richiede la posizione precisa
        }
    }

    private void ferma(LocationManager lm) {
        if (ascolto != null) lm.removeUpdates(ascolto);
        ascolto = null;
    }

    @SuppressWarnings("deprecation")
    private void nomina(final Location l) {
        new Thread(() -> {
            String nome = null;
            try {
                List<Address> r = new Geocoder(contesto, Locale.ITALIAN).getFromLocation(l.getLatitude(), l.getLongitude(), 1);
                if (r != null && !r.isEmpty()) {
                    Address a = r.get(0);
                    for (String s : new String[]{a.getLocality(), a.getSubAdminArea(), a.getAdminArea()}) {
                        if (s != null && !s.trim().isEmpty()) {
                            nome = s.trim();
                            break;
                        }
                    }
                }
            } catch (Exception e) {
                // senza rete il nome non si trova: il saluto resta senza località
            }
            final String trovato = nome;
            principale.post(() -> chiudi(trovato));
        }).start();
    }

    private void chiudi(String nome) {
        Fine f = fine;
        fine = null;
        if (f != null) f.nome(nome);
    }
}
