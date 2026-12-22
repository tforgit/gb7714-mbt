"""Return UTF-8-independent JSON for the controlled university test on Windows."""

import json
import sys

# The caller uses python -I and a separate target for the verified wheel.
sys.path.insert(0, sys.argv[1])
import pypdfium2 as pdfium

with pdfium.PdfDocument("paper.pdf") as document:
    pages = [page.get_textpage().get_text_range() for page in document]
    print(json.dumps(pages, ensure_ascii=True))
