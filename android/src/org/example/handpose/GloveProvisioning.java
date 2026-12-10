package org.example.handpose;

import android.Manifest;
import android.annotation.SuppressLint;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCallback;
import android.bluetooth.BluetoothManager;
import android.bluetooth.BluetoothProfile;
import android.bluetooth.le.BluetoothLeScanner;
import android.bluetooth.le.ScanCallback;
import android.bluetooth.le.ScanFilter;
import android.bluetooth.le.ScanResult;
import android.bluetooth.le.ScanSettings;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.location.LocationManager;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import java.lang.ref.WeakReference;
import java.nio.charset.StandardCharsets;
import java.util.Collections;
import java.util.List;
import java.util.LinkedHashMap;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import java.security.KeyStore;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import org.json.JSONArray;
import org.json.JSONObject;
import java.net.URL;
import java.net.HttpURLConnection;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;

import blufi.espressif.BlufiCallback;
import blufi.espressif.BlufiClient;
import blufi.espressif.params.BlufiConfigureParams;
import blufi.espressif.params.BlufiParameter;
import blufi.espressif.response.BlufiStatusResponse;
import blufi.espressif.response.BlufiScanResult;

/** Owns a single user-selected provisioning operation on Android's UI thread. */
@SuppressLint("MissingPermission") // begin() checks the relevant Android runtime permissions.
public final class GloveProvisioning {
    private final Context context;
    private final WeakReference<GloveActivity> activity;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private int permissionRequest; // Main thread only; invalidates stale permission callbacks.
    private BluetoothLeScanner scanner;
    private ScanCallback scan;
    private BlufiClient client;
    private BlufiConfigureParams pending;
    private volatile String state = "idle";
    private volatile String networks = "[]";
    private volatile String releaseResult = "";
    private boolean scanNetworks;
    private int wifiScanRetries;
    private String requestedSsid;
    private String ssidToRemember;
    private String passwordToRemember;
    private boolean configured;
    private final Runnable timeout = () -> finish("timeout");
    private final Runnable poll = () -> {
        if (client != null && configured)
            client.requestDeviceStatus();
    };

    public GloveProvisioning(Context context) {
        this.context = context.getApplicationContext();
        this.activity = new WeakReference<>(context instanceof GloveActivity owner ? owner : null);
    }

    public String state() {
        return state;
    }

    public String networks() { return networks; }

    public String releaseResult() { return releaseResult; }

    // Gitee is tried first because it is much faster from mainland China; GitHub stays as a fallback.
    private static final String[] RELEASE_SOURCES = {
            "https://gitee.com/api/v5/repos/yy_cx/glove_recognise_app/releases/latest",
            "https://api.github.com/repos/yyyyxiaoxin/glove_app/releases/latest",
    };

    public void requestRelease() {
        releaseResult = "";
        new Thread(() -> {
            String result = "error";
            for (String source : RELEASE_SOURCES) {
                result = fetchRelease(source);
                if (result.startsWith("{"))
                    break;
            }
            releaseResult = result;
        }, "glove-update").start();
    }

    /** Returns the JSON body, the HTTP status for non-200 replies, or "error". */
    private static String fetchRelease(String source) {
        HttpURLConnection connection = null;
        try {
            connection = (HttpURLConnection) new URL(source).openConnection();
            connection.setConnectTimeout(8000);
            connection.setReadTimeout(8000);
            int status = connection.getResponseCode();
            if (status != 200)
                return Integer.toString(status);
            try (InputStream input = connection.getInputStream();
                 ByteArrayOutputStream data = new ByteArrayOutputStream()) {
                byte[] chunk = new byte[4096];
                int count;
                while ((count = input.read(chunk)) != -1 && data.size() < 262144)
                    data.write(chunk, 0, count);
                String body = data.toString(StandardCharsets.UTF_8.name()).trim();
                return body.isEmpty() ? "error" : body;
            }
        } catch (Exception ignored) {
            return "error";
        } finally {
            if (connection != null)
                connection.disconnect();
        }
    }

