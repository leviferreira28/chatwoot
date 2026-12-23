"""Fills the {{variables}} of a .docx. Word often splits a variable over several runs
({{nome_ + cliente}}), so each paragraph is read as one text and every match is written
back into the run where it starts, keeping that run's formatting."""
import io
import re
import zipfile

from lxml import etree

W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'
XML_SPACE = '{http://www.w3.org/XML/1998/namespace}space'
VARIABLE = re.compile(r'\{\{\s*([\w.]+)\s*\}\}')
PARTS = re.compile(r'^word/(document|header\d*|footer\d*)\.xml$')


def variables(docx: bytes) -> list:
    """The variable names of the document, in order of first appearance."""
    found = []
    with zipfile.ZipFile(io.BytesIO(docx)) as archive:
        for name in _parts(archive):
            root = etree.fromstring(archive.read(name))
            for paragraph in root.iter(f'{{{W}}}p'):
                text = ''.join(node.text or '' for node in _texts(paragraph))
                found.extend(match.group(1) for match in VARIABLE.finditer(text))
    return list(dict.fromkeys(found))


def fill(docx: bytes, values: dict) -> bytes:
    """The document with each variable replaced by its value (blank when missing)."""
    source = zipfile.ZipFile(io.BytesIO(docx))
    output = io.BytesIO()
    with source, zipfile.ZipFile(output, 'w', zipfile.ZIP_DEFLATED) as target:
        parts = set(_parts(source))
        for item in source.infolist():
            data = source.read(item.filename)
            if item.filename in parts:
                data = _fill_part(data, values)
            target.writestr(item, data)
    return output.getvalue()


def _parts(archive):
    return [name for name in archive.namelist() if PARTS.match(name)]


def _texts(paragraph):
    return list(paragraph.iter(f'{{{W}}}t'))


def _fill_part(xml: bytes, values: dict) -> bytes:
    root = etree.fromstring(xml)
    for paragraph in root.iter(f'{{{W}}}p'):
        _fill_paragraph(_texts(paragraph), values)
    return etree.tostring(root, xml_declaration=True, encoding='UTF-8', standalone=True)


def _fill_paragraph(nodes, values):
    pieces = [node.text or '' for node in nodes]
    full = ''.join(pieces)
    if '{{' not in full:
        return
    starts = []
    offset = 0
    for piece in pieces:
        starts.append(offset)
        offset += len(piece)
    # From the last match to the first, so the offsets of earlier ones stay valid
    for match in reversed(list(VARIABLE.finditer(full))):
        _replace(nodes, starts, match.start(), match.end(), str(values.get(match.group(1), '')))


def _replace(nodes, starts, begin, end, value):
    first = _node_at(starts, begin)
    last = _node_at(starts, end - 1)
    for index in range(first, last + 1):
        node = nodes[index]
        text = node.text or ''
        local_begin = max(begin - starts[index], 0)
        local_end = min(end - starts[index], len(text))
        inserted = value if index == first else ''
        node.text = text[:local_begin] + inserted + text[local_end:]
        node.set(XML_SPACE, 'preserve')


def _node_at(starts, position):
    index = 0
    for current, start in enumerate(starts):
        if start <= position:
            index = current
    return index
