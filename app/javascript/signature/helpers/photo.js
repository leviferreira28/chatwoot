// Pictures for the KzSign photos: made smaller before sending (the longest side at most
// MAX_SIDE, as JPEG), from the camera or from a file of the phone's gallery.
const MAX_SIDE = 1600;
const QUALITY = 0.85;

const toJpeg = canvas =>
  new Promise(resolve => {
    canvas.toBlob(resolve, 'image/jpeg', QUALITY);
  });

// Draws a part of a picture (an <img>, <video> or bitmap) at most MAX_SIDE wide or tall
export const drawPart = (source, { x, y, width, height }) => {
  const scale = Math.min(1, MAX_SIDE / Math.max(width, height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(width * scale);
  canvas.height = Math.round(height * scale);
  canvas
    .getContext('2d')
    .drawImage(source, x, y, width, height, 0, 0, canvas.width, canvas.height);
  return toJpeg(canvas);
};

// A file the customer picked: the browser turns it upright (EXIF) when it decodes it
export const fileToJpeg = async file => {
  const bitmap = await createImageBitmap(file, {
    imageOrientation: 'from-image',
  });
  const blob = await drawPart(bitmap, {
    x: 0,
    y: 0,
    width: bitmap.width,
    height: bitmap.height,
  });
  bitmap.close();
  return blob;
};

// The part of the video inside the frame on the screen. The video fills the screen
// (object-cover), so its picture is scaled and cut at the edges.
export const frameOfVideo = (video, frame) => {
  const box = video.getBoundingClientRect();
  const scale = Math.max(
    box.width / video.videoWidth,
    box.height / video.videoHeight
  );
  const offsetX = (box.width - video.videoWidth * scale) / 2;
  const offsetY = (box.height - video.videoHeight * scale) / 2;
  const area = frame.getBoundingClientRect();
  const x = Math.max(0, (area.left - box.left - offsetX) / scale);
  const y = Math.max(0, (area.top - box.top - offsetY) / scale);
  return {
    x,
    y,
    width: Math.min(video.videoWidth - x, area.width / scale),
    height: Math.min(video.videoHeight - y, area.height / scale),
  };
};
