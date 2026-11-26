"""Render functional-spec.md to PDF (A4) with PyMuPDF.
Usage: python docs_VRVC/build-spec-pdf.py
"""
import hashlib
import pathlib
import fitz
import markdown

HERE = pathlib.Path(__file__).parent
SRC = HERE / "functional-spec.md"
OUT = HERE / "Functional Specification – Sorting by Height (Advanced) rev B.pdf"
TITLE = "Functional Specification – Sorting by Height (Advanced)"

CSS = """
body { font-family: sans-serif; font-size: 10pt; line-height: 1.35; }
h1 { font-size: 17pt; margin-bottom: 4pt; }
h2 { font-size: 13pt; margin-top: 14pt; }
h3 { font-size: 11pt; margin-top: 10pt; }
p { margin-top: 3pt; margin-bottom: 5pt; }
li { margin-bottom: 2pt; }
table { border-collapse: collapse; width: 100%; font-size: 8pt; }
th, td { border: 0.5pt solid #888; padding: 2pt; vertical-align: top; }
th { background-color: #e6e6e6; }
code { font-family: monospace; }
"""

html = markdown.markdown(SRC.read_text(encoding="utf-8"), extensions=["tables"])
story = fitz.Story(html=html, user_css=CSS)
page_rect = fitz.paper_rect("a4")
body = page_rect + (50, 55, -50, -55)

import io
buf = io.BytesIO()
writer = fitz.DocumentWriter(buf)
more = True
while more:
    dev = writer.begin_page(page_rect)
    more, _ = story.place(body)
    story.draw(dev)
    writer.end_page()
writer.close()

# Header and page numbers, fixed metadata so a rebuild is reproducible.
doc = fitz.open("pdf", buf.getvalue())
n = doc.page_count
for i, page in enumerate(doc):
    page.insert_text((50, 35), TITLE.replace("–", "-") + " - Rev B", fontsize=8, color=(0.4, 0.4, 0.4))
    page.insert_text((page_rect.width - 110, page_rect.height - 25),
                     f"Page {i + 1} of {n}", fontsize=8, color=(0.4, 0.4, 0.4))
doc.set_metadata({"title": TITLE + " (Rev B)", "author": "", "creator": "build-spec-pdf.py",
                  "producer": "PyMuPDF", "creationDate": "D:20261126000000+00'00'",
                  "modDate": "D:20261126000000+00'00'"})
doc.save(OUT, garbage=4, deflate=True, no_new_id=True)
doc.close()
print(OUT.name, n, "pages, SHA-256", hashlib.sha256(OUT.read_bytes()).hexdigest())
