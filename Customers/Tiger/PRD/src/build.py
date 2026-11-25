"""Build a Tiger PRD .docx from a plain-text source, using a Tiger PRD .docx as the style template.

Usage: python -X utf8 build.py <template.docx> <source.txt> <output.docx>

Source format (one item per line):
  TITLE: <title>            document title (also used in the footer and file properties)
  SUB: <text>               grey subtitle line
  # <text> / ## <text>      Heading 1 / Heading 2
  > <text>                  italic grey note
  TABLE <w1>,<w2>,...       table; widths in twips must sum to 9632. First row is the header.
  a | b | c                 table row; ";;" inside a cell makes bullets; "\\|" is a literal pipe
  END                       end of table
  anything else             normal paragraph
"""
import re, sys, os, shutil, zipfile, tempfile
from xml.sax.saxutils import escape

TPL, CONTENT, OUT, TITLE = sys.argv[1], sys.argv[2], sys.argv[3], None
work = os.path.join(tempfile.mkdtemp(prefix='tiger_prd_'), 'unpacked')
zipfile.ZipFile(TPL).extractall(work)

BULLET_NUM = '25'
GREY = '<w:color w:val="595959"/>'

def run(text, rpr=''):
    t = escape(text)
    sp = ' xml:space="preserve"' if text != text.strip() or '  ' in text else ''
    return f'<w:r>{"<w:rPr>"+rpr+"</w:rPr>" if rpr else ""}<w:t{sp}>{t}</w:t></w:r>'

def para(text, style=None, rpr='', ppr_extra=''):
    ppr = (f'<w:pStyle w:val="{style}"/>' if style else '') + ppr_extra
    return f'<w:p>{"<w:pPr>"+ppr+"</w:pPr>" if ppr else ""}{run(text, rpr)}</w:p>'

def cell_paras(text, header):
    parts = [p.strip() for p in text.split(';;')] if not header else [text.strip()]
    parts = [p for p in parts if p] or ['']
    rpr = ('<w:b/>' if header else '') + '<w:sz w:val="19"/>'
    if len(parts) == 1:
        return para(parts[0], rpr=rpr, ppr_extra='<w:spacing w:after="40"/>')
    return ''.join(para(p, style='ListParagraph', rpr=rpr,
                        ppr_extra=f'<w:numPr><w:ilvl w:val="0"/><w:numId w:val="{BULLET_NUM}"/></w:numPr><w:spacing w:after="40"/>')
                   for p in parts)

def split_row(line):
    cells = re.split(r'(?<!\\)\|', line)
    return [c.replace('\\|', '|').strip() for c in cells]

def table(widths, rows):
    assert sum(widths) == 9632, widths
    b = ''.join(f'<w:{s} w:val="single" w:sz="4" w:space="0" w:color="BFBFBF"/>' for s in ('top','left','bottom','right','insideH','insideV'))
    x = ('<w:tbl><w:tblPr><w:tblW w:w="9632" w:type="dxa"/>'
         f'<w:tblBorders>{b}</w:tblBorders><w:tblLayout w:type="fixed"/>'
         '<w:tblCellMar><w:left w:w="80" w:type="dxa"/><w:right w:w="80" w:type="dxa"/></w:tblCellMar>'
         '<w:tblLook w:val="04A0" w:firstRow="1" w:lastRow="0" w:firstColumn="1" w:lastColumn="0" w:noHBand="0" w:noVBand="1"/></w:tblPr>'
         '<w:tblGrid>' + ''.join(f'<w:gridCol w:w="{w}"/>' for w in widths) + '</w:tblGrid>')
    for i, r in enumerate(rows):
        assert len(r) == len(widths), (r, widths)
        hdr = i == 0
        x += '<w:tr><w:trPr><w:cantSplit/>' + ('<w:tblHeader/>' if hdr else '') + '</w:trPr>'
        for w, c in zip(widths, r):
            shd = '<w:shd w:val="clear" w:color="auto" w:fill="DCE6F0"/>' if hdr else ''
            x += f'<w:tc><w:tcPr><w:tcW w:w="{w}" w:type="dxa"/>{shd}</w:tcPr>{cell_paras(c, hdr)}</w:tc>'
        x += '</w:tr>'
    x += '</w:tbl>'
    # spacer after table, as in the template
    return x + '<w:p><w:pPr><w:spacing w:after="0"/></w:pPr></w:p>'

