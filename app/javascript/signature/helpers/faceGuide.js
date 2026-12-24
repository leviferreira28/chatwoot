// The selfie that takes itself: a face detector (MediaPipe, run on the phone; nothing leaves
// it) looks at the camera a few times a second and says what to do (come closer, move back,
// centre the face) until the face fills the oval and stays still, then the photo is taken.
// The detector's code is served by KzChat; its model comes from Google's official address.
// When it can't load, the customer takes the photo with the button, as before.
import loaderUrl from '@mediapipe/tasks-vision/wasm/vision_wasm_internal.js?url';
import binaryUrl from '@mediapipe/tasks-vision/wasm/vision_wasm_internal.wasm?url';

const MODEL_URL =
  'https://storage.googleapis.com/mediapipe-models/face_detector/blaze_face_short_range/float16/1/blaze_face_short_range.tflite';
const MIN_CONFIDENCE = 0.6;
// The face's width against the oval's: smaller asks to come closer, larger to move back
const MIN_FILL = 0.45;
const MAX_FILL = 0.9;
// How far the face's centre may be from the oval's, as a part of the oval's size
const MAX_OFFSET = 0.15;

export const HINTS = {
  NO_FACE: 'NO_FACE',
  ONE_FACE: 'ONE_FACE',
  CLOSER: 'CLOSER',
  FARTHER: 'FARTHER',
  CENTER: 'CENTER',
  HOLD: 'HOLD',
};

// faces: the boxes found ({ originX, originY, width, height }, in the video's pixels);
// area: the oval's part of the video (frameOfVideo)
export const faceHint = (faces, area) => {
  if (faces.length === 0) return HINTS.NO_FACE;
  if (faces.length > 1) return HINTS.ONE_FACE;

  const [face] = faces;
  const fill = face.width / area.width;
  if (fill < MIN_FILL) return HINTS.CLOSER;
  if (fill > MAX_FILL) return HINTS.FARTHER;

  const offsetX = Math.abs(
    face.originX + face.width / 2 - (area.x + area.width / 2)
  );
  const offsetY = Math.abs(
    face.originY + face.height / 2 - (area.y + area.height / 2)
  );
  if (offsetX > area.width * MAX_OFFSET || offsetY > area.height * MAX_OFFSET)
    return HINTS.CENTER;

  return HINTS.HOLD;
};

// The detector, or null when the phone can't run it
export const loadFaceDetector = async () => {
  try {
    const { FaceDetector } = await import('@mediapipe/tasks-vision');
    return await FaceDetector.createFromOptions(
      { wasmLoaderPath: loaderUrl, wasmBinaryPath: binaryUrl },
      {
        baseOptions: { modelAssetPath: MODEL_URL, delegate: 'CPU' },
        runningMode: 'IMAGE',
        minDetectionConfidence: MIN_CONFIDENCE,
      }
    );
  } catch (error) {
    return null;
  }
};

export const findFaces = (detector, video) =>
  detector.detect(video).detections.map(detection => detection.boundingBox);
