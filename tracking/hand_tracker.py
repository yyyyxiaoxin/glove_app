"""MediaPipe worker. Read packed RGB frames and write one JSON line per result."""

import json
import struct
import sys
import time
import traceback


def send(**message):
    print(json.dumps(message, separators=(",", ":")), flush=True)


def main(model_path):
    import mediapipe as mp
    import numpy as np

    options = mp.tasks.vision.HandLandmarkerOptions(
        base_options=mp.tasks.BaseOptions(model_asset_path=model_path),
        running_mode=mp.tasks.vision.RunningMode.VIDEO,
        num_hands=1,
        min_hand_detection_confidence=0.55,
        min_hand_presence_confidence=0.55,
        min_tracking_confidence=0.55,
    )
    with mp.tasks.vision.HandLandmarker.create_from_options(options) as tracker:
        send(type="ready")
        stream = sys.stdin.buffer
        last_timestamp = -1
        while header := stream.read(8):
            if len(header) != 8:
                break
            width, height = struct.unpack("<II", header)
            data = stream.read(width * height * 3)
            if len(data) != width * height * 3:
                break
            pixels = np.frombuffer(data, dtype=np.uint8).reshape(height, width, 3)
            image = mp.Image(image_format=mp.ImageFormat.SRGB, data=pixels)
            last_timestamp = max(last_timestamp + 1, time.monotonic_ns() // 1_000_000)
            result = tracker.detect_for_video(image, last_timestamp)
            if not result.hand_world_landmarks:
                send(type="pose", world=[], points=[], side="")
                continue
            send(type="pose",
                 world=[[p.x, p.y, p.z] for p in result.hand_world_landmarks[0]],
                 points=[[p.x, p.y] for p in result.hand_landmarks[0]],
                 side=result.handedness[0][0].category_name)


if __name__ == "__main__":
    try:
        main(sys.argv[1])
    except Exception as error:
        send(type="error", message=str(error))
        traceback.print_exc()
        sys.exit(1)