body = []
lines = open(CONTENT, encoding='utf8').read().splitlines()
i = 0
while i < len(lines):
    ln = lines[i]
    if not ln.strip():
        pass
    elif ln.startswith('TITLE: '):
        TITLE = ln[7:].strip()
        body.append(para(TITLE, style='Title'))
    elif ln.startswith('SUB: '):
        body.append(para(ln[5:].strip(), rpr=GREY + '<w:sz w:val="20"/>', ppr_extra='<w:spacing w:after="240"/>'))
    elif ln.startswith('## '):
        body.append(para(ln[3:].strip(), style='Heading2'))
    elif ln.startswith('# '):
        body.append(para(ln[2:].strip(), style='Heading1'))
    elif ln.startswith('> '):
        body.append(para(ln[2:].strip(), rpr='<w:i/>' + GREY + '<w:sz w:val="19"/>'))
    elif ln.startswith('TABLE '):
        widths = [int(w) for w in ln[6:].split(',')]
        rows = []
        i += 1
        while lines[i].strip() != 'END':
            if lines[i].strip():
                rows.append(split_row(lines[i]))
            i += 1
        body.append(table(widths, rows))
    else:
        body.append(para(ln.strip()))
    i += 1

docp = os.path.join(work, 'word', 'document.xml')
doc = open(docp, encoding='utf8').read()
bs = doc.index('<w:body>') + len('<w:body>')
ss = doc.rindex('<w:sectPr')
doc = doc[:bs] + ''.join(body) + doc[ss:]
open(docp, 'w', encoding='utf8').write(doc)

# Footer
fp = os.path.join(work, 'word', 'footer1.xml')
f = open(fp, encoding='utf8').read()
f = re.sub(r'<w:t>Tiger EMR PRD:[^<]*</w:t>', f'<w:t>Tiger EMR PRD: {escape(TITLE)}</w:t>', f)
open(fp, 'w', encoding='utf8').write(f)

# Drop template screenshots (no longer referenced)
rp = os.path.join(work, 'word', '_rels', 'document.xml.rels')
r = open(rp, encoding='utf8').read()
r = re.sub(r'<Relationship Id="[^"]+" Type="[^"]+/image" Target="media/[^"]+"/>', '', r)
open(rp, 'w', encoding='utf8').write(r)
shutil.rmtree(os.path.join(work, 'word', 'media'), ignore_errors=True)

# Core properties
cp = os.path.join(work, 'docProps', 'core.xml')
c = open(cp, encoding='utf8').read()
c = c.replace('<dc:title></dc:title>', f'<dc:title>{escape(TITLE)}</dc:title>')
c = c.replace('<dc:description>generated by python-docx</dc:description>', '<dc:description></dc:description>')
c = re.sub(r'<cp:revision>\d+</cp:revision>', '<cp:revision>1</cp:revision>', c)
c = re.sub(r'<dcterms:created[^>]*>[^<]*</dcterms:created>', '<dcterms:created xsi:type="dcterms:W3CDTF">2026-11-24T00:00:00Z</dcterms:created>', c)
c = re.sub(r'<dcterms:modified[^>]*>[^<]*</dcterms:modified>', '<dcterms:modified xsi:type="dcterms:W3CDTF">2026-11-24T00:00:00Z</dcterms:modified>', c)
open(cp, 'w', encoding='utf8').write(c)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
if os.path.exists(OUT):
    os.remove(OUT)
with zipfile.ZipFile(OUT, 'w', zipfile.ZIP_DEFLATED) as z:
    # [Content_Types].xml first
    z.write(os.path.join(work, '[Content_Types].xml'), '[Content_Types].xml')
    for root, _, files in os.walk(work):
        for fn in files:
            full = os.path.join(root, fn)
            arc = os.path.relpath(full, work).replace(os.sep, '/')
            if arc != '[Content_Types].xml':
                z.write(full, arc)
print('wrote', OUT)
