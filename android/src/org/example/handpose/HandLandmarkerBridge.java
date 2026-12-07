package org.example.handpose;

import android.content.Context;
import android.os.SystemClock;

import com.google.mediapipe.framework.image.ByteBufferImageBuilder;
import com.google.mediapipe.framework.image.MPImage;
import com.google.mediapipe.tasks.components.containers.Landmark;
import com.google.mediapipe.tasks.components.containers.NormalizedLandmark;
import com.google.mediapipe.tasks.core.BaseOptions;
import com.google.mediapipe.tasks.vision.core.RunningMode;
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarker;
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarkerResult;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.nio.ByteBuffer;

/** Called from the Qt inference thread. The pixel buffer is valid until detect returns. */
public final class HandLandmarkerBridge {
    private final HandLandmarker tracker;
    private long timestamp = -1;

    public HandLandmarkerBridge(Context context) {
        BaseOptions base = BaseOptions.builder()
                .setModelAssetPath("hand_landmarker.task")
                .build();
        HandLandmarker.HandLandmarkerOptions options = HandLandmarker.HandLandmarkerOptions
                .builder()
                .setBaseOptions(base)
                .setRunningMode(RunningMode.VIDEO)
                .setNumHands(1)
                .setMinHandDetectionConfidence(0.55f)
                .setMinHandPresenceConfidence(0.55f)
                .setMinTrackingConfidence(0.55f)
                .build();
        tracker = HandLandmarker.createFromOptions(context.getApplicationContext(), options);
    }

    public String detect(ByteBuffer pixels, int width, int height) throws JSONException {
        timestamp = Math.max(timestamp + 1, SystemClock.elapsedRealtime());
        MPImage image = new ByteBufferImageBuilder(pixels, width, height, MPImage.IMAGE_FORMAT_RGBA)
                .build();
        try {
            HandLandmarkerResult result = tracker.detectForVideo(image, timestamp);
            JSONObject pose = new JSONObject();
            if (result.worldLandmarks().isEmpty())
                return pose.toString();

            JSONArray world = new JSONArray();
            for (Landmark point : result.worldLandmarks().get(0))
                world.put(new JSONArray().put(point.x()).put(point.y()).put(point.z()));
            JSONArray points = new JSONArray();
            for (NormalizedLandmark point : result.landmarks().get(0))
                points.put(new JSONArray().put(point.x()).put(point.y()));
            return pose.put("world", world).put("points", points)
                    .put("side", result.handedness().get(0).get(0).categoryName()).toString();
        } finally {
            image.close();
        }
    }

    public void close() {
        tracker.close();
    }
}
