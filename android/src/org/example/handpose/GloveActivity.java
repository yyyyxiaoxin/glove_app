package org.example.handpose;

import android.content.Context;
import android.content.pm.PackageManager;
import android.view.HapticFeedbackConstants;
import android.view.Window;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsControllerCompat;
import java.util.Arrays;
import java.util.function.Consumer;
import org.qtproject.qt.android.bindings.QtActivity;

public final class GloveActivity extends QtActivity {
    private static final int BLUETOOTH_PERMISSION_REQUEST = 811;
    private Consumer<Boolean> permissionResult;

    public static void updateSystemBars(Context context, int color, boolean light) {
        if (context instanceof GloveActivity activity) {
            activity.runOnUiThread(() -> {
                Window window = activity.getWindow();
                if (android.os.Build.VERSION.SDK_INT < 35) {
                    window.setStatusBarColor(color);
                    window.setNavigationBarColor(color);
                }
                WindowInsetsControllerCompat controller =
                        WindowCompat.getInsetsController(window, window.getDecorView());
                controller.setAppearanceLightStatusBars(light);
                controller.setAppearanceLightNavigationBars(light);
            });
        }
    }

    public static void cardDragFeedback(Context context) {
        if (context instanceof GloveActivity activity) {
            activity.runOnUiThread(() -> activity.getWindow().getDecorView()
                    .performHapticFeedback(HapticFeedbackConstants.LONG_PRESS));
        }
    }

    void requestGlovePermissions(String[] permissions, Consumer<Boolean> result) {
        String[] missing = Arrays.stream(permissions)
                .filter(permission -> checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED)
                .toArray(String[]::new);
        if (missing.length == 0) {
            result.accept(true);
            return;
        }
        if (permissionResult != null || isFinishing() || isDestroyed()) {
            result.accept(false);
            return;
        }
        permissionResult = result;
        requestPermissions(missing, BLUETOOTH_PERMISSION_REQUEST);
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode != BLUETOOTH_PERMISSION_REQUEST || permissionResult == null)
            return;
        Consumer<Boolean> result = permissionResult;
        permissionResult = null;
        result.accept(grantResults.length != 0
                && Arrays.stream(grantResults).allMatch(grant -> grant == PackageManager.PERMISSION_GRANTED));
    }
}