    public void start(String name, String ssid, String password, boolean remember) {
        state = "requesting-permission";
        handler.post(() -> {
            final int request = ++permissionRequest;
            String[] permissions = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
                    ? new String[]{Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT}
                    : new String[]{Manifest.permission.ACCESS_FINE_LOCATION};
            GloveActivity owner = activity.get();
            if (owner == null) {
                finish("permission-unavailable");
                return;
            }
            owner.requestGlovePermissions(permissions, granted -> {
                if (request != permissionRequest)
                    return; // Cancelled while the system dialog was open.
                if (!granted) {
                    finish("permission");
                    return;
                }
                for (String permission : permissions) {
                    if (context.checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
                        finish("permission");
                        return;
                    }
                }
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                    LocationManager location = context.getSystemService(LocationManager.class);
                    if (location == null || !location.isLocationEnabled()) {
                        finish("location-off");
                        return;
                    }
                }
                state = "scanning";
                begin(name, ssid, password, remember);
            });
        });
    }

    public void openPermissionSettings() {
        handler.post(() -> {
            Intent intent = state.equals("location-off")
                    ? new Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS)
                    : new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", context.getPackageName(), null));
            context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        });
    }

    public boolean usesNearbyPermission() {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.S;
    }

    public void cancel() {
        handler.post(() -> {
            permissionRequest++;
            finish("idle");
        });
    }

    private void begin(String name, String ssid, String password, boolean remember) {
        cleanup();
        scanNetworks = ssid.isEmpty();
        wifiScanRetries = 0;
        requestedSsid = ssid;
        if (scanNetworks)
            networks = "[]";
        if (remember) {
            ssidToRemember = ssid;
            passwordToRemember = password;
        }
        try {
            BluetoothManager manager = context.getSystemService(BluetoothManager.class);
            BluetoothAdapter adapter = manager == null ? null : manager.getAdapter();
            scanner = adapter == null || !adapter.isEnabled() ? null : adapter.getBluetoothLeScanner();
            if (scanner == null) {
                finish("bluetooth-off");
                return;
            }
            pending = new BlufiConfigureParams();
            pending.setOpMode(BlufiParameter.OP_MODE_STA);
            pending.setStaSSIDBytes(ssid.getBytes(StandardCharsets.UTF_8));
            pending.setStaPassword(password);
            scan = new ScanCallback() {
                @Override public void onScanResult(int type, ScanResult result) {
                    if (scan == this)
                        connect(result.getDevice());
                }
                @Override public void onScanFailed(int code) {
                    if (scan == this)
                        finish("scan:" + code);
                }
            };
            scanner.startScan(Collections.singletonList(new ScanFilter.Builder().setDeviceName(name).build()),
                    new ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(), scan);
            handler.postDelayed(timeout, 12000);
        } catch (SecurityException | IllegalStateException error) {
            finish("permission");
        }
    }

    private void connect(BluetoothDevice device) {
        stopScan();
        handler.removeCallbacks(timeout);
        state = "connecting";
        try {
            final BlufiClient owner = new BlufiClient(context, device);
            client = owner;
            client.printDebugLog(false);
            client.setGattWriteTimeout(5000);
            client.setGattCallback(new BluetoothGattCallback() {
                @Override public void onConnectionStateChange(BluetoothGatt gatt, int status, int newState) {
                    if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                        handler.post(() -> {
                            if (client == owner)
                                finish("disconnected");
                        });
                    }
                }
            });
            client.setBlufiCallback(new BlufiCallback() {
                @Override public void onGattPrepared(BlufiClient current, int status, BluetoothGatt gatt) {
                    if (current != client)
                        return;
                    if (status != STATUS_SUCCESS) {
                        finish("gatt:" + status);
                        return;
                    }
                    state = "security";
                    current.negotiateSecurity();
                }
                @Override public void onNegotiateSecurityResult(BlufiClient current, int status) {
                    if (current != client)
                        return;
                    if (status != STATUS_SUCCESS) {
                        finish("security:" + status);
                        return;
                    }
                    if (scanNetworks) {
                        state = "wifi-scan";
                        current.requestDeviceWifiScan();
                        return;
                    }
                    state = "sending";
                    current.configure(pending);
                    pending = null;
                }
                @Override public void onDeviceScanResult(BlufiClient current, int status,
                                                         List<BlufiScanResult> results) {
                    if (current != client || !scanNetworks)
                        return;
                    if (status != STATUS_SUCCESS) {
                        finish("scan:" + status);
                        return;
                    }
                    LinkedHashMap<String, Integer> strongest = new LinkedHashMap<>();
                    for (BlufiScanResult result : results) {
                        String name = result.getSsid();
                        if (name != null && !name.isEmpty())
                            strongest.merge(name, result.getRssi(), Math::max);
                    }
                    JSONArray list = new JSONArray();
                    try {
                        for (var entry : strongest.entrySet()) {
                            list.put(new JSONObject().put("ssid", entry.getKey()).put("rssi", entry.getValue()));
                        }
                    } catch (org.json.JSONException ignored) {}
                    networks = list.toString();
                    finish("wifi-results");
                }
                @Override public void onPostConfigureParams(BlufiClient current, int status) {
                    if (current != client)
                        return;
                    if (status != STATUS_SUCCESS) {
                        finish("configure:" + status);
                        return;
                    }
                    configured = true;
                    state = "joining";
                    handler.postDelayed(poll, 1200);
                }
                @Override public void onDeviceStatusResponse(BlufiClient current, int status,
                                                              BlufiStatusResponse response) {
                    if (current != client || !configured)
                        return;
                    if (status == STATUS_SUCCESS && response != null && response.isStaConnectWifi()
                            && requestedSsid.equals(response.getStaSSID())) {
                        boolean saved = ssidToRemember == null || savePassword(ssidToRemember, passwordToRemember);
                        finish(saved ? "success" : "success-save-error");
                        return;
                    }
                    handler.removeCallbacks(poll);
                    handler.postDelayed(poll, 1800);
                }
                @Override public void onError(BlufiClient current, int code) {
                    if (current != client)
                        return;
                    if (scanNetworks && code == CODE_WIFI_SCAN_FAIL) {
                        if (wifiScanRetries++ < 2) {
                            handler.postDelayed(() -> {
                                if (current == client)
                                    current.requestDeviceWifiScan();
                            }, 1500);
                        } else {
                            finish("wifi-scan-failed");
                        }
                    } else {
                        finish("blufi:" + code);
                    }
                }
            });
            client.connect();
            handler.postDelayed(timeout, 48000);
        } catch (SecurityException | IllegalStateException error) {
            finish("permission");
        }
    }

    private void stopScan() {
        ScanCallback previous = scan;
        scan = null;
        if (previous != null && scanner != null) {
            try { scanner.stopScan(previous); } catch (SecurityException ignored) {}
        }
        scanner = null;
    }

    private void cleanup() {
        handler.removeCallbacks(timeout);
        handler.removeCallbacks(poll);
        stopScan();
        BlufiClient previous = client;
        client = null;
        pending = null;
        ssidToRemember = passwordToRemember = null;
        configured = false;
        if (previous != null) {
            try { previous.close(); } catch (SecurityException ignored) {}
        }
    }

    private void finish(String result) {
        cleanup();
        state = result;
    }

    private SecretKey passwordKey() throws Exception {
        String alias = "glove-wifi-passwords";
        KeyStore store = KeyStore.getInstance("AndroidKeyStore");
        store.load(null);
        if (store.containsAlias(alias))
            return (SecretKey) store.getKey(alias, null);
        KeyGenerator generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        generator.init(new KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return generator.generateKey();
    }

    private boolean savePassword(String ssid, String password) {
        try {
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE, passwordKey());
            cipher.updateAAD(ssid.getBytes(StandardCharsets.UTF_8));
            byte[] encrypted = cipher.doFinal(password.getBytes(StandardCharsets.UTF_8));
            String payload = Base64.encodeToString(cipher.getIV(), Base64.NO_WRAP) + ":"
                    + Base64.encodeToString(encrypted, Base64.NO_WRAP);
            return context.getSharedPreferences("glove-wifi", Context.MODE_PRIVATE).edit().putString(ssid, payload).commit();
        } catch (Exception ignored) {
            return false;
        }
    }

    public String savedPassword(String ssid) {
        String payload = context.getSharedPreferences("glove-wifi", Context.MODE_PRIVATE).getString(ssid, "");
        if (payload.isEmpty())
            return "";
        try {
            String[] parts = payload.split(":", 2);
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE, passwordKey(), new GCMParameterSpec(128, Base64.decode(parts[0], Base64.NO_WRAP)));
            cipher.updateAAD(ssid.getBytes(StandardCharsets.UTF_8));
            return new String(cipher.doFinal(Base64.decode(parts[1], Base64.NO_WRAP)), StandardCharsets.UTF_8);
        } catch (Exception ignored) {
            return "";
        }
    }

    public void forgetPassword(String ssid) {
        context.getSharedPreferences("glove-wifi", Context.MODE_PRIVATE).edit().remove(ssid).apply();
    }
}
