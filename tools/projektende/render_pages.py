# Rendert einzelne Seiten/Folien eines Dokuments (.odt, .odp, .pdf …) als PNG – zur Sichtkontrolle.
# Läuft mit dem Python, das LibreOffice mitbringt (PyUNO):
#   D:\Claude\THG\claude-projekt\libreoffice\program\python.exe -I tools/projektende/render_pages.py <datei> <ausgabeordner> [breite_px]
# Startet ein eigenes headless-LibreOffice mit dem portablen Profil und beendet es danach wieder.
import os
import subprocess
import sys
import time

# uno.py liegt im LibreOffice-Programmordner (neben python.exe); bei "python -I" fehlt er im Suchpfad
sys.path.insert(0, os.path.dirname(sys.executable))
import uno  # noqa: E402
from com.sun.star.beans import PropertyValue

LO_DIR = os.path.dirname(sys.executable)
SOFFICE = os.path.join(LO_DIR, "soffice.exe")
PROFILE = "file:///D:/Claude/THG/claude-projekt/libreoffice-profile"
PIPE = "snakegarden_render"


def prop(name, value):
    p = PropertyValue()
    p.Name = name
    p.Value = value
    return p


def connect():
    local = uno.getComponentContext()
    resolver = local.ServiceManager.createInstanceWithContext("com.sun.star.bridge.UnoUrlResolver", local)
    for _ in range(60):
        try:
            return resolver.resolve(f"uno:pipe,name={PIPE};urp;StarOffice.ComponentContext")
        except Exception:
            time.sleep(0.5)
    raise RuntimeError("LibreOffice antwortet nicht")


def main():
    src, out_dir = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
    width = int(sys.argv[3]) if len(sys.argv) > 3 else 1100
    os.makedirs(out_dir, exist_ok=True)
    proc = subprocess.Popen([SOFFICE, f"-env:UserInstallation={PROFILE}", "--headless", "--invisible",
                             "--norestore", f"--accept=pipe,name={PIPE};urp;"])
    try:
        ctx = connect()
        desktop = ctx.ServiceManager.createInstanceWithContext("com.sun.star.frame.Desktop", ctx)
        args = [prop("Hidden", True)]
        if src.lower().endswith(".pdf"):
            args.append(prop("FilterName", "draw_pdf_import"))
        doc = desktop.loadComponentFromURL(uno.systemPathToFileUrl(src), "_blank", 0, tuple(args))
        exporter = ctx.ServiceManager.createInstanceWithContext("com.sun.star.drawing.GraphicExportFilter", ctx)
        if hasattr(doc, "getDrawPages"):  # Draw/Impress/importiertes PDF: Seite für Seite
            pages = doc.getDrawPages()
            for i in range(pages.getCount()):
                page = pages.getByIndex(i)
                height = int(width * page.Height / page.Width)
                exporter.setSourceDocument(page)
                target = os.path.join(out_dir, f"seite-{i + 1:02d}.png")
                exporter.filter((prop("URL", uno.systemPathToFileUrl(target)), prop("MediaType", "image/png"),
                                 prop("FilterData", uno.Any("[]com.sun.star.beans.PropertyValue", (
                                     prop("PixelWidth", width), prop("PixelHeight", height))))))
                print(target)
        else:
            raise SystemExit("Für Textdokumente zuerst ein PDF erzeugen und dieses rendern.")
        try:
            doc.close(True)
        except Exception:
            pass  # LibreOffice beendet die Verbindung beim Schließen teils selbst
    finally:
        try:
            desktop.terminate()
        except Exception:
            pass
        time.sleep(1)
        if proc.poll() is None:
            proc.kill()


if __name__ == "__main__":
    main()
