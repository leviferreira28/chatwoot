import QRCode from 'qrcode';

// Super Admin first sign-in: draws the authenticator QR code of the new two-factor secret
document.querySelectorAll('canvas[data-otp-qr]').forEach(canvas => {
  QRCode.toCanvas(canvas, canvas.dataset.otpQr, { margin: 1, width: 200 });
});
