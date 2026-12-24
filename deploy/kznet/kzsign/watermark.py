"""The verification photos of a signature (document and selfie) marked before they go into the
signatures report: the lines asked for (such as CONFIDENCIAL and the date and time it was
sent), spaced out, between two dashed lines, across the middle of the photo, in a translucent
grey that leaves the photo visible but stops it from being reused as a clean picture. A document
sent as a PDF (such as the digital CNH) is marked on its first page, made a picture by poppler."""
import io
import subprocess
import tempfile

from PIL import Image, ImageDraw, ImageFont

FONT_PATH = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
INK = (70, 70, 70, 150)
DASH = 0.04
QUALITY = 85
PDF_DPI = '150'


def first_page(pdf: bytes) -> bytes:
    """The first page of a PDF as a PNG."""
    with tempfile.TemporaryDirectory() as folder:
        source = f'{folder}/document.pdf'
        with open(source, 'wb') as file:
            file.write(pdf)
        subprocess.run(['pdftoppm', '-png', '-r', PDF_DPI, '-f', '1', '-l', '1', '-singlefile', source, f'{folder}/page'],
                       check=True, capture_output=True, timeout=60)
        with open(f'{folder}/page.png', 'rb') as file:
            return file.read()


def mark(image: bytes, lines: list) -> bytes:
    if image.startswith(b'%PDF'):
        image = first_page(image)
    photo = Image.open(io.BytesIO(image)).convert('RGB')
    width, height = photo.size
    layer = Image.new('RGBA', photo.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    texts = [_spaced(str(line)) for line in lines if str(line).strip()]
    font = _font(draw, texts, width)
    line_height = font.size * 1.5
    top = height / 2 - line_height * len(texts) / 2
    _dashes(draw, top - line_height * 0.6, width, font.size)
    for index, text in enumerate(texts):
        box = draw.textbbox((0, 0), text, font=font)
        draw.text(((width - (box[2] - box[0])) / 2, top + index * line_height), text, font=font, fill=INK)
    _dashes(draw, top + line_height * len(texts) + line_height * 0.2, width, font.size)
    marked = Image.alpha_composite(photo.convert('RGBA'), layer).convert('RGB')
    output = io.BytesIO()
    marked.save(output, 'JPEG', quality=QUALITY)
    return output.getvalue()


def _spaced(text):
    """CONFIDENCIAL as C O N F I D E N C I A L; dates and times stay as they are."""
    return ' '.join(text) if text.isalpha() else text


def _font(draw, texts, width):
    """The largest size at which the longest line takes at most 85% of the width."""
    size = max(12, width // 10)
    while size > 12:
        font = ImageFont.truetype(FONT_PATH, size)
        if all(draw.textlength(text, font=font) <= width * 0.85 for text in texts):
            return font
        size -= 2
    return ImageFont.truetype(FONT_PATH, size)


def _dashes(draw, y, width, size):
    dash = max(6, int(width * DASH))
    for x in range(int(width * 0.08), int(width * 0.92), dash * 2):
        draw.line([(x, y), (min(x + dash, width * 0.92), y)], fill=INK, width=max(2, size // 12))
